# Command deferral, tick jobs and coalescing

Add `require=\apocalipsebr_bplib` to the consuming mod's `mod.info`. Load the library wherever that mod registers commands or creates jobs. The helpers run on the Lua thread of that runtime.

```lua
local BPLib = require "ApocalipseBR_BPLib"
```

## Commands

```lua
local route = BPLib.Commands.onClientCommand("my-mod", "addTile", function(module, command, player, args)
    if not args then return end
    -- Revalidate distance, permissions, and the live world state here.
    addTileForPlayer(player, args.x, args.y, args.z)
end)
```

Replace the old registration for that command with the deferred registration. Register one handler per module and command in each direction. `onClientCommand` receives `(module, command, player, args)` on the server side. `onServerCommand` receives `(module, command, args)` on the client side. Both support the local single-player packet path.

The optional fourth argument is the owning mod ID, which defaults to the protocol module. Supply it explicitly when several protocol modules belong to one mod. `onClientCommandJob` and `onServerCommandJob` use the same arguments. With these variants the handler can return a bounded step function or `nil` for completed work. The scheduler retains the command's original ticket until `step(overBudget)` returns `true`. Later requests from the owner wait while that continuation yields. Revalidate live references in a step whenever its work depends on them still being current.

Receipt matches the route and snapshots the payload. Deferred delivery resolves the original online player ID or single-player slot again and skips the request if the sender object changed or disappeared. The original handler runs on a later scheduler update, in FIFO order among admitted deferred commands. An ordinary listener that needs the result during packet delivery should stay synchronous or be adapted to wait for the deferred result explicitly.

Payloads may be nil or plain Lua data tables with string or numeric keys and values that are strings, numbers, booleans, or nested tables. The handler gets a private copy. The receive path limits a payload to 256 fields across eight table levels. Game objects and other Lua values passed by reference need an integration that converts them to stable identifiers before deferring. Each route admits up to 64 queued requests. A full queue or an unsupported payload rejects new requests for that route, with no synthesized response sent to the caller.

`route.stats()` reports `pending`, `accepted`, `rejected` and `skipped`. Skipped counts requests whose player identity changed. `route.unregister()` removes the route and suppresses its pending handlers. The dispatcher attaches when a route is first registered and detaches when the last one in that direction is removed. Queue contents are cleared on world initialization and disconnect. Route registrations survive those queue resets within the same Lua environment.

## Jobs

```lua
local cursor = { index = 1 }

local ticket, reason = BPLib.Jobs.start(function(state, overBudget)
    for _ = 1, 16 do
        if state.index > #squares then return true end
        inspectSquare(squares[state.index])
        state.index = state.index + 1
        if overBudget() then break end
    end
    return state.index > #squares
end, cursor)
```

| API | Contract |
| --- | --- |
| `Jobs.defer(fn, ...)` | Invoke the supplied function once in a later scheduler update. Arguments retain their normal Lua references. |
| `Jobs.start(step, state)` | Call `step(state, overBudget)` once per scheduler update. Return `true` when done or `false` to continue later. Keep steps bounded and store progress in state. |
| `Jobs.yielding(unit, state)` | Repeatedly call `unit(state)` for one bounded unit at a time. Return `true` to finish or `false` for another unit. The library checks the deadline every 16 units and yields after at most 128 unfinished units per resume. |
| `Jobs.cancel(ticket)` | Cancel a pending job. Returns whether cancellation succeeded. |
| `Jobs.setTickBudget(ms)` | Set the shared deadline for subsequent updates in this Lua environment. Accepts 1 through 100 ms. World initialization and disconnect restore 20 ms. |

Submission returns a ticket, or `nil, "queue full"`. Treat tickets as read-only. Their status is `pending`, `running`, `done`, `failed` or `cancelled`. Failures are logged and the scheduler proceeds to other work. Cancellation suppresses pending work. A running step finishes normally and a cancelled queue entry occupies its slot until visited or cleared.

