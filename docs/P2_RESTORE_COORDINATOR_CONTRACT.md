# AFTER ZERO — P2 Restore Coordinator Contract

**Status:** P2-A source implementation integrated; runtime acceptance pending. The implementation and latest readiness/rollback integration records below supersede the original proposal-only checkpoint.  
**Authority:** P1 SaveManager/SimulationClock source audit, P2 Architecture Design, World Data Contract, Save/Restore Boundary Audit, Version Compatibility Policy.  
**Purpose:** Define one implementable restore protocol that prevents a partially restored world from becoming playable or advancing simulation.

## 1. Required guarantee

The system does not claim a literal ACID transaction across Godot Nodes, files and memory. Its observable guarantee is:

> A restore either publishes one fully validated and fully prepared world/session state, or leaves the previously active state and source save artifacts usable. No partial candidate may receive simulation ticks, input, event dispatch, or presentation as the active world.

The guarantee applies to initial world load, save restore, migration, world replacement and stale asynchronous completion.

## 2. Ownership

A single `WorldSessionCoordinator` is the exclusive authority for:

- session/world lifecycle state;
- pausing and resuming the authoritative `SimulationClock`;
- beginning and cancelling restore generations;
- committing or rejecting a candidate world;
- authorizing world event dispatch and active simulation;
- coordinating a coherent save snapshot.

`SaveManager` becomes a persistence adapter. It may read, validate, migrate, write and verify bytes; it may not independently activate gameplay state or resume the clock.

`SimulationClock` remains the only simulation-time source. P2 systems consume its signals/time and cannot create wall-clock or parallel simulation clocks.

## 3. Lifecycle state machine

`ACTIVE -> QUIESCING -> READING -> NORMALIZING -> VALIDATING -> PREPARING -> COMMITTING -> ACTIVE`

Failure before commit transitions to `RESTORE_FAILED`, then back to the prior `ACTIVE` state after cleanup. If there is no prior active world, remain in `NO_ACTIVE_WORLD`.

- `QUIESCING`: reject new gameplay mutations, stop event dispatch, pause clock through coordinator.
- `READING`: read primary; only if unusable, read backup. Preserve both source artifacts.
- `NORMALIZING`: apply explicit, deterministic migration chain to an in-memory candidate copy.
- `VALIDATING`: validate framing, all version axes, hashes, IDs, ownership, cross-references, event schemas and required subsystem payloads. No live mutation.
- `PREPARING`: every participant builds a prepared restore plan or isolated candidate representation. No live mutation and no externally visible activation.
- `COMMITTING`: coordinator commits prepared participants in a fixed dependency order while simulation/input/event dispatch remain blocked.
- `ACTIVE`: publish the candidate world/session generation, then enable presentation/input, then authorize clock progression and event dispatch.
- `RESTORE_FAILED`: discard candidate plans and temporary resources; preserve source primary/backup and report a typed stage-specific failure.

## 4. Participant contract

Each restore participant must expose a three-part contract:

1. `validate_snapshot(snapshot, context) -> ValidationResult`: pure, deterministic, no live mutation.
2. `prepare_restore(snapshot, context) -> PreparedState | Failure`: creates isolated candidate data/resources; does not mutate active state.
3. `commit_restore(prepared_state) -> CommitResult`: swaps/publishes already prepared state. It must not perform parsing, I/O, resource discovery or other expected-to-fail work.

Participants also expose a way to retain/reinstate their prior committed state until the coordinator confirms all commits. A commit failure is treated as an invariant violation: stop activation, restore prior participant states in reverse commit order, keep the clock paused, and emit a fatal typed failure. No participant may silently continue with defaults.

The coordinator owns dependency ordering. Required order is: world identity/version context; macro model and topology; chunk index/base+delta state; persistent entity registry/ownership; generic event queue and consumer receipts; P1 clock/session/player/domain snapshots; derived presentation/navigation registrations. Concrete P3/P4 event payloads are delegated to their registered domain adapters.

## 5. Generation tokens and async work

Every restore request receives a monotonically increasing in-memory `restore_generation_id`.

- Every async preparation result carries the generation ID that created it.
- A result whose generation is no longer current is discarded and may not commit.
- Cancellation is idempotent.
- A newer request invalidates all older candidate completions.
- No worker thread may mutate the SceneTree or live gameplay Nodes.
- Worker tasks may only produce immutable/plain data and must pass deterministic equivalence fixtures against main-thread generation.

