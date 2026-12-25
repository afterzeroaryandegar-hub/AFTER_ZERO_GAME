# AFTER ZERO — AZ-START-001 Production Plan

> **Current status authority (2026-12-26):** use [docs/PROJECT_STATUS.md](PROJECT_STATUS.md) for the reviewed branch/commit, actual package status and test evidence. This plan defines sequencing and acceptance discipline; dated package notes below are historical and must not override the current status snapshot.


**Status:** Initial controlled production plan — baseline audit completed; work-package execution pending  
**Date:** 2026-12-24  
**Companion baseline:** `docs/AZ_START_001_BASELINE_AUDIT.md`  
**Authority:** Approved product scope, decision register, current source contracts and corrected project governance. This plan organizes approved work; it does not create new product decisions.

## 1. Production control model

- ChatGPT is the central project manager and the user's sole coordination interface.
- Maintain one active execution workstream at a time. Management stages 4–8 may be advanced in parallel as documentation/planning where useful, without fragmenting implementation.
- Use small, reversible, reviewable commits. Preserve existing source, assets, branches, decisions and historical records.
- No merge, destructive cleanup, paid dependency, product-scope expansion or material architecture/design change without the required explicit approval.
- A task is complete only when its acceptance evidence is recorded. Source integration, test authoring, test execution and runtime acceptance are separate states.
- User manual playtesting remains deferred until the complete final game and release QA are ready. Internal automated/source/runtime validation remains a production responsibility; inaccessible tests stay NOT RUN / NOT VERIFIED.

## 2. Roadmap hierarchy

The project uses two complementary levels that must not be conflated:

1. **Governance stages 0–8** — studio/process maturity recorded in `PROJECT_GOVERNANCE.md`.
2. **Technical/product packages P0–P8** — engineering and product delivery packages recorded in `FINAL_PRODUCT_ROADMAP.md`.

The governance stages are not replacements for P0–P8, and a governance-stage completion does not mean a product package passed its technical acceptance gates.

## 3. Product delivery roadmap

| Package | Scope | Current status | Exit evidence |
|---|---|---|---|
| P0 — Technical foundation | Engine project, lifecycle, persistence foundation, CI and runtime readiness | Source foundation integrated; runtime acceptance open | Godot 4.8 import/parser, main-scene launch, automated smoke, persistence/migration, Windows export, clean launch and hardware evidence |
| P1 — Survival/injury simulation | Six approved needs, Health, injury, treatment, infection and encounter integration | P1-A–P1-F source integration recorded complete for the connected sample | Python/GDScript parity, Godot behavior, save/migration, survival/injury regression and approved UX/balance evidence |
| P2 — Persistent city/world | Authored macro, six district families, deterministic composition, chunk lifecycle, persistence, events, distant simulation and presentation | P2-A–P2-G source integration recorded complete for the approved six-family sample | Current-head Python, GDScript parity, eight Godot SceneTree fixtures, startup/restore, collision/navigation, seams, persistence, performance and scale evidence |
| P3 — Zombie ecology | Perception, threat memory, pursuit/encounter, groups, near/far migration, regional threat | Architecture and contract work approved/in progress; gameplay implementation not authorized by DEC-095 alone | Package-specific domain contracts, P2 API readiness, approval, deterministic Python/GDScript parity, Godot physics/SceneTree, persistence and near/far evidence |
| P4 — Survivor community | Recruitment, survivor identity/skills/needs/roles, resource economy, shelter operations, relationships and defense | Not started | Approved domain contracts, persistence/transaction ownership, autonomous simulation, UX readability and integration evidence |
| P5 — Legacy/succession | Community history, successor eligibility/selection, continuity and lasting death consequences | Not started | Approved succession rules and validated death-to-successor loop with save continuity |
| P6 — Content/presentation | Final characters, zombies, buildings/interiors, animation, audio, VFX, UI/UX, lighting, graphics profiles and accessibility | Not started; primitive P2 archetypes are placeholders only | Approved art direction/pipeline, asset provenance/licensing, visual consistency, animation/audio integration and scalable presentation |
| P7 — Full-game integration/QA | Long-horizon progression, balance, integration, recovery, performance, memory and stability | Not started | Full regression, long-session, corrupted-save/recovery, performance, offline and release-candidate evidence |
| P8 — Release/delivery | Reproducible Windows x86_64 build, packaging, versioning, documentation and release audit | Not started | Release checklist, representative hardware verification, licensing audit, install/launch verification and complete delivery documentation |

