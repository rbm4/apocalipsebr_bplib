SandboxVars = nil
local BPLib = require "ApocalipseBR_BPLib"
local jobsA = BPLib.Jobs.forMod("mod-a")
local jobsB = BPLib.Jobs.forMod("mod-b")
local function noop() end
local prefix = "[ApocalipseBR_BPLib] Work dispatched (20s): "
local function expectEntry(message, entry)
    assert(message:sub(1, #prefix) == prefix, message)
    local entries = "; " .. message:sub(#prefix + 1) .. "; "
    assert(entries:find("; " .. entry .. "; ", 1, true), message)
end

assert(#Events.OnTick.callbacks == 0)
BPLib.Commands.onServerCommand("protocol", "sync", noop, "mod-a")
BPLib.Commands.onClientCommand("protocol", "request", noop, "mod-a")
local player = { getPlayerNum = function() return 0 end }
getSpecificPlayer = function() return player end

local steps = 0
jobsA.start(function()
    steps = steps + 1
    return steps == 2
end)
jobsA.defer(noop)
fire("OnServerCommand", "protocol", "sync")
fire("OnClientCommand", "protocol", "request", player)
jobsB.defer(noop)
BPLib.Coalesce.latest("publish", noop, 0, "mod-b")
BPLib.Coalesce.latest("publish", noop, 0, "mod-b")
local cancelled = jobsB.defer(function() error("cancelled work ran") end)
assert(BPLib.Jobs.cancel(cancelled))
BPLib.Jobs.defer(noop)
tick()
tick()

wallMs = wallMs + 19999
jobsA.defer(noop)
tick()
assert(#messages == 0 and #Events.OnTick.callbacks == 1)
wallMs = wallMs + 1
jobsB.defer(noop)
tick()
assert(#messages == 1)
expectEntry(messages[1], "owner=mod-a source=Jobs.start count=1")
expectEntry(messages[1], "owner=mod-a source=Jobs.defer count=2")
expectEntry(messages[1], "owner=mod-a source=OnServerCommand protocol.sync count=1")
expectEntry(messages[1], "owner=mod-a source=OnClientCommand protocol.request count=1")
expectEntry(messages[1], "owner=mod-b source=Jobs.defer count=1")
expectEntry(messages[1], "owner=mod-b source=Coalesce.latest count=1")
expectEntry(messages[1], "owner=default source=Jobs.defer count=1")

wallMs = wallMs + 20000
tick()
assert(#messages == 2 and #Events.OnTick.callbacks == 0)
assert(messages[2] == prefix .. "owner=mod-b source=Jobs.defer count=1")

jobsA.defer(noop)
tick()
SandboxVars = { ApocalipseBR_BPLib = { DebugLogDispatchedWork = false } }
jobsB.defer(noop)
wallMs = wallMs + 20000
tick()
assert(#messages == 2 and #Events.OnTick.callbacks == 0)

SandboxVars.ApocalipseBR_BPLib.DebugLogDispatchedWork = true
jobsB.defer(noop)
tick()
fire("OnDisconnect")
wallMs = wallMs + 20000
tick()
assert(#messages == 2 and #Events.OnTick.callbacks == 0)
