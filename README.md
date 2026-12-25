# AFTER ZERO

AFTER ZERO is a Windows-first, single-player, offline 3D survival game with a third-person/isometric presentation. The project is built with Godot 4.8 under a real-cost-zero development policy.

## Current status

The authoritative dated status is **[docs/PROJECT_STATUS.md](docs/PROJECT_STATUS.md)**. It records the reviewed branch/commit, production package state, governance stages, exact test evidence and open acceptance gates.

At the 2026-12-26 snapshot:
- P0–P2 source integration is recorded complete for the approved bounded foundation and connected P2 sample.
- Targeted tests have passed at the exact checkpoints listed in the status document; this is not a full current-HEAD runtime acceptance.
- Godot import/startup, full integration acceptance, Windows export and target-hardware benchmarks remain open.
- P3 is proposal/contract work only; gameplay implementation is not authorized.
- P4–P8 are not complete production packages.

## Project references

- [Authoritative project status](docs/PROJECT_STATUS.md)
- [Technical build/test evidence](docs/BUILD_STATUS.md)
- [Full product roadmap](docs/FINAL_PRODUCT_ROADMAP.md)
- [Project governance](docs/PROJECT_GOVERNANCE.md)
- [Product scope](docs/PRODUCT_SCOPE.md)

## Approved constraints

- Godot 4.8 is the engine baseline. Compatibility is an initial validation renderer, not a benchmark-proven final choice.
- The six P2 primitive district scenes are temporary, replaceable engineering placeholders, not final art or a final city-scale decision.
- The first personal user playtest is deferred until the complete final game and release QA are ready.
- No paid service, API, asset or compute dependency may be introduced without explicit approval.
- Source integration, test authoring, test execution, runtime acceptance and final delivery are separate milestones.

## Repository workflow

Production source remains on `work/p2-b-catalog-integration`. This documentation synchronization is isolated on `docs/project-memory-refresh-2026-12-26`; it does not modify game code or merge production branches.
