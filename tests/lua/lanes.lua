local BPLib = require "ApocalipseBR_BPLib"
local a = BPLib.Jobs.forMod("mod-a")
local b = BPLib.Jobs.forMod("mod-b")
local order = {}
local function note(value) order[#order + 1] = value end
local function expect(values) assert(table.concat(order, ",") == values, table.concat(order, ",")) end

local head = a.start(function(state)
    state.step = state.step + 1
    note("step" .. state.step)
    return state.step == 2
end, { step = 0 })
local cancelled = a.defer(function() error("cancelled middle entry executed") end)
assert(BPLib.Jobs.cancel(cancelled))
local last = a.defer(note, "last")
b.defer(note, "other")
tick()
expect("step1,other")
assert(head.next == cancelled and last.status == "pending")
tick()
expect("step1,other,step2,last")
assert(head.next == nil and cancelled.next == nil and last.next == nil and #Events.OnTick.callbacks == 0)

a.defer(function()
    note("budget")
    assert(not BPLib.Jobs.checkpoint())
    wallMs = wallMs + 19
    assert(not BPLib.Jobs.checkpoint(), "a lane can use the remaining shared time")
    wallMs = wallMs + 1
    assert(BPLib.Jobs.checkpoint(), "the checkpoint stops at the shared 20 ms deadline")
end)
a.defer(note, "next")
b.defer(note, "other-lane")
tick()
expect("step1,other,step2,last,budget")
tick()
expect("step1,other,step2,last,budget,other-lane,next")
assert(not BPLib.Jobs.checkpoint(), "outside a scheduled step there is no active deadline")

-- Commands with a different protocol namespace still share the owner's lane.
local route = BPLib.Commands.onServerCommand("protocol-alias", "notice", function() note("command") end, "mod-a")
a.start(function(state)
    state.step = state.step + 1
    note("before-command" .. state.step)
    return state.step == 2
end, { step = 0 })
fire("OnServerCommand", "protocol-alias", "notice")
BPLib.Coalesce.latest("same-key", function() note("publish-a") end, 10, "mod-a")
BPLib.Coalesce.latest("same-key", function() note("publish-b") end, 0, "mod-b")
tick()
assert(route.stats().pending == 1 and order[#order] == "publish-b")
tick()
assert(route.stats().pending == 0 and order[#order] == "command")
wallMs = wallMs + 10
tick()
assert(order[#order] == "publish-a")

-- Per-mod pressure cannot take all slots or all steps in an update.
local aCount, bCount = 0, 0
for _ = 1, 128 do assert(a.defer(function() aCount = aCount + 1 end)) end
local rejected, why = a.defer(function() end)
assert(not rejected and why == "mod queue full")
for _ = 1, 12 do assert(b.defer(function() bCount = bCount + 1 end)) end
tick()
assert(aCount == 8 and bCount == 8)
tick()
assert(aCount == 16 and bCount == 12)
fire("OnDisconnect")
assert(#Events.OnTick.callbacks == 0)

-- A command continuation keeps the receive ticket at the head through every yield.
order = {}
local steps = 0
local jobRoute = BPLib.Commands.onServerCommandJob("protocol-alias", "batch", function()
    note("received")
    return BPLib.Jobs.yieldingStep(function()
        steps = steps + 1
        if steps == 129 then note("completed"); return true end
        return false
    end)
end, "mod-a")
fire("OnServerCommand", "protocol-alias", "batch")
a.defer(note, "after")
tick()
expect("received")
assert(jobRoute.stats().pending == 1)
tick()
assert(steps == 128 and jobRoute.stats().pending == 1)
tick()
expect("received,completed,after")
assert(jobRoute.stats().pending == 0)

-- A lane skipped by the global limit starts the next round ahead of lanes already served.
order = {}
for owner = 1, 9 do
    local jobs = BPLib.Jobs.forMod("fairness-" .. owner)
    for _ = 1, 9 do jobs.defer(note, owner) end
end
tick()
assert(#order == 64 and order[64] == 8)
tick()
assert(order[65] == 9)
