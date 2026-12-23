# AFTER ZERO — P2-A Exit Review and Execution Gates

**Review date:** 2026-12-23  
**Branch:** `production/p2-persistent-city`  
**Disposition:** **P2-A NOT EXITED — architecture definition is mature, but source-integration and evidence gates remain open.**  
**Scope:** This review consolidates the latest source inspection and prevents documentation progress from being mistaken for runtime acceptance.

## 1. Verified source facts

The following files were fetched from the active P2 branch:

- `scripts/save_manager.gd` — blob `bdd0e7972c0cefd9f4f0bc810085355d381a097e`
- `scripts/session_controller.gd` — blob `b1d2a6492d287d7cac7affa286940ee1bc3ea275`
- `scripts/simulation_clock.gd` — blob `9ab38b466cbaacbbe64402c2a121c8b581592d1a`
- `project.godot` — blob `f75dc5c626c66c57bd661660280808329a9ba28e`
- `.github/workflows/godot-smoke-test.yml` — latest verified blob `7937155a8e2ee6e73ef1dde01982595f55f6ff61`

Findings:

1. SaveManager remains schema v5 and migrates v1-v4 to v5. It has temp-file replacement and backup fallback, but no world identity, macro model, chunk manifest/delta, or durable world-event state.
2. Load validates the payload before mutation, but then mutates SimulationClock and several domain authorities sequentially. A later restore failure can leave earlier authorities changed. World/inventory/entity restoration is deferred through `call_deferred`, while `load_game` returns success immediately. This is not an all-or-nothing staged restore or activation barrier.
3. SessionController currently owns only the MVP objective/reset behavior. It is not the exclusive world/run lifecycle coordinator required by the proposed architecture.
4. SimulationClock exposes direct restore/reset/progression controls. Exclusive mutation authority is not currently enforced by a coordinator.
5. The project targets Godot 4.8 and GL Compatibility. The existing smoke workflow supports `workflow_dispatch` and pull requests targeting `main`; it does not automatically validate arbitrary feature branches.

## 2. Validation environment and CI evidence

- The current execution container was checked for `godot` and `godot4`; neither executable is installed.
- The smoke workflow is configured for push events on `production/p2-persistent-city`, pull requests targeting `main`, and manual dispatch. The P2 branch push path filter includes the workflow, project/runtime sources and the staged restore coordinator contract. This avoids triggering repeated runs for unrelated review-only edits.
- P2 push run `51383555129` failed; job returned no step summaries or logs.
- P2 push run `51383967938` failed on attempt 1 and attempt 2 after retry; the latest job response again had `steps: null` and no logs. This is runner/provisioning failure evidence, not a Godot test result.
- P2 push run `51384238626` completed with failure; its job returned `steps: null` and no logs.
- P2 push run `51384292561` also completed with failure; its job returned `steps: null` and no logs.
- These failures are consistent with runner/provisioning failure before job steps. They do not establish a parser, import, scene, or test failure in the project.
- Repository PR #1 remains the earlier P1 branch `production/first-playable-foundation`, not the P2 branch.

Therefore parser/import, main-scene launch, P1/P2 tests, save/restore fault injection, export, and performance benchmarks remain **NOT RUN / NOT VERIFIED** in this environment. The P2 CI workflow is now wired to the active branch, but available runs have failed before producing job steps/logs; workflow configuration alone is not validation.

## 3. P2-A architecture baseline now specified

The linked P2 documents define the following architectural constraints:

- one authoritative SimulationClock; P2 derives day/time and does not add another clock;
- explicit world identity and independent version axes;
- deterministic, canonical generation inputs and isolated named random streams;
- global macro topology with chunk-local detail and explicit seams;
- pure data generation separated from main-thread scene instantiation;
- immutable generated base plus sparse persistent mutations;
- one lifecycle/save coordination boundary and a staged restore/activation barrier;
- active/near/distant simulation tiers, with distant consequences represented by aggregates and scheduled events;
- at-least-once event transport with durable consumer receipts for idempotent effects;
- P2 owns generic infrastructure only; P3/P4 own their domain event types and rules;
- fail-closed compatibility and preservation of the last valid save.

These are architectural requirements/proposals, not implemented capabilities.

## 4. Mandatory evidence gates

