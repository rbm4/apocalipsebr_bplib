local events = {}
Events = setmetatable({}, { __index = function(_, name)
    local callbacks = {}
    local event = { callbacks = callbacks }
    function event.Add(callback) callbacks[#callbacks + 1] = callback end
    function event.Remove(callback)
        for i, candidate in ipairs(callbacks) do
            if candidate == callback then table.remove(callbacks, i); return end
        end
    end
    events[name] = callbacks
    rawset(Events, name, event)
    return event
end })

function fire(name, ...)
    local callbacks = Events[name].callbacks
    local i = 1
    while i <= #callbacks do
        local callback = callbacks[i]
        callback(...)
        if callbacks[i] == callback then i = i + 1 end
    end
end

function tick()
    fire("OnTick")
end

wallMs, serverMs, wallReads, serverReads = 1000, 100, 0, 0
server, client = false, false
function isServer() return server end
function isClient() return client end
function getTimestampMs()
    wallReads = wallReads + 1
    return wallMs
end
GameTime = { getServerTimeMills = function()
    serverReads = serverReads + 1
    return serverMs
end }
messages = {}
function print(message) messages[#messages + 1] = message end
SandboxVars = { ApocalipseBR_BPLib = { DebugLogDispatchedWork = false } }
