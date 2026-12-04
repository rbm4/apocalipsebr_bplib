local Clock = require "ApocalipseBR_BPLib_Clock"
local Scheduler = {}

local DEFAULT_BUDGET_MS, MAX_STEPS, CAPACITY = 20, 64, 1024
local MOD_STEPS, MOD_CAPACITY = 8, 128
local DISPATCH_LOG_INTERVAL_MS = 20000
local clock = Clock.nowMs
local defaultOwner = {}

local lanes, timers = {}, {}
local readyHead, readyTail
local count, sequence = 0, 0
local active, generation, deadline = false, 0, nil
local budgetMs = DEFAULT_BUDGET_MS
local dispatchCounts, dispatchLogDue
local onTick

local function earlier(a, b)
    return a.due < b.due or (a.due == b.due and a.sequence < b.sequence)
end

local function pushTimer(ticket)
    local i = #timers + 1
    while i > 1 do
        local parent = math.floor(i / 2)
        if not earlier(ticket, timers[parent]) then break end
        timers[i] = timers[parent]
        i = parent
    end
    timers[i] = ticket
end

local function popTimer()
    local head = timers[1]
    local n = #timers
    local tail = timers[n]
    timers[n] = nil
    if n == 1 then return head end
    local i = 1
    while i * 2 < n do
        local child = i * 2
        if child + 1 < n and earlier(timers[child + 1], timers[child]) then child = child + 1 end
        if not earlier(timers[child], tail) then break end
        timers[i] = timers[child]
        i = child
    end
    timers[i] = tail
    return head
end

local function listLane(lane)
    if readyTail then readyTail.readyNext = lane else readyHead = lane end
    readyTail = lane
    lane.listed = true
end

local function popLane()
    local lane = readyHead
    readyHead = lane.readyNext
    if not readyHead then readyTail = nil end
    lane.readyNext = nil
    -- Keep listed true while running. New work for this lane stays behind its head.
    return lane
end

local function pushReady(ticket)
    local lane = ticket.lane
    if lane.tail then lane.tail.next = ticket else lane.head = ticket end
    lane.tail = ticket
    if not lane.listed then listLane(lane) end
end

local function detach()
    if active then Events.OnTick.Remove(onTick) end
    active = false
end

local function submit(owner, step, delayMs, key, source)
    local lane = lanes[owner]
    if lane and lane.count >= MOD_CAPACITY then return nil, "mod queue full" end
    if count >= CAPACITY then return nil, "queue full" end
    if not lane then
        lane = { owner = owner, count = 0, keyed = {} }
        lanes[owner] = lane
    end

    sequence = sequence + 1
    local ticket = {
        step = step, status = "pending", key = key, lane = lane, sequence = sequence, source = source,
    }
    count = count + 1
    lane.count = lane.count + 1
    if key then lane.keyed[key] = ticket end
    if delayMs then
        ticket.due = clock() + delayMs
        pushTimer(ticket)
    else
        pushReady(ticket)
    end
    if not active then
        Events.OnTick.Add(onTick)
        active = true
    end
    return ticket
end

function Scheduler.checkOwner(owner)
    assert(type(owner) == "string" and owner ~= "", "expected an owner mod ID")
    return owner
end

function Scheduler.enqueue(step, owner, source)
    return submit(owner or defaultOwner, step, nil, nil, source)
end

local function getKey(key, owner)
    local lane = lanes[owner or defaultOwner]
    return lane and lane.keyed[key]
end

function Scheduler.latest(key, delayMs, step, owner)
    local ticket = getKey(key, owner)
    if ticket then
        ticket.step = step
        return ticket
    end
    return submit(owner or defaultOwner, step, delayMs, key, "Coalesce.latest")
end

local function clearKey(ticket)
    local keyed = ticket.lane.keyed
    if ticket.key and keyed[ticket.key] == ticket then keyed[ticket.key] = nil end
end

function Scheduler.cancel(ticket)
    if ticket.status ~= "pending" then return false end
    clearKey(ticket)
    ticket.status, ticket.step = "cancelled", nil
    return true
end

function Scheduler.cancelKey(key, owner)
    local ticket = getKey(key, owner)
    return ticket ~= nil and Scheduler.cancel(ticket)
end

function Scheduler.setTickBudget(ms)
    assert(type(ms) == "number" and ms >= 1 and ms <= 100, "expected a tick budget between 1 and 100 ms")
    budgetMs = ms
end

function Scheduler.overBudget()
    return deadline ~= nil and clock() >= deadline
end

function Scheduler.generation()
    return generation
