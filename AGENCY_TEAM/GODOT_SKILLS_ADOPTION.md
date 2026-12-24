# AFTER ZERO — Godot Skill Adoption Review

**Status:** Source-reviewed; selective adoption approved for the isolated agency/tooling branch only.  
**Branch:** `agency/godot-skills-adoption`  
**Scope:** Reusable engineering workflows for AFTER ZERO. This document does not install a runtime, add game dependencies, change gameplay code, or claim that independent agents are running.

## Decision

Retain the existing AFTER ZERO role team and the project's canonical memory system. Retain ECC as the general engineering-process reference. Use **TheMarco/godot-game-skills** as the primary Godot-specific workflow source, selectively:

| Source skill | AFTER ZERO use | Adoption |
|---|---|---|
| `godot-dev-director` | Coordinate cross-system Godot work while preserving current architecture and scope | Adopt workflow principles |
| `godot-game-verification` | Design deterministic, bounded checks with explicit success criteria and machine-readable reports | Adopt after adapting runner/manifest to project |
| `godot-procedural-worlds` | Deterministic generation, canonical ownership, streamed state, safe replacement | Adopt selectively; align to P2 contracts |
| `godot-performance-workflows` | Comparable measurements and evidence-based optimization | Adopt when performance benchmarking becomes active |

The other four skills (3D prop integration, horror pacing, analog presentation, environment wear) remain optional future references. Do not load them into every task; activate only when a corresponding game feature exists and is in scope.

## Secondary source: vl4dt/godot-skills

This package offers useful reference material for GDScript patterns, architecture, debugging and code review. It is not the primary source for this project.

- Reuse only general, verified concepts such as typed interfaces, focused composition, explicit ownership and review checklists.
- Do not copy its generic save-system examples into P2. AFTER ZERO already has project-specific snapshot, integrity, migration and compatibility contracts; generic ResourceSaver/JSON examples are not a replacement.
- Do not adopt its recommendation to standardize all projects on gdUnit4 without a separate project decision and compatibility assessment.
- Its published skill metadata and README describe Godot 4.7 coverage (including 4.7-specific features); Godot 4.8 compatibility is not established by that claim.

## Compatibility and evidence guardrails

1. TheMarco's published validation notes report testing on Godot 4.7.2, macOS, Python 3.14.6 and the Compatibility renderer. They do not establish Godot 4.8 compatibility, Windows/Linux parity, Forward+/Mobile renderer parity, or AFTER ZERO integration.
2. Treat the four selected skills as engineering guidance, not authoritative engine API documentation. Verify version-sensitive APIs against the project's actual Godot target and official documentation before use.
3. Do not import Godot 4.7-only APIs or migration recommendations into the 4.8 project without explicit verification.
4. TheMarco's check runner has useful fail-closed reporting concepts: bounded execution, explicit success markers, error scanning, fresh reports, and separation of structural assertions from rendered checks. Reuse those criteria only after reviewing the script and adapting it to existing AFTER ZERO test conventions.
5. Keep existing Python validation and GDScript test structure. No test framework replacement, new plugin, MCP bridge, npm dependency, or runtime service is authorized by this review.
6. Do not infer success from a zero exit code alone. Report source review, static checks, executed automated tests, engine tests, and user acceptance as separate evidence levels.
7. No manual prototype test is assigned to the user. No merge is performed without explicit approval.

## License and supply-chain notes

Both reviewed Godot skill repositories declare MIT licensing. If any source files, scripts, or substantial text are later copied or adapted into this repository, preserve the applicable copyright and MIT license notices and record the upstream revision. This review document contains an adoption decision and links; it does not vendor upstream code.

Before executing any third-party installer or script, inspect its exact revision and contents. Prefer a reviewed, pinned snapshot over a moving default branch. TheMarco's installer supports a dry-run and skips existing same-named skills by default; do not use force replacement without reviewing the destination and backup behavior.

## Reviewed upstream revisions

- TheMarco/godot-game-skills — `06c2366a90ed6f5a286583e069c8358a351696d8` (MIT; validation notes report Godot 4.7.2).
- vl4dt/godot-skills — `1ae280d35f2cc3931d4d8eb63f4bac82d6acf4a0` (MIT; published coverage through Godot 4.7).
- affaan-m/ECC was reviewed at its current public README; no ECC files were copied.

## Upstream references reviewed

- TheMarco Godot Game Skills: https://github.com/TheMarco/godot-game-skills
- TheMarco user handbook: https://github.com/TheMarco/godot-game-skills/blob/main/docs/USER_HANDBOOK.md
- TheMarco validation notes: https://github.com/TheMarco/godot-game-skills/blob/main/docs/VALIDATION.md
- TheMarco verification skill: https://github.com/TheMarco/godot-game-skills/blob/main/skills/godot-game-verification/SKILL.md
- TheMarco procedural worlds skill: https://github.com/TheMarco/godot-game-skills/blob/main/skills/godot-procedural-worlds/SKILL.md
- vl4dt Godot Skills: https://github.com/vl4dt/godot-skills
- vl4dt headless workflow: https://github.com/vl4dt/godot-skills/blob/main/skills/godot-headless-workflow/SKILL.md
- ECC: https://github.com/affaan-m/ECC

## Next implementation sequence

1. Translate the selected principles into AFTER ZERO-specific skill instructions; do not copy all upstream skills wholesale.
2. Start with a project-specific verification workflow that preserves current tests and adds evidence/report discipline.
3. Add a P2-focused procedural-world workflow aligned to the existing deterministic generation, chunk ownership and persistence contracts.
4. Keep performance benchmarking and other feature-specific skills dormant until their relevant P2/game work is ready.
5. Review the resulting files and source changes independently before considering broader adoption.