## 6. Save snapshot protocol

Saving uses the same coordinator boundary:

1. Enter `QUIESCING`; stop mutation/event dispatch at a defined simulation-step boundary.
2. Capture immutable snapshots from every registered participant at the same `simulation_time_usec`.
3. Validate cross-domain references and manifest revision.
4. Serialize to a new temporary candidate; flush, close, reopen and verify framing/integrity.
5. Commit through a recoverable file protocol that never destroys the last known-good primary/backup before the replacement is verified.
6. Publish the new manifest/revision only after all required records are durable.
7. Resume the prior active session only after snapshot completion; a save failure does not alter live world state.

The final physical file/journal layout remains a benchmark-dependent DB-09/DB-14 decision. The logical transaction boundary above is mandatory regardless of layout.

## 7. Clock and event barrier

- Coordinator pauses the existing `SimulationClock` before any restore participant can mutate.
- Clock time and step remainder are restored as part of the same prepared candidate as P1 domain state.
- Event scheduler state and consumer receipts are prepared before activation.
- Due events cannot dispatch while the coordinator is in any state other than `ACTIVE`.
- After commit, the coordinator activates the world generation, then enables clock progression and dispatch. No event can observe a partially restored world.
- A failed restore cannot emit `step_advanced` or dispatch a world event.

## 8. Failure semantics

Typed failures must distinguish at least: unreadable primary, backup selected, no valid source, unsupported envelope/world/generator/catalog version, missing migration edge, integrity mismatch, invalid persistent ID, duplicate ownership, missing required entity/type adapter, event payload incompatibility, participant validation failure, preparation failure, commit invariant failure, cancellation, stale generation and storage commit failure.

Unknown required data is preserved and blocks activation. It is never silently discarded, defaulted, or replaced by a newly generated world. Optional fields may be ignored only when the owning schema explicitly declares them optional.

## 9. Required fixtures

| Fixture | Assertion |
|---|---|
| RC-001 | Invalid primary selects valid backup without altering primary bytes. |
| RC-002 | Invalid primary and backup leave the current active world unchanged. |
| RC-003 | Failure injected at every validation/preparation stage causes zero live mutations. |
| RC-004 | Failure injected at each commit stage rolls back prior participant commits; clock stays paused. |
| RC-005 | No clock step or event dispatch occurs before complete activation. |
| RC-006 | A deferred/async completion cannot report restore success before it is committed. |
| RC-007 | Stale generation completion is discarded after a newer restore request. |
| RC-008 | Repeated cancellation and restore requests are idempotent. |
| RC-009 | Save snapshot participants all report the same simulation timestamp and manifest revision. |
| RC-010 | Interrupted write preserves last known-good primary and backup. |
| RC-011 | Unknown required versions/types are rejected without data loss or regeneration. |
| RC-012 | Main-thread and worker prepared data are equivalent for identical canonical inputs. |
| RC-013 | P1 migration and all P1 state are preserved through the coordinator path. |
| RC-014 | Successful restore yields byte/hash-stable normalized candidate state on repeat. |

## 10. Integration implications for current P1 source

The current `SaveManager.load_game` mutates clock/health/survival/injury/infection/medical authorities sequentially and schedules inventory/world restoration with `call_deferred` before returning success. That implementation cannot satisfy this contract.

Required refactor order:

1. Extract pure candidate normalization/validation from `SaveManager`; preserve v1-v5 migrations and their fixtures.
2. Add coordinator lifecycle and clock pause ownership without changing P1 gameplay semantics.
3. Convert each P1 authority to validate/prepare/commit or equivalent snapshot-and-rollback semantics.
4. Replace deferred world mutation with an awaited/explicit preparation+commit result.
5. Add fault injection for every participant and verify no partial activation.
6. Only then extend the same protocol to world manifest, chunks, entity registry and durable event records.

Do not bump the save schema or choose a physical world storage layout as part of this coordinator contract alone.

## 11. P2-A decision impact