end

local function retire(ticket, status)
    local lane = ticket.lane
    ticket.status, ticket.step, ticket.lane = status, nil, nil
    lane.count = lane.count - 1
    count = count - 1
    if lane.count == 0 then lanes[lane.owner] = nil end
end

local function advance(lane, ticket, status)
    lane.head = ticket.next
    ticket.next = nil
    if not lane.head then lane.tail = nil end
    retire(ticket, status)
end

local function trackDispatch(ticket, now)
    if not dispatchCounts then
        dispatchCounts = {}
        dispatchLogDue = now + DISPATCH_LOG_INTERVAL_MS
    end
    local owner = ticket.lane.owner
    local sources = dispatchCounts[owner]
    if not sources then
        sources = {}
        dispatchCounts[owner] = sources
    end
    local source = ticket.source or "Scheduler.enqueue"
    sources[source] = (sources[source] or 0) + 1
end

local function flushDispatchLog()
    local entries = {}
    for owner, sources in pairs(dispatchCounts) do
        local label = type(owner) == "string" and owner or "default"
        for source, total in pairs(sources) do
            entries[#entries + 1] = "owner=" .. label .. " source=" .. source .. " count=" .. total
        end
    end
    dispatchCounts, dispatchLogDue = nil, nil
    print("[ApocalipseBR_BPLib] Work dispatched (20s): " .. table.concat(entries, "; "))
end

onTick = function()
    local now = clock()
    local options = SandboxVars and SandboxVars.ApocalipseBR_BPLib
    local logDispatched = not options or options.DebugLogDispatchedWork ~= false
    if not logDispatched then
        dispatchCounts, dispatchLogDue = nil, nil
    elseif dispatchLogDue and now >= dispatchLogDue then
        flushDispatchLog()
        now = clock()
    end
    if count == 0 then
        if not dispatchLogDue then detach() end
        return
    end

    local globalDeadline = now + budgetMs
    local epoch = generation

    local moved = 0
    while timers[1] and moved < MAX_STEPS and now < globalDeadline do
        local timer = timers[1]
        if timer.status == "pending" and timer.due > now then break end
        popTimer()
        if timer.status == "pending" then
            pushReady(timer)
        else
            retire(timer, "cancelled")
        end
        moved = moved + 1
        now = clock()
    end

    -- Visit each ready lane at most once. Unvisited lanes keep priority next tick.
    local lastLane, cutoff = readyTail, sequence
    local steps = 0
    while readyHead and steps < MAX_STEPS and now < globalDeadline do
        local lane = popLane()
        deadline = globalDeadline
        local laneSteps = 0
        while lane.head and lane.head.sequence <= cutoff and laneSteps < MOD_STEPS
            and steps < MAX_STEPS and now < deadline do
            local ticket = lane.head
            laneSteps, steps = laneSteps + 1, steps + 1
            if ticket.status == "cancelled" then
                advance(lane, ticket, "cancelled")
            else
                ticket.status = "running"
                clearKey(ticket)
                if not ticket.dispatched then
                    ticket.dispatched = true
                    if logDispatched then trackDispatch(ticket, now) end
                end
                local ok, finished = pcall(ticket.step)
                if generation ~= epoch then return end
                if ok and finished == false then
                    ticket.status = "pending"
                    now = clock()
                    break -- A yielding job keeps the head of its mod's queue.
                end
                advance(lane, ticket, ok and "done" or "failed")
                if not ok then print("[ApocalipseBR_BPLib] Job failed: " .. tostring(finished)) end
            end
            now = clock()
        end
        if lane.head then listLane(lane) else lane.listed = false end
        if lane == lastLane then break end
    end
    deadline = nil
    if count == 0 and not dispatchLogDue then detach() end
end

local function discard(ticket)
    ticket.status, ticket.step, ticket.lane, ticket.next = "cancelled", nil, nil, nil
end

local function reset()
    for _, lane in pairs(lanes) do
        local ticket = lane.head
        while ticket do
            local nextTicket = ticket.next
            discard(ticket)
            ticket = nextTicket
        end
    end
    for _, timer in ipairs(timers) do discard(timer) end
    lanes, timers, readyHead, readyTail = {}, {}, nil, nil
    count, sequence = 0, 0
    generation, deadline = generation + 1, nil
    dispatchCounts, dispatchLogDue = nil, nil
    detach()
    budgetMs = DEFAULT_BUDGET_MS
    Clock.reset()
end

Events.OnInitGlobalModData.Add(reset)
Events.OnDisconnect.Add(reset)
return Scheduler