Use `Jobs.forMod("my-mod")` to get `defer`, `start` and `yielding` bound to the same mod ID as your command registrations. Unbound calls share a default lane. A full mod lane returns `nil, "mod queue full"`. Use `Jobs.yieldingStep(unit, state)` to create a coroutine-backed step without submitting another ticket. A resumable command can return that step to keep its existing place in the lane.

`Jobs.checkpoint()` checks the current update deadline. At a safe boundary, a resumable command can return its continuation when the checkpoint is true. The scheduler then runs that continuation under the same ticket on a later update. Outside a scheduled step it returns false. This works through protected calls because the handler returns a function to the scheduler.

The yielding helper owns the coroutine. Each unit is protected with `pcall`, and the coroutine yields **between** protected calls. Units stay synchronous and return a boolean. In the installed Build 42 Kahlua, yielding from inside a protected call failed, and an unhandled error escaping a resumed coroutine could disrupt the VM's protected call. Guarded units let the scheduler report ordinary job errors without that failure. A native call that takes longer than the budget still finishes before the scheduler regains control.

Jobs share one lazily registered `OnTick` worker per Lua environment. It stays registered while work or a dispatch summary is pending. Each owner has a linked FIFO with head and tail references. Appending and advancing the head take constant time. A pending step stays at the head, and finishing or discarding a node releases its references. The scheduler rotates ready mod lanes within a shared target of 20 ms per update by default. A server integration can apply its sandbox value through `Jobs.setTickBudget(ms)`. A lane can use the remaining shared time for up to eight entries. An update can visit at most 64 ready entries and promote at most 64 timers. Work admitted by a running job waits for a later scheduler update. A lane holds at most 128 resident entries, and the whole scheduler holds at most 1,024, including timers.

On a dedicated server the scheduler uses `GameTime.getServerTimeMills()` when exposed. That wraps the server monotonic clock in Build 42. Elsewhere it uses a cached reference to `getTimestampMs()`. Backward wall-clock adjustments do not subtract elapsed time. The clock resolves to milliseconds, so the work-unit caps also bound a run when several checks return the same time.

`SandboxVars.ApocalipseBR_BPLib.DebugLogDispatchedWork` defaults to `true`. When enabled, the scheduler emits one summary per nonempty 20-second dispatch window. Counts are grouped by owning mod and the BPLib entry point or command route, including the direction, protocol module and command name. Unowned work appears as `default`. Each ticket is counted on its first run, including jobs that later yield or fail. The first dispatch opens the window and the next eligible tick at or after the deadline prints the summary, even if the queue has drained. Disabling logging or resetting the scheduler discards any pending summary. See the [dispatch summary validation](../reports/2026-12-02-dispatch-summary-validation.md).

## Coalescing

```lua
BPLib.Coalesce.latest("room-snapshot", function()
    publishCurrentRoomSnapshot()
end, 1000, "my-mod")
```

The first submission sets the due time in milliseconds. Submitting again for the same owner and key replaces the function and keeps the original due time. Use a delay of zero for the next eligible scheduler update. The timer joins the owner's lane when it becomes due, leaving earlier queued work ahead of it. Actual execution can occur later if the scheduler is paused or backlogged. A callback submitting the same key during execution starts a new window. `Coalesce.cancel(key, owner)` cancels a pending publication. Namespace keys when using the shared default lane.

The API accepts a publish function, so callers can use the existing send or replication API inside it. A sequence of actions where every message matters should use ordered jobs or deferred commands. When a publication crosses into a large synchronous engine call, that call still runs to completion during its chosen update.

## Verification

Run `python -m unittest discover -s tests -v` after installing `tests/requirements.txt`. The fixtures cover command routing and payload copies, disconnected and reused sender IDs, per-route and total queue limits, cancellation and world reset, FIFO ordering, elapsed-time and work-unit limits, coroutine error isolation, and coalescing deadlines. Use a disposable dedicated-server save and connecting client to verify a consuming mod's authority and multiplayer timing.

See the [initial validation report](../reports/2026-11-27-initial-scheduler-validation.md) for the Kahlua and packaging checks.