The 50–100-hour experience is a design aspiration, not a measured or guaranteed playtime. It must not be represented as achieved until content and progression are integrated and tested.

## 4. Dependency map

```text
P0 technical/runtime foundation
  ├── P1 survival/injury runtime and persistence acceptance
  └── P2 world/persistence runtime acceptance
        ├── P3-A perception + threat memory
        │     └── P3-B pursuit + encounter behavior
        ├── P3-C deterministic group coordination
        └── P3-D near/far handoff + migration
              └── P3-E regional threat distribution/world response

P2 generic persistence, entity registry, event queue and aggregate store
  ├── P3-A canonical entity-payload update capability
  ├── P3-C staged optional/group-record update capability
  └── P3-D composite transaction across entity/optional records,
       aggregates, outbox/inbox receipts and event resolution

P3 threat/world outputs + P2 world/event framework
  └── P4 survivor/community simulation and shelter response
        └── P5 succession and persistent legacy

P0–P5 stable system contracts + Stage 4 art/UX direction
  └── P6 final content and presentation
        └── P7 full integration, balance and release QA
              └── P8 release candidate and delivery
```

Dependency rules:
- P3-A/C/D runtime packages remain blocked on their explicit P2 capabilities; these are not optional refactors.
- P3-B must call existing approved encounter, Health, bite and infection boundaries; it must not duplicate them.
- P3-E may refine regional aggregate design in parallel, but implementation/parity acceptance depends on P3-D's cohort/handoff contract.
- P4 must consume P2 generic infrastructure and own its survivor/community domain rules. It must not create parallel clock, save, entity registry or event queue authorities.
- P5 depends on P4 community continuity and separately approved succession rules.
- P6 may prepare art direction, asset standards and replaceable prototypes while gameplay contracts mature; final asset production must not hard-code unresolved scale or unapproved mechanics.
- P7/P8 are downstream release gates, not substitutes for continuous validation during P0–P6.

## 5. Immediate work packages

### AZ-START-002 — Documentation and decision reconciliation
**Status:** COMPLETED — 2026-12-24  
**Priority:** Critical  
**Purpose:** Remove stale status statements without changing approved decisions.

Tasks:
1. Correct the obsolete blanket production gate in `TECHNICAL_ARCHITECTURE_PLAN.md` to reference DEC-065 and the current governance rule.
2. Align renderer wording across the architecture plan and Stage 3 review: Godot 4.8 baseline approved; Compatibility is provisional; final renderer remains open pending benchmark.
3. Align hardware wording with DEC-062/063: user's laptop is the weakest required product target; 40–50 FPS is a target, not achieved evidence.
4. Clarify that 40×40 in the P2-B gate is not an approved final physical chunk dimension while DB-04 remains open.
5. Mark stale roadmap and historical audit statements as superseded where needed; preserve history rather than deleting it.

Acceptance:
- Every corrected statement cites its controlling decision or current exit review.
- No approved decision is changed.
- Each edited file is fetched again from GitHub and checked.
- No source code, assets, branches or PR states are changed by this package.

### AZ-START-003 — Exact-revision validation readiness
**Status:** BLOCKED / NOT RUN — environment lacks project checkout and Godot 4.8  
**Pinned code/test snapshot reviewed:** `92c38fff9a3e9734a2c28306312f5f2211648951`  
**Priority:** Critical  
**Purpose:** Replace source-only confidence with reproducible test evidence.

