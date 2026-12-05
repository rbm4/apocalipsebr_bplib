if isServer() then return end

local DebugTools = {}
local registries = {
    world = { ids = {}, builders = {} },
    inventory = { ids = {}, builders = {} },
}

function DebugTools.registerMenu(menuType, id, build)
    local registry = registries[menuType]
    assert(registry, "expected a world or inventory debug menu")
    assert(type(id) == "string" and id ~= "", "expected a debug tools registration ID")
    assert(type(build) == "function", "expected a debug tools builder")

    if not registry.builders[id] then
        registry.ids[#registry.ids + 1] = id
    end
    registry.builders[id] = build
    return true
end

function DebugTools.register(menuType, id, build)
    assert(type(build) == "function", "expected a debug tools builder")
    return DebugTools.registerMenu(menuType, id, function(playerNum, selection, getMenu)
        build(playerNum, selection, function(...)
            local menu = getMenu()
            if menu then menu:addOption(...) end
        end)
    end)
end

local function fill(registry, playerNum, context, selection, test)
    if #registry.ids == 0 then return end

    local submenu
    local function getMenu()
        if test then
            ISWorldObjectContextMenu.setTest()
            return
        end
        if not submenu then
            local parent = context:addOption(getText("ContextMenu_ApocalipseBR_BPLib_DebugTools"))
            submenu = ISContextMenu:getNew(context)
            context:addSubMenu(parent, submenu)
        end
        return submenu
    end

    for _, id in ipairs(registry.ids) do
        local ok, err = pcall(registry.builders[id], playerNum, selection, getMenu)
        if not ok then
            print("[ApocalipseBR_BPLib] Debug tools builder " .. id .. " failed: " .. tostring(err))
        end
    end
end

Events.OnFillWorldObjectContextMenu.Add(function(playerNum, context, worldobjects, test)
    fill(registries.world, playerNum, context, worldobjects, test)
end)

Events.OnFillInventoryObjectContextMenu.Add(function(playerNum, context, items)
    fill(registries.inventory, playerNum, context, items)
end)

ApocalipseBR_DebugTools = DebugTools
return DebugTools
