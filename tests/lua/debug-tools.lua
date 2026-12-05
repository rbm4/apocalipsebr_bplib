local EMPTY = {}
local LABEL = "ApocalipseBR Debug Tools"
local action = function() end
local target = {}
local function newContext()
    local context = { options = {} }
    function context:addOption(name, target, onSelect, ...)
        self.options[#self.options + 1] = { name = name, target = target, onSelect = onSelect, args = { ... } }
        return self.options[#self.options]
    end
    function context:addSubMenu(option, submenu)
        option.submenu = submenu
    end
    return context
end

function getText(key)
    assert(key == "ContextMenu_ApocalipseBR_BPLib_DebugTools")
    return LABEL
end

ISContextMenu = { getNew = function() return newContext() end }
ISWorldObjectContextMenu = { setTest = function() ISWorldObjectContextMenu.Test = true end }

local DebugTools = require "ApocalipseBR_BPLib_DebugTools"
assert(ApocalipseBR_DebugTools == DebugTools)

local context = newContext()
fire("OnFillWorldObjectContextMenu", 1, context, EMPTY, false)
assert(#context.options == 0)

local worldSelection = {}
local items = {}
local otherPlayer = 2
assert(DebugTools.register("world", "mod-a:tools", function()
    error("this builder should be replaced")
end))
DebugTools.register("world", "mod-b:tools", function(playerNum, selection, addOption)
    if playerNum == 1 and selection == worldSelection then
        addOption("Second", target, action)
    end
end)
DebugTools.register("world", "mod-a:tools", function(playerNum, selection, addOption)
    if playerNum == 1 and selection == worldSelection then
        addOption("First", target, action, selection)
    end
end)
DebugTools.register("inventory", "mod-a:tools", function(playerNum, selection, addOption)
    if playerNum == 1 and selection == items then
        addOption("Inventory", target, action)
    end
end)

context:addOption("Existing", target, action)
fire("OnFillWorldObjectContextMenu", 1, context, worldSelection, true)
assert(ISWorldObjectContextMenu.Test and #context.options == 1)
ISWorldObjectContextMenu.Test = nil
fire("OnFillWorldObjectContextMenu", otherPlayer, context, worldSelection, true)
assert(not ISWorldObjectContextMenu.Test and #context.options == 1)

fire("OnFillWorldObjectContextMenu", 1, context, worldSelection, false)
assert(#context.options == 2 and context.options[1].name == "Existing")
local parent = context.options[2]
assert(parent.name == LABEL)
local options = parent.submenu.options
assert(#options == 2 and options[1].name == "First" and options[2].name == "Second")
assert(options[1].target == target and options[1].onSelect == action and options[1].args[1] == worldSelection)

context.options = {}
fire("OnFillWorldObjectContextMenu", 1, context, EMPTY, false)
assert(#context.options == 0)
fire("OnFillInventoryObjectContextMenu", 1, context, items)
assert(#context.options == 1 and context.options[1].name == LABEL)
assert(#context.options[1].submenu.options == 1 and context.options[1].submenu.options[1].name == "Inventory")

DebugTools.register("world", "mod-c:broken", function() error("provider failure") end)
DebugTools.register("world", "mod-d:tools", function(_, _, addOption) addOption("Last", target, action) end)
local nextContext = newContext()
fire("OnFillWorldObjectContextMenu", 1, nextContext, worldSelection, false)
assert(#nextContext.options == 1 and nextContext.options[1].submenu.options[3].name == "Last")
assert(#messages == 1 and string.find(messages[1], "mod-c:broken", 1, true))

DebugTools.registerMenu("world", "mod-e:nested", function(playerNum, selection, getMenu)
    if playerNum ~= 1 or selection ~= worldSelection then return end
    local menu = getMenu()
    if not menu then return end
    local parent = menu:addOption("Nested", target)
    local child = ISContextMenu:getNew(menu)
    menu:addSubMenu(parent, child)
    child:addOption("Inside", target, action)
end)
local nestedContext = newContext()
ISWorldObjectContextMenu.Test = nil
fire("OnFillWorldObjectContextMenu", 1, nestedContext, worldSelection, true)
assert(ISWorldObjectContextMenu.Test and #nestedContext.options == 0)
fire("OnFillWorldObjectContextMenu", 1, nestedContext, worldSelection, false)
assert(#nestedContext.options == 1)
local parent = nestedContext.options[1].submenu.options[4]
assert(parent.name == "Nested" and parent.submenu.options[1].name == "Inside")