| Gate | Decision IDs | Required evidence | Blocks |
|---|---|---|---|
| Deterministic identity and RNG | DB-01, DB-02, DB-05 | canonical encoding, golden vectors, negative-coordinate fixtures, stream-isolation tests | P2-B |
| Macro graph and authoring split | DB-16, DB-17 | connected three-district fixtures, alternate routes, sample footprint/readability review | P2-B scale approval |
| Chunk geometry and lifecycle | DB-04, DB-06, DB-07, DB-11 | Godot 4.8 seam/navigation prototype, cancellation/thread-safety, frame-time and memory measurements | P2-D / P2-G |
| Persistent entity ownership and storage | DB-03, DB-08, DB-09, DB-10 | ownership-transfer fixtures, save/load latency, write amplification, corruption isolation and recovery | P2-D |
| Snapshot and compatibility | DB-18, DB-19, DB-20 | coordinator barrier design, failure-injection tests, migration matrix, recovery UX decision | P2-D |
| Distant simulation and event durability | DB-12, DB-13, DB-14 | parity/catch-up fixtures, overdue-event bounds, crash-point and duplicate-delivery tests | P2-E / P2-F |
| Day/night presentation | DB-15 | visual/readability review and renderer measurements, with gameplay clock unchanged | P2-F |

The P3/P4 event payload catalogs remain explicitly out of P2 scope until their domain contracts exist.

## 5. P2-A exit criteria

P2-A may exit only when:

1. The architecture and data/event/version contracts have no contradictory ownership or lifecycle rules.
2. The P1 save/restore integration plan defines an exclusive coordinator, staged candidate restore, commit/rollback behavior, and activation barrier.
3. Every DB item required before P2-B has a recorded decision and evidence, or is explicitly classified as a non-blocking implementation parameter with an agreed later gate.
4. The P2 branch has an executable Godot 4.8 validation path and the environment/CI can actually run it; otherwise runtime-dependent gates stay blocked.
5. All documents and cross-references are read back from GitHub after updates.

## 6. Current status

- P2-A: **IN PROGRESS**.
- P2-B through P2-G: **NOT STARTED**.
- No P2 runtime implementation or Godot test is claimed.
- P0 runtime remains **OPEN / ENVIRONMENT-BLOCKED**.
- P1 runtime acceptance remains **OPEN / NOT ACCEPTED**.
- User manual testing remains reserved for the first deliverable build.


## Restore coordinator design update — 2026-12-23

Created `docs/P2_RESTORE_COORDINATOR_CONTRACT.md` with the concrete lifecycle state machine, validate/prepare/commit participant API, restore generation cancellation rules, clock/event activation barrier, snapshot protocol, typed failures and RC-001..RC-014 fixtures. This closes the logical restore/snapshot barrier design for DB-18. It does not resolve physical persistence layout (DB-09/DB-14), implement the coordinator, or close P2-A. Current P1 SaveManager still violates the contract and requires refactoring.


## Latest branch evidence — 2026-12-23

- Restore coordinator contract: `docs/P2_RESTORE_COORDINATOR_CONTRACT.md`, blob `d58d4e720950f3d48f1cfbdc16e4502da96e5a02`, read-back verified.
- DB-18 logical snapshot boundary: CLOSED; implementation acceptance remains OPEN.
- Decision register blob after DB-18 disposition: `f38f49163c2f69e58c6aaa0a7714c39649058bca`, read-back verified.
- Smoke workflow latest blob: `3631dae7f4804f64fef944ad850b01373916b7be`; it triggers on P2 pushes that touch project/runtime sources or the restore coordinator contract.
- Five recent P2 runs failed with no step summaries/logs: `51383555129`, `51383967938` (attempt 2), `51384238626`, `51384292561`, and `51384427066`. Issue #2 tracks the Actions runner/provisioning blocker. These are not test results. No Godot runtime gate is accepted.


## CI blocker tracking — 2026-12-23

Created GitHub issue #2, `CI infrastructure: P2 Actions jobs fail before first step`, to track the repeated Actions runner/provisioning failures and prevent them from being misclassified as Godot test failures. Latest observed run: `51384427066`; job `158762362929`; no step summaries and no logs URL.


## Entity ownership and event durability design update — 2026-12-23

Created `docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md` (blob `21613642fd02ae9f34cdce1c55384ee8531d7069`). DB-08 is CLOSED at logical-contract level: world-level canonical entity registry, chunk-derived spatial indexes. DB-14 is CLOSED at logical-contract level: producer mutation+outbox commit together and consumer domain effect+inbox receipt commit atomically; delivery remains at-least-once. Physical registry/event storage layout, compaction, batching and performance remain OPEN under DB-09/DB-11/DB-14 implementation gates. EO-001..EO-016 are required fixtures, not executed tests. P2-A remains IN PROGRESS.
