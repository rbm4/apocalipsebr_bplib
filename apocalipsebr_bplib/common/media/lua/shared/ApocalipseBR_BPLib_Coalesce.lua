local Scheduler = require "ApocalipseBR_BPLib_Scheduler"
local Coalesce = {}
local DEFAULT_DELAY_MS = 1000

function Coalesce.latest(key, callback, delayMs, owner)
    assert(type(key) == "string" and key ~= "", "expected a namespaced coalescing key")
    assert(type(callback) == "function", "expected a publication function")
    if delayMs == nil then delayMs = DEFAULT_DELAY_MS end
    assert(type(delayMs) == "number" and delayMs >= 0 and delayMs < math.huge,
        "expected a finite coalescing delay in milliseconds")
    if owner ~= nil then Scheduler.checkOwner(owner) end
    return Scheduler.latest(key, delayMs, function()
        callback()
        return true
    end, owner)
end

function Coalesce.cancel(key, owner)
    return Scheduler.cancelKey(key, owner)
end

return Coalesce
