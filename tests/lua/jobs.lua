server = true
local Jobs = require "ApocalipseBR_BPLib_Jobs"
local order = {}
local function append(name) order[#order + 1] = name end
local function check(expected) assert(table.concat(order, ",") == expected, table.concat(order, ",")) end

assert(#Events.OnTick.callbacks == 0)
local parent = Jobs.defer(function(a, b, c)
    assert(a == "first" and b == nil and c == "last")
    append("parent")
    Jobs.defer(append, "child")
end, "first", nil, "last")
local partial = Jobs.start(function(state)
    state.chunks = state.chunks + 1
    append("step" .. state.chunks)
    return state.chunks == 2
end, { chunks = 0 })
assert(parent.status == "pending" and #Events.OnTick.callbacks == 1)
check("")
tick()
check("parent,step1")
assert(parent.status == "done" and partial.status == "pending")
tick()
check("parent,step1,step2,child")
assert(partial.status == "done" and #Events.OnTick.callbacks == 0)
assert(wallReads == 0 and serverReads > 0, "use the server clock in server mode")

-- A long job can overrun the soft deadline, but later jobs wait for the next update.
Jobs.defer(function()
    append("slow")
    serverMs = serverMs + 21
end)
Jobs.defer(append, "after")
tick()
check("parent,step1,step2,child,slow")
tick()
check("parent,step1,step2,child,slow,after")

local units = 0
local work = Jobs.yielding(function()
    units = units + 1
    return units == 140
end)
tick()
assert(units == 128 and work.status == "pending", "make progress even when the clock is constant")
tick()
assert(units == 140 and work.status == "done")

units = 0
Jobs.yielding(function()
    if units == 0 then serverMs = serverMs + 20 end
    units = units + 1
    return units == 40
end)
tick()
assert(units == 16, "amortize timestamp reads through the first batch of checkpoints")
tick()
assert(units == 40)

local cancelled = Jobs.defer(function() error("cancelled work executed") end)
assert(Jobs.cancel(cancelled) and not Jobs.cancel(cancelled))
local failure = Jobs.yielding(function() error("test coroutine error") end)
local survivor = Jobs.defer(append, "survived")
tick()
assert(cancelled.status == "cancelled" and failure.status == "failed" and survivor.status == "done")
assert(#messages == 1 and messages[1]:find("test coroutine error", 1, true))

local ran = 0
for owner = 1, 128 do
    local lane = Jobs.forMod("test-owner-" .. owner)
    for _ = 1, 8 do assert(lane.defer(function() ran = ran + 1 end)) end
end
local overflow, reason = Jobs.defer(function() end)
assert(overflow == nil and reason == "queue full")
tick()
assert(ran == 64, "apply the step cap even when the clock is constant")
local resetTicket = Jobs.defer(function() error("work leaked into the next world") end)
fire("OnInitGlobalModData")
assert(resetTicket.status == "cancelled" and #Events.OnTick.callbacks == 0)

server = false
fire("OnInitGlobalModData")
local clock = require "ApocalipseBR_BPLib_Clock"
assert(clock.nowMs() == 0)
wallMs = wallMs + 100
assert(clock.nowMs() == 100)
wallMs = wallMs - 1000
assert(clock.nowMs() == 100)
wallMs = wallMs + 10
assert(clock.nowMs() == 110, "a backward clock adjustment should not stall elapsed time")

server = true
fire("OnInitGlobalModData")
Jobs.setTickBudget(5)
assert(not pcall(Jobs.setTickBudget, 0) and not pcall(Jobs.setTickBudget, 101))
local otherLane = Jobs.forMod("test-budget")
local first = Jobs.defer(function()
    serverMs = serverMs + 4
    assert(not Jobs.checkpoint())
    serverMs = serverMs + 1
    assert(Jobs.checkpoint())
end)
local delayed = otherLane.defer(function() end)
tick()
assert(first.status == "done" and delayed.status == "pending", "the configured deadline applies across lanes")
tick()
assert(delayed.status == "done")

fire("OnInitGlobalModData")
local resetProbe = Jobs.defer(function()
    serverMs = serverMs + 5
    assert(not Jobs.checkpoint(), "a new world restores the default budget")
end)
local atDefault = otherLane.defer(function() end)
tick()
assert(resetProbe.status == "done" and atDefault.status == "done")
