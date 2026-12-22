# AFTER ZERO — Build Status

**Current milestone:** First 3D foundation  
**Engine baseline:** Godot 4.8 (user-confirmed installed version)  
**Initial renderer:** Compatibility — provisional low-overhead choice; not yet benchmark-approved  
**Production branch:** `production/first-playable-foundation`

## Implemented in source

- Godot project configuration and main scene entry point.
- Minimal 3D ground plane with collision.
- Primitive player placeholder with collision.
- Camera configured for an isometric-style orthographic view.
- Camera-relative WASD and arrow-key movement.
- Low-cost initial lighting with real-time shadows disabled.
- Generated Godot/editor/export folders excluded from Git.

## Not yet verified

- Project import and parse in Godot 4.8.
- Scene launch and player movement on the user's Windows laptop.
- Exported Windows build.
- Renderer suitability and visual quality.
- 40 FPS floor / 50 FPS preferred target.
- Memory use, frame-time distribution, stutter and stability.

No successful local run or performance benchmark is claimed by this document. The next verification must happen in the installed Godot 4.8 editor on the target laptop.


## Automated validation pipeline

- Added GitHub Actions workflow: `.github/workflows/godot-smoke-test.yml`.
- Intended checks: install Godot 4.8 headless, import/parse the project, then launch the main scene headlessly.
- Workflow file has been committed and read back exactly.
- Workflow execution status: **PENDING / no run result returned yet**. Do not treat this as a passing test.
- This automated pipeline does not replace final testing on the target Windows laptop or release QA.


## First gameplay-loop source milestone

- Added a separate low-cost zombie placeholder scene.
- Added a lightweight idle / pursue / attack state loop using direct distance checks (no navigation mesh or pathfinding yet).
- Added a player health value and damage receiver.
- Added a minimal HUD health label.
- Integrated one zombie into the main test scene.
- Zombie detection, pursuit, attack cadence, player damage and HUD behavior are **NOT YET RUNTIME-VERIFIED**.
- No death/respawn loop, zombie animation, patrol, obstacle navigation, inventory, scavenging or survival meters are implemented in this slice.
