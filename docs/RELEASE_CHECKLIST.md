# AFTER ZERO — Windows MVP Build and Release Checklist

## Build configuration committed

- Godot project baseline: 4.8.
- Export preset: `Windows Desktop`, x86_64, embedded PCK.
- Build helper: `tools/build_windows.bat`.
- Output path: `build/AFTER_ZERO.exe` (excluded from Git).
- Runtime saves remain in Godot's per-user `user://` location; they are not bundled into the executable.

## Local build procedure

1. Install the matching Godot 4.8 Windows export templates through the Godot editor.
2. Ensure the Godot 4.8 executable is available as `godot` or `godot4` on PATH, or set `GODOT_BIN` to its full path.
3. Run `tools\build_windows.bat` from Windows.
4. Confirm that `build\AFTER_ZERO.exe` exists and record the Godot version and build date.
5. Run the exported build on a clean Windows account/device; verify first launch, new run, save/load, pause/resume, restart, and quit.
6. Archive the exact source commit alongside the exported build and its release notes.

## Required release gates

- [ ] Godot 4.8 project import and parser report no errors.
- [ ] Main scene launches without errors.
- [ ] Searchable containers, inventory, food/water use, and resource limits behave correctly.
- [ ] Safehouse save and one-step shelter upgrade persist across restart.
- [ ] Supply-run objective completes only after collecting food and water and returning to the safehouse.
- [ ] Pause, resume, save, restart, volume control, and quit work.
- [ ] Save schema validation and backup recovery pass.
- [ ] Exported Windows build launches on a clean Windows environment.
- [ ] No paid services, runtime network dependency, or unverified third-party assets are required.
- [ ] Crash logs, known issues, and build provenance are recorded.

## Current verification state

The export preset and build script are source artifacts only. No Windows executable is claimed to exist. A successful export requires Godot 4.8 and matching export templates on a Windows machine. Runtime, export, and target-device performance remain unverified until those commands are actually run.


## Production implementation update — 2026-12-23

The current branch now includes the bounded exploration/inventory loop, one-step shelter upgrade, supply-run objective, pause menu, and schema-v4 persistence for searched containers, consumed loose pickups, zombie state, shelter progress and objective completion. The Windows export preset and build helper are committed. Binary export and all runtime gates are still pending; do not distribute this branch as a verified release.
