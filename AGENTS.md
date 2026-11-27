# ApocalipseBR_BPLib repository instructions

This is a Project Zomboid Build 42 library mod managed with PZ Studio. Runtime modules live directly under `apocalipsebr_bplib/common/media/lua/shared/` with `ApocalipseBR_BPLib_`-prefixed filenames. Use `project.json` for mod metadata and `workshop/description.txt` for the Workshop description.

## Runtime and verification

Preserve server authority and the original event signatures when adding a command helper. Keep integrations opt-in. Verify Lua-exposed Java methods and lifecycle events against the target Build 42 source or runtime. Keep the tick worker bounded by both elapsed time and work units, and document methods that can run beyond its budget. Run `python -m unittest discover -s tests -v` before shipping changes. Use an installed Kahlua runtime for coroutine or Lua-to-Java changes when available, and record which checks still need a live multiplayer session.

## Documentation

Start at [.docs/AGENTS.md](.docs/AGENTS.md). Update the matching feature page when behavior or a public API changes. Add a dated report for a substantial investigation or runtime validation and an issue for an unresolved defect. Index each new document in `.docs/AGENTS.md` and link related pages. Update the README or Workshop description when installation, available helpers, or packaging changes.
