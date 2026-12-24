# AFTER ZERO — AZ-START-001 Production Baseline Audit

**Status:** Audit snapshot prepared from GitHub source and approved decision records  
**Audit date:** 2026-12-24  
**Reviewed development branch:** `work/p2-b-catalog-integration`  
**Purpose:** Establish a traceable production baseline and the next dependency-ordered work.  
**Authority:** This report summarizes existing evidence. It does not supersede approved decisions, authorize new gameplay scope, mark runtime gates passed, or approve a merge.

## 1. Product baseline

- Windows PC, single-player, fully offline, stylized 3D isometric zombie-survival game.
- The five approved pillars remain meaningful survival, dynamic world, survivor community, legacy/generational succession, and choice/consequence.
- The long-term target is a large continuous seed-based city; the current six-family connected sample is an engineering foundation, not the finished city.
- The project remains real-cost-zero. Asset, tool and service licensing must be checked before adoption.
- The first personal user playtest is deferred until the complete approved game and release QA are ready. Intermediate builds are internal validation artifacts only.
- The user's fixed laptop is the weakest required product target under DEC-062: Intel Core i3-1005G1, 4 GB RAM (3.8 GB usable), Intel UHD integrated graphics, Windows 10 Pro. The target is acceptable visual quality and performance on this baseline, with scalable improvements on stronger PCs. DEC-063 establishes 40 FPS as the ordinary-scene floor target and 50 FPS as the preferred target; resolution, 1% lows, frametime envelope, memory limits and exact benchmark scenes remain open. No current performance pass is claimed.

## 2. Management-stage baseline

| Governance stage | Current disposition | Evidence / qualification |
|---|---|---|
| 0 — Governance | Completed | `PROJECT_GOVERNANCE.md`; DEC-065 authorization and current repository boundaries recorded |
| 1 — Product definition | Completed | `PRODUCT_SCOPE.md`; MVP boundary approved under DEC-060 |
| 2 — Current-state audit | Completed as a historical repository audit | `CURRENT_STATE_AUDIT.md`; its original clean-workspace snapshot predates the current production branches and must not be used as current source status |
| 3 — Technical architecture | Design complete; engine validation open | `TECHNICAL_ARCHITECTURE_PLAN.md` and `STAGE_3_EXIT_REVIEW.md`; Godot 4.8 is the engine baseline, renderer and runtime suitability remain unverified |
| 4 — Art/audio/UX plan | Not started | Must be planned without prematurely locking final assets or art scope |
| 5 — Executable production roadmap | Not started as a governance-stage exit | The product roadmap exists, but it contains historical addenda and must be reconciled with current package evidence |
| 6 — Dynamic AI/tool allocation | Not started | Task-specific selection; zero-cost and actual-access checks required |
| 7 — QA and release system | Not started as a governance-stage exit | Existing test runners and gates exist; consolidated release QA plan still required |
| 8 — Daily production management | Not started | Status dashboard, WIP policy, blocker and evidence cadence still to be formalized |

DEC-065 authorizes controlled production before stages 4–8 are complete. Those stages remain required management work and should continue where useful; their incompleteness is not a blanket production blocker.

## 3. Implementation baseline — source integration versus runtime acceptance

| Area | Source disposition recorded by current branch documents | Runtime / acceptance disposition |
|---|---|---|
| P0 — Technical foundation | Source foundation and source-level readiness are integrated | Godot 4.8 import/parser, launch, Windows export, clean-install execution and target-device performance remain unverified |
| P1-A–P1-F — Survival/injury | Source integration recorded complete for the current connected sample | Gameplay behavior, migration, balance, persistence and engine acceptance remain open |
| P2-A — Architecture/persistence | Staged restore, coordinator barriers, versioned world snapshot/manifest, compatibility registry, entity/event/aggregate records and rollback paths are source-integrated | Migration, corruption/recovery, crash-point, rollback, disk durability and Godot runtime tests remain open |
| P2-B — Macro/catalog/startup | Six-family authored macro catalog v2, replaceable primitive archetype catalog, exact-version restore, district-region provenance, startup/restore handshake and runtime bootstrap are source-integrated | Catalog/hash/startup/restore fixtures, scene activation, collision/navigation and Godot runtime remain unverified; primitive archetypes are temporary placeholders |
| P2-C — District composition | Geometry-derived frontage sites, bounded parcels, connected local-street spurs, six-family deterministic composition and canonical content envelope are source-integrated | Python/GDScript conformance and Godot geometry validation remain open |
| P2-D — Chunk/runtime | Descriptor provenance, half-open projection, persistent-delta handoff, scene materialization, runtime bridge and streaming planner are source-integrated | Python/GDScript fixtures, SceneTree, collision/navigation, seams, unload/restore and performance remain unverified |
| P2-E — Distant simulation | Versioned aggregates, durable event queue/inbox/outbox semantics, transaction hooks, bounded dispatch/reconciliation and clock integration are source-integrated | Transaction/replay/reconciliation and Godot integration remain unverified; P3/P4 domain handlers are not P2 deliverables |
| P2-F — Time/presentation | Read-only authoritative-clock adapter, presentation curve, renderer controller and main-scene lighting integration are source-integrated | GDScript execution and visual/readability/performance review remain open |
| P2-G — Scale/performance | Initial engineering baselines, deterministic comparison fixtures and source-level caps/budgets are integrated | No runtime benchmark is claimed; target-device frame-time, memory, navigation, streaming and persistence measurements remain open |

