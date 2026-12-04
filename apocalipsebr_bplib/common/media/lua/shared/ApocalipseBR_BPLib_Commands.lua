local Scheduler = require "ApocalipseBR_BPLib_Scheduler"
local Commands = {}

local MAX_PENDING_PER_ROUTE = 64
local MAX_PAYLOAD_FIELDS = 256
local MAX_PAYLOAD_DEPTH = 8
local clientRoutes, serverRoutes = {}, {}

local function snapshot(value, depth, allowance)
    if depth > MAX_PAYLOAD_DEPTH then return nil end
    local copy = {}
    for key, field in pairs(value) do
        allowance.left = allowance.left - 1
        local kind = type(field)
        if allowance.left < 0 or (type(key) ~= "string" and type(key) ~= "number") then return nil end
        if kind == "table" then
            field = snapshot(field, depth + 1, allowance)
            if not field then return nil end
        elseif kind ~= "string" and kind ~= "number" and kind ~= "boolean" then
            return nil
        end
        copy[key] = field
    end
    return copy
end

local function refresh(route)
    local generation = Scheduler.generation()
    if route.generation ~= generation then
        route.generation, route.pending = generation, 0
    end
end

local function getRoute(routes, module, command)
    local group = routes[module]
    return group and group[command]
end

local function enqueue(route, handler, args)
    refresh(route)
    if route.pending >= MAX_PENDING_PER_ROUTE or (args ~= nil and type(args) ~= "table") then
        route.rejected = route.rejected + 1
        return
    end
    local payload = args and snapshot(args, 1, { left = MAX_PAYLOAD_FIELDS })
    if args and not payload then
        route.rejected = route.rejected + 1
        return
    end
    local step
    local function run()
        if not route.active then return true end
        if step then
            local done = step(Scheduler.overBudget)
            assert(type(done) == "boolean", "a command step must return true (done) or false (pending)")
            return done
        end
        local continuation = handler(payload)
        if route.resumable and continuation ~= nil then
            assert(type(continuation) == "function", "a resumable command must return a step or nil")
            step = continuation
            return false
        end
        return true
    end
    local ticket = Scheduler.enqueue(function()
        local generation = Scheduler.generation()
        local ok, done = pcall(run)
        if (not ok or done) and Scheduler.generation() == generation then
            route.pending = route.pending - 1
        end
        if not ok then error(done, 0) end
        return done
    end, route.owner, route.source)
    if ticket then
        route.pending = route.pending + 1
        route.accepted = route.accepted + 1
    else
        route.rejected = route.rejected + 1
    end
end

local function receiveClientCommand(module, command, player, args)
    if isClient() then return end
    local route = getRoute(clientRoutes, module, command)
    if not route or not player then return end

    -- Resolve the sender again when the job runs. Identity also protects against reused IDs.
    local multiplayer = isServer()
    local id = multiplayer and player:getOnlineID() or player:getPlayerNum()
    if id < 0 then
        route.rejected = route.rejected + 1
        return
    end
    local resolve = multiplayer and getPlayerByOnlineID or getSpecificPlayer
    enqueue(route, function(payload)
        local current = resolve(id)
        if current == player then
            return route.handler(module, command, current, payload)
        else
            route.skipped = route.skipped + 1
        end
    end, args)
end

local function receiveServerCommand(module, command, args)
    if isServer() then return end
    local route = getRoute(serverRoutes, module, command)
    if route then
        enqueue(route, function(payload) return route.handler(module, command, payload) end, args)
    end
end

local function hasEntries(map)
    for _ in pairs(map) do return true end
    return false
end

local function register(routes, event, receive, source, module, command, handler, owner, resumable)
    assert(type(module) == "string" and module ~= "", "expected a command module")
    assert(type(command) == "string" and command ~= "", "expected a command name")
    assert(type(handler) == "function", "expected a command handler")
    owner = Scheduler.checkOwner(owner or module)
    if not hasEntries(routes) then event.Add(receive) end
    local group = routes[module]
    if not group then
        group = {}
        routes[module] = group
    end
    assert(not group[command], "deferred command already registered: " .. module .. "." .. command)

    local route = {
        active = true, handler = handler, owner = owner, resumable = resumable,
        source = source .. " " .. module .. "." .. command,
        pending = 0, accepted = 0, rejected = 0, skipped = 0,
    }
    group[command] = route
    return {
        unregister = function()
            if not route.active then return false end
            route.active, route.handler = false, nil
            group[command] = nil
            if not hasEntries(group) then routes[module] = nil end
            if not hasEntries(routes) then event.Remove(receive) end
            return true
        end,
        stats = function()
            refresh(route)
            return { pending = route.pending, accepted = route.accepted, rejected = route.rejected, skipped = route.skipped }
        end,
    }
end

function Commands.onClientCommand(module, command, handler, owner)
    return register(clientRoutes, Events.OnClientCommand, receiveClientCommand, "OnClientCommand", module, command, handler, owner)
end

function Commands.onServerCommand(module, command, handler, owner)
    return register(serverRoutes, Events.OnServerCommand, receiveServerCommand, "OnServerCommand", module, command, handler, owner)
end

function Commands.onClientCommandJob(module, command, handler, owner)
    return register(clientRoutes, Events.OnClientCommand, receiveClientCommand, "OnClientCommand", module, command, handler, owner, true)
end

function Commands.onServerCommandJob(module, command, handler, owner)
    return register(serverRoutes, Events.OnServerCommand, receiveServerCommand, "OnServerCommand", module, command, handler, owner, true)
end

return Commands
