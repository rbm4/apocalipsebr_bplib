# Debug tools context menu

BPLib gathers registered actions under **ApocalipseBR Debug Tools** in world and inventory right-click menus. The submenu appears when a builder adds its first eligible action. Closing and reopening the context menu evaluates builders again for that player and selection.

## Optional integration

Register from a file under your mod's `media/lua/client/`. Build 42 loads shared Lua before client Lua, so BPLib's optional `ApocalipseBR_DebugTools` global is available at registration time when a version of BPLib with this feature is active.

```lua
local function build(playerNum, worldobjects, addOption)
    local player = getSpecificPlayer(playerNum)
    if not player or player:getAccessLevel() ~= "admin" then return end

    addOption(getText("ContextMenu_MyMod_OpenAdminPanel"), player, MyMod.openAdminPanel)
end

local tools = ApocalipseBR_DebugTools
local registered = tools and tools.register("world", "my-mod:admin-panel", build)

if not registered then
    Events.OnFillWorldObjectContextMenu.Add(function(playerNum, context, worldobjects, test)
        build(playerNum, worldobjects, function(...)
            if test then
                ISWorldObjectContextMenu.setTest()
            else
                context:addOption(...)
            end
        end)
    end)
end
```

If you already have a standalone handler, you can keep it and skip its migrated action when `registered` is true. The example uses the same builder for both paths so its visibility checks stay identical.

- `register(menuType, id, build)` returns `true` after registration. Use `"world"` or `"inventory"` for `menuType` and namespace the ID with your mod ID. Registering the same ID again for the same menu replaces its builder in place. Builders run in registration order within each menu.
- `build(playerNum, selection, addOption)` receives the unmodified `worldobjects` or `items` from the corresponding fill event. Call `addOption(label, target, callback, ...)` with the usual `ISContextMenu:addOption` arguments for each eligible action.
- Builders may also run during vanilla's controller availability check. Keep them free of gameplay side effects and put actions in the selection callback. `addOption` has no return value and reports availability without creating UI during that check.
- Keep the mod's existing permission checks in the builder and enforce multiplayer permissions on the server when handling commands.

## Build a nested submenu

Use `registerMenu(menuType, id, build)` when an action needs the full context
menu API, such as an action that contains its own submenu. This uses the same
registry and returns `true` after registration. Check for `registerMenu` before
calling it if the integration also supports older BPLib versions.

The builder receives `(playerNum, selection, getMenu)`. After your permission
and selection checks, call `getMenu()` to create or reuse the shared **ApocalipseBR Debug Tools** submenu. If it returns `nil`, vanilla is probing controller
availability and the library has recorded that your action is available.
Otherwise, add entries to the returned `ISContextMenu` using the normal API.