This contract closes the logical ownership and observable snapshot/restore barrier design for DB-18. It narrows DB-09/DB-14 to physical persistence implementation and benchmarks; it does not select those layouts. It also narrows DB-20 failure semantics to preserve-and-block rather than silent reset, while user-facing wording and destructive reset UX remain product decisions.

P2-A remains open until this contract is reconciled with implementation constraints and the required automated fixtures are executable. Godot 4.8 runtime validation is not claimed by this document.


## Implementation checkpoint — 2026-12-23

An initial Godot-side lifecycle barrier now exists in `scripts/world_session_coordinator.gd` and is registered as an autoload. It issues monotonic restore generations, gates player physics/input while a restore is active, owns clock pause/resume for the restore attempt, and enforces the declared stage order. `SaveManager.load_game` now validates the normalized candidate before entering the barrier and applies the P1 restore synchronously; the deferred world mutation has been removed. Player startup waits one process frame so sibling world nodes have completed `_ready` and registered their groups before world records are applied.

**Limitations — not yet a transactional restore implementation:** the current participant commits still mutate live authorities sequentially. Although the same validators are run before commit and the path is synchronous, there is no retained prior-state snapshot/reverse rollback if an unexpected commit invariant fails. A pre-commit abort restores the prior clock-enabled flag; an unexpected failure after commit begins now fails closed in `NO_ACTIVE_WORLD` with the clock disabled. The coordinator still does not restore already-mutated participant state. The participant validate/prepare/commit protocol, rollback fault injection, event-dispatch barrier, and coherent save snapshot boundary remain unimplemented. This checkpoint is integration progress only; RC-001..RC-014 are not claimed as executed, and P2-A remains open.


## Transactional restore checkpoint — 2026-12-23

The P1 restore path now captures a prior-state checkpoint before the first live mutation. The checkpoint includes the complete HealthAuthority deduplication/periodic timestamps, the expanded SurvivalState (needs, environment sample/protection inputs, illness/exposure state and remainders), InjurySystem records and source-event IDs, zombie-infection case and bite/treatment receipts, TreatmentSystem state, InventoryManager state, SimulationClock time/remainder/sleep/pause flags, player transform/needs, objective state, and the currently loaded searchable-container, pickup, zombie and safehouse values.

The save schema is now v6. v1-v5 inputs are normalized through an explicit v5-to-v6 migration that initializes newly persisted HealthAuthority and SurvivalState fields; v1-v4 migration defaults are preserved. Restore failures after commit begins invoke rollback in reverse participant order, restoring the clock last. A successful rollback returns the coordinator to the previous active state; any rollback failure leaves `NO_ACTIVE_WORLD` with the clock disabled. The simulation clock also refuses to emit fixed-step updates unless the coordinator reports an active world.

**This is an implementation checkpoint, not P2-A exit evidence.** The current restore still lacks participant-specific pure prepare objects and deterministic failure-injection hooks. The event barrier currently gates fixed-step clock dispatch only; arbitrary domain/UI signals and all external event producers are not yet centrally buffered or suppressed. The save operation itself still does not quiesce at a single authoritative simulation-step boundary, and save file integrity/reopen verification remains incomplete. The new GDScript changes have only passed source-level structural checks and GitHub read-back verification; Godot 4.8 parser/import/runtime and migration/fault-injection suites have NOT RUN. P2-A remains IN PROGRESS / NOT EXITED.

## Coordinator notification barrier and coherent-save checkpoint — 2026-12-23
The coordinator now exposes a single notification dispatch path. HealthAuthority, SurvivalState, InjurySystem, ZombieInfectionSystem, TreatmentSystem, InventoryManager, SimulationClock, and EncounterCoordinator route their declared signals through `WorldSessionCoordinator.dispatch_signal`. Notifications emitted while the lifecycle is not ACTIVE are buffered. Successful candidate activation flushes candidate notifications only after activation; successful rollback first discards candidate notifications, then publishes notifications emitted while restoring the prior state. Failed rollback discards the queue and remains `NO_ACTIVE_WORLD` with the clock disabled. The audit also inspected the current player/world restore methods; no additional direct signal emissions were found in those methods.

SaveManager now acquires a coordinator-owned quiescence boundary before collecting the save payload. The boundary rejects overlap with an active fixed-step signal dispatch, disables simulation during the synchronous capture/write, and restores the prior clock-enabled state afterward. Before rotating the last-known-good save, the temporary file is reopened; exact serialized text and parsed schema compatibility are checked.

