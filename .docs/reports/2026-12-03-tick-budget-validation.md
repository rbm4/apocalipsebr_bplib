# Shared tick budget validation

ApocalipseBR 10 Years Later now applies its Performance sandbox budget to the
BPLib scheduler through `Jobs.setTickBudget(ms)`. The deadline is shared across
lanes. The default is 20 ms, and world initialization or disconnect restores that
default before the integration applies its sandbox settings.

All five fixtures passed in Lua 5.1 and in the locally installed Build 42
Kahlua runtime loaded from the game JAR. The jobs fixture checks that a 5 ms
deadline defers work in another lane, rejects values outside the supported
range, and resets to the default for a new world. A separate 10 Years Later
fixture checked the chunk-load allowance across chunks and sandbox changes,
and the aging fixture exercised recurring appointments with the real BPLib
queue and mocked world objects.

Live dedicated-server timing under player load remains unverified. See the
[scheduler API](../features/scheduling.md#jobs).
