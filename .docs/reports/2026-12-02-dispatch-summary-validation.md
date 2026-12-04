# Dispatch summary validation

BPLib counts a ticket when it first runs and groups the counts by owner and dispatch source. The first dispatch opens a 20-second window. The existing `OnTick` worker flushes that window even after the queue drains, then detaches when the scheduler has no work or summary pending.

The Build 42 decompilation shows the dedicated server calling `IngameState.update()`, which fires `OnTick`. The summary uses the scheduler's existing clock.

All five fixtures passed in Lua 5.1 via Lupa and in the installed game's standalone Kahlua VM. The dispatch fixture covers the exact window boundary, idle flushing, mod and command-route attribution, coalesced replacements, cancelled tickets, yielded resumes, and pending counts discarded when logging is disabled or the scheduler resets. Live multiplayer log delivery and performance under production load remain unverified.
