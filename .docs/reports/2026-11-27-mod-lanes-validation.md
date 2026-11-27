# Per-mod FIFO and BasementDig staging validation

Each mod owns a linked queue with constant-time append and head advancement. A yielded head keeps its position. The scheduler rotates ready mod queues, with per-mod and global work limits. A command continuation retains the original ticket for its whole run. Coalesced publication joins its owner's queue only when due.

The Lua 5.1 and installed Kahlua fixtures passed for all four suites. Coverage includes retained heads, node cleanup, a second mod executing while the first is suspended or over its time share, per-mod admission limits, global round-robin fairness, and a command continuation retaining the same slot through a coroutine yield. The production staging build contained all six library modules with matching source hashes.

The BasementDig staging companion was also exercised with the actual packaged library and mocked game objects. Packet delivery queued adoption, a later scheduler update committed it before the next job in the same lane, and duplicate publication requests produced one snapshot after the 100 ms window. The companion kept its direct command path when the library was disabled. Dedicated-server timing and multiplayer replication remain to be checked.
