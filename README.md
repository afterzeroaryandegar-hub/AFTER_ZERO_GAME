# AFTER_ZERO_GAME
Development repository for AFTER ZERO — a 3D isometric zombie survival game. Contains the game's source code, systems, assets, documentation, and development tools. The original repository remains dedicated to project memory and approved design decisions.


## Open the first prototype

1. Use Godot **4.8**.
2. In the Project Manager, choose **Import** and select this repository folder's `project.godot`.
3. Open the project and press **F6/F5** (or the Run Project button).
4. Move the placeholder character with **WASD** or the **arrow keys**.

The first scene is intentionally primitive: a ground plane, capsule placeholder, orthographic isometric-style camera and basic movement. It is a foundation for validation, not a representative art-quality build.

## Current verification status

Source files have been committed, but the project has **not yet been imported or run locally** in Godot 4.8. Renderer suitability, laptop performance, exported builds and the 40–50 FPS target remain unverified. See [Build Status](docs/BUILD_STATUS.md).


## Automated checks

A GitHub Actions workflow at `.github/workflows/godot-smoke-test.yml` is configured to import and launch the project with Godot 4.8 in headless mode. Its first successful run has not yet been confirmed. Automated Linux smoke checks do not establish Windows laptop performance or release readiness.


## Current gameplay prototype

The current source milestone includes a controllable player, one simple zombie that detects and pursues the player, periodic contact-range damage, and a minimal health display. This is an early mechanics slice only; runtime behavior is pending automated validation and it is not a release build.


**CI status:** GitHub recognizes the Godot smoke-test workflow, but current runs stop before a runner starts (no steps/logs). Project import and runtime validation are therefore still pending; this is not recorded as a passing or code-failing Godot test.


The prototype tracks hunger, thirst, fatigue, environmental exposure, general illness, physical injuries and zombie infection. Food restores 35 hunger; clean water restores 40 thirst. These survival values follow the approved P1 design decisions, but runtime validation is still pending.


## Safehouse and saving

A small safehouse is present in the prototype. Move close to the safehouse and press **E** to save the player's Health, needs, simulation clock, injury/infection cases, treatments, inventory and world state. A compatible save is loaded automatically when the game starts. The current implementation uses one local save slot with a backup file; it is an early prototype and has not yet been runtime-tested.


## Survival consequences

If hunger or thirst reaches zero, the player begins taking periodic damage. At zero health the run ends; press **R** to restart. These are early prototype rules and remain subject to balancing.

## Automated smoke tests

The repository includes a headless integration script at `tests/smoke_test.gd`. GitHub Actions is configured to import the project, launch the main scene and run scene/save/survival checks. The test suite is not considered passed until a workflow run actually executes it.


## Current P1 controls (source implementation)

- **E** — interact / search / safehouse save
- **F / G** — consume food / clean water
- **B** — upgrade the MVP safehouse barricade
- **J / K** — start two-hour rest / safe eight-hour sleep (at the safehouse)
- **T** — start eligible medical treatments (at the safehouse)
- **M / N** — use general medicine / special zombie anti-infection medicine
- **Escape** — pause; explicit Resume is required after focus loss

These controls and the P1 systems are source-implemented but have not yet been executed in Godot 4.8. See [Build Status](docs/BUILD_STATUS.md) for the exact remaining gaps and validation state.
