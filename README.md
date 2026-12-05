# ApocalipseBR_BPLib

A Project Zomboid Build 42 library for deferring opted-in commands, spreading Lua work across updates, and coalescing replaceable state.

For integrations that need BPLib to function, add `\apocalipsebr_bplib` to your mod's dependencies in `mod.info`. Enable the library on the server and clients that load the integration. Import it with `require "ApocalipseBR_BPLib"`.

| Helper | Use |
| --- | --- |
| `Commands.onClientCommand`, `Commands.onServerCommand` | Queue the selected receiving handler in delivery order. Existing vanilla and mod listeners keep their registrations. |
| `Jobs.defer` | Run a function during a scheduler update. |
| `Jobs.start` | Process one resumable batch per scheduler update. |
| `Jobs.yielding` | Process small units in a library-managed coroutine that yields between units. |
| `Coalesce.latest` | Keep the latest pending publication per key, with a default 1,000 ms window. |
| `Hex.compile` | Pack and unpack integer fields as fixed-width ASCII hex. |
| `ApocalipseBR_DebugTools.register` | Add optional actions to the shared world or inventory debug submenu. |
| `ApocalipseBR_DebugTools.registerMenu` | Add nested menus and other native context-menu entries to the shared debug submenu. |

The debug menu also supports standalone mods. See the [debug tools integration guide](.docs/features/debug-tools.md) for registration and fallback examples.

Bind jobs to a mod with `Jobs.forMod(modId)` and pass the same mod ID when registering commands or coalescing updates. Each mod has an ordered queue with an eight-entry share per update. The scheduler rotates mods under a shared 20 ms default target and a 64-entry limit. A server integration can configure the target through `Jobs.setTickBudget(ms)`. A yielding job keeps its place at the head. A single Lua step or native game call can exceed its time budget. Integrations opt in explicitly.

## Development

```powershell
python -m pip install -r tests/requirements.txt
python -m unittest discover -s tests -v
pzstudio build
```

The tests use mocked game events with Lua 5.1. PZ Studio packages the mod using your configured Workshop output.

- [Integration guide and API](.docs/features/scheduling.md)
- [Fixed-width hex codec](.docs/features/hex-codec.md)
- [Documentation index](.docs/AGENTS.md)
