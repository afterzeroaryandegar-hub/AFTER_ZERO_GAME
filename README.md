# AFTER ZERO

AFTER ZERO is a 3D isometric zombie-survival project for Windows PC, designed as an offline single-player experience. This repository contains the game source, validation tools and technical documentation.

## Current development status — 2026-12-24

The active workstream is the pre-Godot completion and verification of **P0–P2**.

- **P0:** project configuration and source-level readiness checks are complete.
- **P1:** survival, needs, injury, infection, treatment and persistence systems are source-integrated.
- **P2:** world persistence, versioned authored macro catalog, six district families, deterministic district content, chunk streaming/materialization, distant simulation infrastructure and time presentation are source-integrated.
- **P3–P8:** subsequent production phases; not claimed as implemented here.

The unified Python pre-Godot validation runner completed successfully on 2026-12-24 with exit code 0. It reported all discovered Python validation tests and P2 RNG golden vectors passed. The terminal excerpt used for the status record omitted the exact unittest count, so no total is claimed.

**Important:** Python validation is not Godot acceptance. Godot 4.8 import/parser, the eight-fixture P1/P2 runtime suite, GDScript/Python parity, SceneTree behavior, real save/load and rollback, Windows export, and target-hardware performance remain unverified. See [Build Status](docs/BUILD_STATUS.md) and [P2 Exit Review](docs/P2_A_EXIT_REVIEW.md).

## Approved development constraints

- Godot 4.8 is the engine baseline; Compatibility is the initial validation renderer, not a benchmark-proven final choice.
- The six primitive district scenes are explicitly temporary, replaceable placeholders—not final art or a decision about final city scale/density.
- The project remains within its approved bounded MVP scope while preserving the longer-term product vision.
- Personal/manual playtesting is deferred until the complete deliverable is ready.

## Validation entry points

From the repository root:

```bash
python tools/validation/run_project_python_validation.py
```

After the Python pre-Godot audit is fully closed, run the Godot 4.8 acceptance suite on the development laptop:

```bash
python tools/validation/run_p2_godot_validation.py
```

The Godot runner performs project import/parser validation and executes the combined P1/P2 fixtures. A successful Python run must never be described as a Godot runtime pass.

## Repository workflow

The current work branch is `work/p2-b-catalog-integration`. Changes remain on this branch; no merge or pull request is implied by source updates. See the project documentation for detailed architecture, decisions, phase gates and release criteria.