The 2026-12-24 `P2_A_EXIT_REVIEW.md` is the current consolidated source reconciliation for P2-A through P2-G. The P2-B authored-catalog gate supplies additional startup/catalog detail. Older roadmap entries that say P2-A is merely a reference prototype or P2-B..P2-G are not started are historical and superseded by these later source reconciliations.

## 4. Validation evidence and explicit non-evidence

- The current static inventory recorded by the latest P2-A review is 200 Python unittest methods across 10 modules, plus RNG vectors. This is a source inventory, not a test result.
- A Python pre-Godot runner returned exit code 0 on an earlier source snapshot. Later code and test-source changes followed; that historical pass does not certify the current branch state.
- The exact latest-head Python suite is **NOT RUN**.
- The unified Godot 4.8 runner and all eight SceneTree fixtures are **NOT RUN**.
- Godot 4.8 import/parser, scene launch, Save/Load under engine execution, Windows export, clean exported-build launch and target-laptop performance are **NOT VERIFIED**.
- Earlier GitHub Actions failures occurred before runner steps began; they are infrastructure/provisioning failures, not failed game tests and not successful test runs.
- No current P0/P1/P2 area is runtime-accepted. Source presence, authored tests, static checks and GitHub read-back do not substitute for engine execution.

## 5. P3 boundary and dependency map

DEC-095 approves P3's design direction only: Option B hierarchical near/far ecology, S2 vision plus discrete hearing stimuli, and the P3-A through P3-E order. It does **not** authorize gameplay implementation or numerical balance selection.

| Package | Dependency / gate |
|---|---|
| P3-A — Perception and threat memory | Requires P2 staged canonical entity-payload update capability before runtime persistence |
| P3-B — Pursuit and encounter behavior | Depends on P3-A contracts and must preserve approved encounter, bite, Health and infection boundaries |
| P3-C — Deterministic group coordination | Requires P2 staged optional-record updates for group records |
| P3-D — Near/far handoff and migration | Requires Save v7 migration and a P2 transaction spanning entity/optional records, aggregates, outbox/inbox receipts and event resolution |
| P3-E — Regional threat distribution/world response | Depends on the P3-D cohort/handoff contract and P2 bounded catch-up adapter |

The P3 contract branch and PR #3 remain draft documentation. No P3 gameplay implementation or numerical tuning is authorized by DEC-095 alone. The 24-hour active infection window and separate 48-hour critical rescue window remain governed by DEC-041/040; P3 must not redefine them.

## 6. Open decisions that must not be silently inferred

- DB-04: physical chunk dimensions remain open pending representative Godot and performance evidence.
- DB-17: final city footprint and density remain open pending comparable sample measurements and product approval.
- Renderer: Godot 4.8 is the engine baseline; Compatibility is only a provisional/initial validation candidate. Final renderer selection requires representative exported-build comparison and a recorded decision.
- Performance: 40–50 FPS is an approved target direction under DEC-063, not an achieved result. Resolution, 1% lows, exact scene mix, frametime distribution and memory acceptance criteria remain to be defined and measured.
- Temporary primitive district archetypes are replaceable engineering placeholders, not approved final art.
- P3 sensory thresholds, memory decay, group capacity, migration/population rates and regional threat formulas remain placeholders.
- Save/recovery UX and any other open items in the decision register remain open until evidence and approval close them.

## 7. Documentation conflicts found during audit

These conflicts are recorded for controlled reconciliation; this report does not silently change the underlying decisions.