Tasks:
1. Snapshot reviewed for this validation attempt: `92c38fff9a3e9734a2c28306312f5f2211648951`. No source-code or test changes were made after that snapshot in this workstream.
2. The current ChatGPT execution environment has Python 3.13.5 but no project checkout and no Godot/Godot 4.8 binary. Therefore neither the Python project runner nor the Godot runner can be executed here. No workflow run or commit status is attached to the snapshot.
3. Run `python tools/validation/run_project_python_validation.py` only from a verified checkout of the exact target revision when an execution environment is available.
3. Record per-suite counts, exit code, environment and captured output; diagnose and fix only reproducible failures within approved scope.
4. Run `python tools/validation/run_p2_godot_validation.py` with the approved Godot 4.8 executable. The runner must perform import/parser validation and all eight SceneTree fixtures.
5. If Godot cannot run in the available environment, record the exact blocker and required environment action; do not convert it to PASS.
6. After automated tests, prepare exported Windows build, save/migration/recovery and hardware benchmark gates as the next validation sequence.

Acceptance:
- Results are tied to an exact commit SHA.
- Python PASS is reported separately from GDScript/Godot PASS.
- Godot import, each SceneTree fixture, export and target-device performance have independent statuses.
- No manual user playtest is requested for intermediate builds.

### AZ-START-004 — P2/P3 interface closure
**Status:** Option A AND VERSIONED TOMBSTONES APPROVED; P2 implementation IN PROGRESS  
**Priority:** High  
**Purpose:** Close the P2 persistence capability gaps without adding a parallel transaction authority or authorizing P3 gameplay.

Completed:
1. Source-grounded gap matrix: `docs/AZ_START_004_P2_P3_INTERFACE_GAP_MATRIX.md`.
2. Initial proposal and implementation contract; Option A and versioned tombstones approved by the product owner.
3. First P2 code slice: entity domain-payload CAS and optional-record CRUD with versioned tombstones.
4. Composite `commit_composite_transaction` authored in `P2WorldPersistence`: staged entity/index, optional-record, aggregate and event-queue candidates; outbox/inbox resolution; deterministic idempotency receipts; one synchronous publication boundary.
5. GDScript acceptance fixtures authored for success, replay, conflict, snapshot restore and staged participant aborts. Source and test files are committed and being read-back verified.

Remaining:
1. Review the final diff and run the Python project validation suite locally against the exact branch HEAD.
2. Run Godot 4.8 import/parser validation and the P2 SceneTree fixture locally against the same exact checkout. GitHub Actions is unavailable by product-owner confirmation; its dedicated workflow was removed. No parser/import or GDScript test result exists yet.
3. Resolve any static/runtime findings without changing snapshot v5 or manifest v2. If a schema bump proves unavoidable, stop for separate product-owner approval.
4. Keep SaveManager v7 migration policy separate and unresolved; no migration code in this work package.
5. Keep P3 domain reducers/gameplay and numeric tuning outside this authorization.

Acceptance:
- P2 owns generic storage/transaction mechanics; P3 owns domain schemas and consequences.
- Failed prepare/validation leaves all live participants and world revision unchanged.
- Exact transaction replay is idempotent and deterministic.
- No P3 gameplay code or numeric tuning is started without separate explicit authorization.

### AZ-START-005 — Governance stages 4–8
**Priority:** High; planning can proceed alongside technical work.

| Stage | Planned output |
|---|---|
| 4 — Art/audio/UX | Visual direction brief, character/environment style targets, camera/readability rules, animation/VFX/audio pipeline, UI flows, accessibility/localization, asset license/provenance checklist |
| 5 — Executable roadmap | Milestones, work-package IDs, dependencies, priority, acceptance criteria, risk-adjusted sequencing and estimate ranges |
| 6 — AI/tool allocation | Task-to-specialist matrix, free-tool eligibility, secure/self-contained handoff template and completion verification |
| 7 — QA/release | Test pyramid, severity/triage rules, evidence standards, regression matrix, performance/memory plan, Windows build/release checklist |
| 8 — Daily production management | Status ledger, one-active-workstream control, blocker/escalation rules, change log, review cadence and memory synchronization |

