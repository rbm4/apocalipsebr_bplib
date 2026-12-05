# Debug tools registry validation

The [debug tools registry](../features/debug-tools.md) uses the Build 42 world
and inventory fill event signatures. Vanilla's world menu uses the test flag
and `setTest()` for controller availability. The decompiled Lua loader runs
shared Lua before client Lua, so companion mods can register during client
script loading.

The Lua 5.1 suite and the installed game's standalone Kahlua VM passed the
debug tools fixture. The fixture covers independent world and inventory
registries, grouped entries, callback arguments, selection and player
filtering, controller availability without UI changes, and a failing builder
followed by a working one. A separate Kahlua check confirmed the dedicated
server path installs no handlers and exports no global.

A PZ Studio production build from a temporary staging copy packaged the Lua
module and `Translate/EN/ContextMenu.json` with source-matching hashes. Live
in-game rendering and multiplayer controller behavior remain unverified.

Nested submenu coverage now exercises the PvP Territory integration with the
installed game's Kahlua runtime and mocked menus. It passed with current
BPLib, with a previous version that only supports simple registrations, and
with BPLib absent. The checks covered crate zone choices, command callbacks,
admin visibility, the regular Territories entry, and the controller probe.
