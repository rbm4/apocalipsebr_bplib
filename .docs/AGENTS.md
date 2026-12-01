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

## Reports

- [2026-11-27 Initial scheduler validation](reports/2026-11-27-initial-scheduler-validation.md) records the clock and event source checks, Kahlua probe, and staging build.
- [2026-11-27 Per-mod lane validation](reports/2026-11-27-mod-lanes-validation.md) records FIFO, fairness, Kahlua and integrated staging checks.