## 6. QA and acceptance policy

### Evidence ladder

| Evidence level | What it proves | What it does not prove |
|---|---|---|
| Static source inspection | Structure, references, obvious contract violations | Parser correctness or runtime behavior |
| Python reference tests | Engine-independent deterministic rules and reducers | GDScript parity or Godot behavior |
| GDScript parity fixtures | Script-level expected behavior when executed by Godot | Full scene lifecycle or exported-build behavior |
| Godot import/parser | Project resources and scripts parse/import in the pinned engine | Correct gameplay behavior |
| Godot SceneTree fixtures | Tested runtime lifecycle, persistence and integration paths | Full product quality or target-device performance |
| Exported Windows build | Packaging and standalone execution on tested configuration | Untested hardware classes or long-session stability |
| Target-device benchmark | Measured performance under recorded scenes/settings | Performance outside the measured workload/configuration |
| Final user playtest | Product-owner experience and acceptance after delivery readiness | Must not be requested on intermediate builds under DEC-067/068 |

### Required continuous test domains

- Deterministic generation, stable IDs, catalog version/hash and schema migration.
- Save/load atomicity, interrupted writes, primary/backup/temp preservation, corruption, rollback and restore-before-activation.
- P1 survival, injury, infection, encounter and treatment regression.
- P2 chunk seams, half-open ownership, dirty unload barriers, streaming cancellation, SceneTree materialization, Navigation and distant event durability.
- P3 deterministic reducers, sensor observation recording, idempotent event delivery, entity/aggregate ownership and near/far reconciliation when authorized.
- P4 population/resource/role/shelter simulation and persistent community state when implemented.
- Long-session stability, memory growth, performance and offline behavior.
- Asset licenses, provenance, build reproducibility and clean installation.

### Performance protocol

- Benchmark the exported Windows build, not only the editor.
- Test on the DEC-062 laptop as the weakest required product target; compare stronger hardware only as available at zero cost.
- Treat DEC-063's 40 FPS ordinary-scene floor and 50 FPS preferred target as goals, not passes.
- Before a pass/fail decision, define resolution, scene composition, warm-up, sample duration, repeat count, frame-time distribution/1% lows, RAM/VRAM, load time and thermal/power conditions.
- Do not select or finalize the renderer until the same representative scene is compared across supported candidates and the decision is recorded.
- If hardware or engine access is unavailable, the gate remains NOT VERIFIED.

## 7. Risk and change control

The companion baseline audit records the initial risk register. Add new risks only with evidence and keep severity, likelihood, impact, owner, mitigation and residual risk distinct.

Escalate to the user before:
- changing an approved product pillar, gameplay rule, system ownership boundary or architecture decision;
- changing the engine or selecting a final renderer;
- approving city footprint, chunk dimensions, density or other currently open numeric scale decisions;
- authorizing P3 gameplay implementation or new P3 numeric balance;
- changing final hardware/performance goals;
- merging protected work, deleting/replacing existing assets or introducing any paid dependency.

Routine fixes within approved contracts may proceed with small diffs, regression coverage and read-back verification.

## 8. Next active workstream

**AZ-START-003 — Exact-revision validation readiness** remains BLOCKED / NOT RUN because this environment has no project checkout or Godot 4.8 executable. The source/test snapshot reviewed is `92c38fff9a3e9734a2c28306312f5f2211648951`; no CI run/status is attached. No manual user playtest is requested. **AZ-START-004 — P2/P3 interface closure** has its approved first code slice and composite transaction API authored on the working branch. Runtime acceptance remains NOT VERIFIED pending exact-revision Godot 4.8 execution; the Python pre-Godot CI run is queued for an earlier source/test commit and must not be mistaken for Godot validation.
