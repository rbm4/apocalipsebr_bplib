# Documentation index

Use lowercase kebab-case filenames and links relative to the documentation file. Keep this index current when adding, moving or superseding pages.

| Directory | Contents |
| --- | --- |
| `features/` | Public API, integration examples, lifecycle and compatibility limits. |
| `issues/` | Reproduction, evidence, affected build and status of unresolved defects. |
| `reports/` | Dated investigation and validation records with the build, inputs, results and remaining checks. |

## Features

- [Command deferral, tick jobs and coalescing](features/scheduling.md)
- [Fixed-width hex codec](features/hex-codec.md)
- [Debug tools context menu](features/debug-tools.md)

## Reports

- [2026-11-27 Initial scheduler validation](reports/2026-11-27-initial-scheduler-validation.md) records the clock and event source checks, Kahlua probe, and staging build.
- [2026-11-27 Per-mod lane validation](reports/2026-11-27-mod-lanes-validation.md) records FIFO, fairness, Kahlua and integrated staging checks.
- [2026-12-02 Dispatch summary validation](reports/2026-12-02-dispatch-summary-validation.md) records the 20-second window and scheduler lifecycle checks.
- [2026-12-03 Shared tick budget validation](reports/2026-12-03-tick-budget-validation.md) covers the configurable deadline and lifecycle reset.
- [2026-12-05 Debug tools registry validation](reports/2026-12-05-debug-tools-validation.md) covers menu events, controller availability, Kahlua and staging.
