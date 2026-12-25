# AFTER ZERO — Build and Validation Status

**Authoritative snapshot:** 2026-12-26  
**Status source:** [PROJECT_STATUS.md](PROJECT_STATUS.md)  
**Reviewed game branch:** `work/p2-b-catalog-integration`  
**Reviewed HEAD:** `891d17a5758139fd46d7392afbce23e6f105b1df`  
**Engine baseline:** Godot 4.8

> This file records current validation evidence only. Detailed older build logs are preserved in [archive/BUILD_STATUS-HISTORY-2026-12-26.md](archive/BUILD_STATUS-HISTORY-2026-12-26.md). Historical counts, branch names, old milestone labels and old runtime assumptions must not be treated as current.

## 1. Confirmed test executions

| Test | Result | Exact checkpoint | Interpretation |
|---|---|---|---|
| `tests/p2_save_integrity_test.gd` | **31 passed, 0 failed; exit 0** | `891d17a` | Current reviewed HEAD; targeted P2 save-integrity coverage only |
| `tests/p1_foundation_test.gd` | **162 checks, 0 failures** | `29930de` | Previous checkpoint; not rerun after `891d17a` |
| Targeted Python tests | **48 passed** | Prior reported run; exact current-HEAD parity not established | Historical targeted evidence, not a full latest-head suite claim |

Do not broaden any of these results into a full project/runtime pass.

## 2. Not Run / Not Verified

- Full Python validation suite against `891d17a`.
- Complete combined P1/P2 Godot validation suite against `891d17a`.
- Full Godot 4.8 project import/parser and main-scene startup acceptance, except where a specific test execution demonstrably covered a path.
- End-to-end world startup/restore, chunk streaming/materialization, Navigation/collision, scene lifecycle and large-world behavior.
- Comprehensive save/load migration, fault-injection, rollback and physical-storage durability acceptance.
- Windows x86_64 export, clean installation/launch and final release packaging.
- Target-hardware performance, frame-time distribution, FPS, memory, streaming and long-session stability.
- Final renderer selection and final city-scale benchmark.

These are open acceptance gates, not evidence of failure.

## 3. Source integration status

- **P0:** source foundation integrated; runtime/export/performance acceptance open.
- **P1:** approved survival, health, injury, infection, treatment and persistence source integration present; full current-HEAD acceptance open.
- **P2-A–P2-G:** source integration recorded complete for the approved connected six-family sample; full engine/runtime and benchmark acceptance open.
- **P3:** proposal/contracts only; gameplay implementation not authorized.
- **P4–P8:** not complete production packages.

## 4. Validation discipline

1. Always record the exact commit SHA tested.
2. Separate source inspection, Python reference tests, GDScript tests, Godot import/parser, SceneTree runtime, exported build and target-device benchmark.
3. A test authored but not executed is **NOT RUN**.
4. A test passed on an earlier commit is historical evidence, not a pass on HEAD.
5. Do not rerun already-passed tests without a concrete regression reason.
6. When validation is necessary, select the narrowest test that covers the changed code path and state why it is needed.
7. Do not ask the user for intermediate manual playtesting; the first personal playtest remains deferred until the complete final game is ready.

## 5. Archived evidence

Older dated build notes remain preserved in [BUILD_STATUS-HISTORY-2026-12-26.md](archive/BUILD_STATUS-HISTORY-2026-12-26.md). Use them to trace historical development only. If an old statement conflicts with this file or the current status document, the dated current snapshot takes precedence until a newer verified update replaces it.