1. `TECHNICAL_ARCHITECTURE_PLAN.md` still contains an old blanket gate saying no implementation until stages 0–8 are complete. This is superseded by DEC-065 and the corrected `PROJECT_GOVERNANCE.md`.
2. The architecture plan's opening status and parts of `STAGE_3_EXIT_REVIEW.md` describe Compatibility as selected, while DEC-066 and the architecture plan's renderer section treat it as provisional/open pending benchmark. The controlling interpretation is: Godot 4.8 baseline approved; final renderer not approved.
3. `STAGE_3_EXIT_REVIEW.md` contains an older statement that the user's laptop is not the player hardware floor. This conflicts with DEC-062; DEC-062 and the later governance Section 12 control.
4. `P2_B_AUTHORED_MACRO_CATALOG_GATE.md` mentions 40×40 chunks among initial sample baselines, while DB-04 and the approved DB-16/DB-17 boundary keep physical chunk dimensions and final city scale/density open. Do not treat 40×40 as a final approved production chunk size.
5. `CURRENT_STATE_AUDIT.md` describes an earlier documentation-only repository snapshot. Its historical inventory is useful context but not the current active branch/source inventory.

## 8. Immediate work package sequence

1. **AZ-START-002 — Evidence and decision reconciliation: COMPLETED (2026-12-24).** Corrected the stale DEC-065 production gate, Godot 4.8/renderer status, DEC-062/063 hardware target wording, and the provisional 40×40 chunk statement. All affected files were fetched again and checked; no approved decision or source code changed.
2. **AZ-START-003 — Current-head validation execution: BLOCKED / NOT RUN.** Snapshot reviewed: `92c38fff9a3e9734a2c28306312f5f2211648951`. The current environment has Python 3.13.5 but no project checkout or Godot 4.8 binary, and no CI run/status is attached. Do not request intermediate manual playtesting; keep automated gates NOT RUN until an appropriate environment is available.
3. **AZ-START-004 — P2/P3 interface closure: OPTION A AND VERSIONED TOMBSTONES APPROVED; COMPOSITE API AUTHORED; RUNTIME ACCEPTANCE NOT VERIFIED.** Source-grounded gap matrix: `docs/AZ_START_004_P2_P3_INTERFACE_GAP_MATRIX.md`; implementation contract: `docs/P2_GENERIC_TRANSACTION_IMPLEMENTATION_CONTRACT.md`. `P2WorldPersistence.commit_composite_transaction` now stages entity/index, optional-record, aggregate and event-queue candidates; applies outbox/inbox work; and stores deterministic replay receipts in the existing manifest-covered optional-record collection. GDScript fixtures cover successful multi-participant commit, aggregate/outbox/inbox abort boundaries, exact replay, conflict and snapshot restore. The source/test changes and documentation are on `work/p2-b-catalog-integration`; authored fixtures have NOT RUN because this environment has no Godot 4.8 binary or project checkout. Python pre-Godot workflow runs #32/#35/#36 and Godot workflow run #209 ended in job failure before any steps were reported; logs were unavailable, so no test execution or source-level test failure can be inferred. The Godot workflow now targets this working branch and includes the P2 SceneTree fixture, but runtime acceptance remains NOT VERIFIED. SaveManager v7 migration policy remains separately unresolved and untouched. P3 gameplay remains unauthorized.
4. **AZ-START-005 — Stages 4–8 production planning:** art/audio/UX pipeline, milestone/task/dependency roadmap, task-specific free tool allocation, QA/release checklist and operating dashboard.

## 9. Risk register

| Risk | Severity | Evidence / mitigation |
|---|---|---|
| Runtime correctness is unknown | Critical | Eight Godot fixtures and parser/import remain NOT RUN; do not promote source completion to runtime acceptance |
| Low-end hardware feasibility | Critical | DEC-062/063 target the fixed 4 GB laptop at 40–50 FPS; measure exported builds and memory before claiming feasibility |
| Save/restore durability | Critical | Engine-level migration, rollback, corruption, interruption and disk durability fixtures remain open |
| Chunk/city scale overcommitment | High | DB-04/DB-17 open; retain provisional sample data and defer final scale decisions |
| Placeholder art mistaken for final content | High | Clearly tag and replace primitive archetypes through a later approved art pipeline |
| P3 starts before infrastructure is ready | High | P3-A/C/D have explicit P2 transaction/API dependencies; DEC-095 is not gameplay authorization |
| Documentation drift | High | Historical addenda conflict; use dated current exit reviews and decision register, then reconcile stale text |
| Zero-cost/tool licensing breach | High | Verify actual cost, commercial rights, offline behavior and hardware footprint before adoption |

## 10. Change-control note

This audit preserves all existing branches, code, assets, contracts and decisions. It does not merge PRs, delete artifacts, change gameplay, select a renderer, approve city/chunk dimensions, start P3 implementation or request an intermediate user playtest.
