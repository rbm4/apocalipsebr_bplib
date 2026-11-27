# Initial scheduler validation in Build 42

Source inspection used the local Build 42.22.2 decompilation. `GameTime.getServerTimeMills()` converts the dedicated server's `System.nanoTime()`-backed clock to milliseconds. Its client path uses a synchronized server offset and can return zero before synchronization. The library therefore uses the server clock when exposed on the server and `getTimestampMs()` for the other runtimes. `GameServer`, `GameClient` and their single-player counterparts establish the command argument order. `LuaManager` resolves multiplayer senders through the current online ID map.

A standalone probe loaded the installed game's Kahlua classes. A direct Lua yield resumed successfully. Yielding through `pcall` failed, and a Lua error escaping a resumed coroutine caused Kahlua to report that the coroutine changed inside a protected call. The library moved protected calls inside the coroutine for each synchronous unit and yields after the protection ends. The jobs fixture now verifies that a failing coroutine job is recorded and another queued job still completes.

| Check | Result |
| --- | --- |
| `python -m unittest discover -s tests -v` | Three suites passed in Lua 5.1 via Lupa. They exercise command receipt, scheduling, coalescing, clock changes and lifecycle resets under mock game events. |
| Installed `projectzomboid.jar`, standalone Kahlua VM | The same three fixture files passed, including yielding, resumption and failure handling. Game APIs were supplied by the fixture. |
| PZ Studio production build of a temporary staging copy | Effective Build 42 mod ID was `apocalipsebr_bplib`. All six packaged Lua module hashes matched the source files. |

Dedicated-server command delivery, live player resolution and the timing of a consuming mod's jobs remain integration checks. The scheduler's time target is measured between Lua work units in these tests. The tests do not measure how long a real game API call takes.