A focused coordinator regression block was added to `tests/p1_foundation_test.gd` for lifecycle stage order, notification buffering/flush, successful rollback publication, failed rollback fail-closed behavior, stale generation rejection, and snapshot/restore mutual exclusion. The test file has been authored and read back, but has NOT been executed.

**Remaining gaps:** the current signal barrier is a disciplined dispatch API, not an engine-enforced interception of arbitrary direct `.emit()` calls added outside audited producers. Participant-specific immutable prepare objects and deterministic failure injection at each SaveManager commit participant are still missing. Snapshot canonicalization and a persisted cryptographic integrity envelope are not complete; temporary-file reopen/schema verification is implemented, but not a power-loss durability proof. Godot 4.8 parser/import/runtime and all test scripts remain NOT RUN. P2-A remains IN PROGRESS / NOT EXITED.

## Deterministic participant failure-injection checkpoint — 2026-12-23
SaveManager now includes debug-build-only failure injection points immediately after the SimulationClock restore and after each participant commit: HealthAuthority, SurvivalState, InjurySystem, ZombieInfectionSystem, TreatmentSystem medical state, TreatmentSystem treatments, InventoryManager, world state, and player state. A forced rollback-failure seam marks rollback unsuccessful before coordinator completion, ensuring the coordinator receives the failed result and remains fail-closed.

The P1 smoke suite was reconciled with schema v6: it now calls _migrate_to_v6, expects v6 payloads, and explicitly constructs a legacy v5 fixture by removing v6-only HealthAuthority and SurvivalState fields before checking v5-to-v6 migration. It now loops over all ten commit failure points and asserts restore abort, ACTIVE recovery, and restoration of canonical Health/player transform. It also checks a forced rollback failure leaves NO_ACTIVE_WORLD and a disabled clock before the harness explicitly resets the coordinator for subsequent fixtures.

A fresh source-level invariant pass returned 16/16. This is structural inspection only. Neither tests/smoke_test.gd nor tests/p1_foundation_test.gd has been run. Godot 4.8 binary retrieval failed in the container because outbound DNS could not resolve github.com; parser/import/runtime remain NOT RUN. The failure seams are debug-build gated and do not replace execution of the actual test suite.


## Prepared participant restore checkpoint — 2026-12-24

The P1 restore participants now expose participant-scoped prepare_restore / commit_prepared_restore APIs. HealthAuthority, SurvivalState, InjurySystem, ZombieInfectionSystem, InventoryManager and SimulationClock produce validated deep-copied snapshot plans. TreatmentSystem exposes separate prepared plans for medical configuration and treatment records. A prepared plan carries its participant identity; a participant rejects a plan owned by another participant.

SaveManager.load_game now remains in PREPARING while it:
- deep-copies and validates the normalized candidate;
- creates every P1 participant plan;
- resolves the current searchable-container, pickup, contaminated-water, zombie and safehouse target nodes;
- verifies each target exposes its required restore method and has a non-empty unique persistent ID;
- captures the complete prior live-state checkpoint.

Only after all preparation and checkpoint capture succeed does the coordinator advance to COMMITTING. A preparation or checkpoint failure therefore aborts before any live participant mutation. Commit consumes the prepared participant plans in the fixed order and applies world records through the resolved prepared node set rather than discovering targets during commit.

Nine source-level regression assertions were added to tests/p1_foundation_test.gd for nested deep-copy isolation, participant ownership rejection, and preparation of all participant categories. The updated scripts and test file were written to the project branch and read back byte-for-byte.

**Remaining limitations:** GDScript dictionaries/arrays are not intrinsically immutable; the plans are isolated deep copies with participant identity and validation, not language-enforced immutable values. Commit entry points revalidate their plan before applying it. The world-node plan retains live Node references and therefore remains a synchronous main-thread preparation/commit protocol, not an async-safe worker payload. Arbitrary direct signal emission outside audited producers is not mechanically intercepted. Snapshot canonicalization and a persisted cryptographic integrity envelope are still incomplete. The new regression assertions and all Godot scripts remain unexecuted; no runtime conformance is claimed. P2-A remains IN PROGRESS / NOT EXITED.

