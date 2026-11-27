local Coalesce = require "ApocalipseBR_BPLib_Coalesce"
local sent = {}
local function send(value) return function() sent[#sent + 1] = value end end
local function check(expected) assert(table.concat(sent, ",") == expected, table.concat(sent, ",")) end

local first = Coalesce.latest("test:snapshot", send("old"))
Coalesce.latest("test:earlier", send("earlier"), 300)
Coalesce.latest("test:equal", send("equal"), 300)
wallMs = 1300
tick()
check("earlier,equal")
wallMs = 1900
assert(Coalesce.latest("test:snapshot", send("new")) == first)
tick()
check("earlier,equal")
wallMs = 2017
tick()
check("earlier,equal,new")
assert(first.status == "done" and #Events.OnTick.callbacks == 0)

local cancelled = Coalesce.latest("test:again", send("cancelled"))
assert(Coalesce.cancel("test:again") and not Coalesce.cancel("test:again"))
local later = Coalesce.latest("test:again", function()
    send("fresh")()
    Coalesce.latest("test:again", send("reentrant"), 0)
end, 0)
assert(cancelled ~= later)
tick()
check("earlier,equal,new,fresh")
tick()
check("earlier,equal,new,fresh,reentrant")
assert(#Events.OnTick.callbacks == 0)

local oldWorld = Coalesce.latest("test:reset", send("wrong world"))
fire("OnDisconnect")
assert(oldWorld.status == "cancelled" and #Events.OnTick.callbacks == 0)
Coalesce.latest("test:reset", send("new world"), 0)
tick()
check("earlier,equal,new,fresh,reentrant,new world")
