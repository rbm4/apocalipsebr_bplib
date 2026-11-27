server = true
local BPLib = require "ApocalipseBR_BPLib"
local Commands = BPLib.Commands
assert(BPLib.Jobs and BPLib.Coalesce)
assert(#Events.OnClientCommand.callbacks == 0 and #Events.OnServerCommand.callbacks == 0)
local current, localPlayer
local player = {
    getOnlineID = function() return 7 end,
    getPlayerNum = function() return 0 end,
}
getPlayerByOnlineID = function(id) assert(id == 7); return current end
getSpecificPlayer = function(index) assert(index == 0); return localPlayer end
current, localPlayer = player, player
local adopted = {}
local function adopt(module, command, sender, args)
    assert(module == "basement" and command == "adopt" and sender == player)
    adopted[#adopted + 1] = args.pos.x
end
local route = Commands.onClientCommand("basement", "adopt", adopt)
assert(not pcall(Commands.onClientCommand, "basement", "adopt", adopt))
local unrelated = 0
Events.OnClientCommand.Add(function(_, command)
    if command == "other" then unrelated = unrelated + 1 end
end)

local function receive(x)
    fire("OnClientCommand", "basement", "adopt", player, { pos = { x = x } })
end
local payload = { pos = { x = 3 } }
fire("OnClientCommand", "basement", "other", player, {})
fire("OnClientCommand", "basement", "adopt", player, payload)
payload.pos.x = 100
receive(4)
assert(unrelated == 1 and #adopted == 0 and route.stats().pending == 2)
tick()
assert(#adopted == 2 and adopted[1] == 3 and adopted[2] == 4 and route.stats().pending == 0)

receive(5)
current = { getOnlineID = player.getOnlineID }
tick()
assert(#adopted == 2 and route.stats().skipped == 1)
current = player

local cyclic = {}
cyclic.loop = cyclic
fire("OnClientCommand", "basement", "adopt", player, cyclic)
fire("OnClientCommand", "basement", "adopt", player, { callback = function() end })
for x = 1, 65 do receive(x) end
assert(route.stats().rejected == 3 and route.stats().pending == 64)
fire("OnInitGlobalModData")
assert(route.stats().pending == 0)
receive(6)
assert(route.unregister() and not route.unregister())
local replacement = Commands.onClientCommand("basement", "adopt", adopt)
receive(7)
tick()
assert(#adopted == 3 and adopted[3] == 7 and replacement.stats().pending == 0)

server = false
receive(8)
tick()
assert(adopted[4] == 8, "single-player requests resolve the original local slot")
local broadcasts = 0
Commands.onServerCommand("basement", "notice", function(module, command, args)
    assert(module == "basement" and command == "notice" and args == nil)
    broadcasts = broadcasts + 1
end)
client = true
receive(9)
fire("OnServerCommand", "basement", "notice", nil)
assert(broadcasts == 0)
tick()
assert(broadcasts == 1 and #adopted == 4)
assert(replacement.unregister() and #Events.OnClientCommand.callbacks == 1,
    "unregistering the last route detaches the library dispatcher and keeps the other listener")