## P2 world-store transactional integration checkpoint — 2026-12-24

`WorldSessionCoordinator` now exposes an explicit active `P2WorldPersistence` attachment point and a prepare/commit/checkpoint-restore boundary. `SaveManager` captures the registered store under the existing quiescent snapshot boundary, embeds its canonical world snapshot in the session record, prepares a candidate store before `COMMITTING`, publishes the candidate as the first P2 participant, and restores the retained prior store reference during reverse rollback. A legacy P1-only save with no world snapshot is rejected if a P2 world store is currently attached; it cannot silently erase or mismatch that active world.

The save payload schema is now v7. The explicit v6-to-v7 migration adds an empty P2 snapshot field for legacy P1-only saves; v1-v5 continue through the existing migration chain. The envelope reader accepts prior v6 and current v7 single-record envelopes and validates the payload schema against the envelope record schema. Existing source fields and P1 migration semantics are preserved.

**Boundary:** this is a coordinator/SaveManager integration seam, not a complete runtime WorldSession. No current gameplay startup path creates and attaches a production `P2WorldPersistence` instance yet. Physical multi-record storage remains DB-09 benchmark-open; the v7 P1 envelope remains a transitional single session record containing the canonical P2 snapshot string. No Godot parser/runtime or new GDScript test execution is claimed. P2-A remains IN PROGRESS.

## Coordinator-owned WorldSession aggregate checkpoint — 2026-12-24

Added `scripts/p2_world_session.gd` as a RefCounted aggregate that owns the validated immutable macro model and its matching `P2WorldPersistence` store. Construction validates the canonical macro model before allocating a store; restore constructs the aggregate only from a successfully integrity-verified world snapshot; `is_valid()` checks world identity and macro hash agreement between the aggregate and its persistence store. `snapshot()` delegates to the authoritative persistence store and fails closed if aggregate identity is invalid.

`WorldSessionCoordinator` now owns exactly one active `P2WorldSession` reference instead of a bare persistence store. It exposes explicit create-and-attach, set/get/clear APIs, while preserving the existing lifecycle gates for snapshot, prepare, commit and rollback. `SaveManager` continues to serialize the aggregate's canonical world snapshot and restores the candidate aggregate under the same P2-before-P1 commit ordering; rollback reinstates the exact previous session object.

**Startup boundary remains explicit:** `project.godot` and `scenes/main.tscn` do not yet provide an authoritative production world seed/catalog creation flow, so no fixture seed or abstract catalog is auto-attached at startup. The explicit `create_and_attach_world_session(macro_model)` API is ready for a future validated world-creation flow, but the live main-scene boot path remains unconnected. The new GDScript fixture additions are authored and read back only; NOT RUN. Godot 4.8 parser/import/runtime remains NOT RUN. P2-D remains IN PROGRESS.


## Runtime-readiness activation barrier — 2026-12-24

The coordinator now tracks P2 world-runtime readiness separately from lifecycle ACTIVE. Attaching or restoring a P2 world closes this gate; the main-scene bootstrap opens it only after successful initial chunk streaming/materialization. SimulationClock checks the gate before accumulating or dispatching authoritative steps, and player physics independently checks bootstrap readiness. A later streaming failure closes the gate until recovery. The readiness bit is included in the coordinator's captured world-persistence rollback checkpoint, so failed staged restores reinstate the prior readiness state together with the prior session reference. A scene with no active P2 session retains the default ready state unless its P2 bootstrap explicitly closes the gate.


## Current source implementation reconciliation — 2026-12-24

The original contract above is retained as the normative design. The active branch now implements the staged SaveManager candidate path, coordinator lifecycle stages, world-persistence prepare/commit, prior-state rollback checkpoint, deferred-notification suppression, clock-last rollback, and coordinator-owned runtime-readiness checkpoint. Player physics, fixed-step clock advancement, chunk streaming and distant event dispatch are gated until the P2 runtime is ready. Startup runtime initialization occurs only after the PlayerController callback following SaveManager restore.

The guarantee is source-integrated, not runtime-accepted. The GDScript regression fixture and unified Godot 4.8 runner are committed but NOT RUN. Do not interpret the historical "implementation not started" or early checkpoint limitations as current branch status; likewise, do not interpret source integration as proof that RC-001..RC-014 have passed.
