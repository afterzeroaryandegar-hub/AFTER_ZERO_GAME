# AFTER ZERO — P2 Interface and Validation Matrix

**Status:** Historical interface and test matrix; its 2026-12-23 source-status snapshot is superseded  
**Date:** 2026-12-23  
**Authority:** `docs/P2_CITY_WORLD_CONTRACT.md`, `docs/P2_ARCHITECTURE_DESIGN.md`, `docs/P2_WORLD_DATA_CONTRACT.md`, `docs/P1_STATE_CLOCK_CONTRACT.md`, and the approved product scope.

This matrix preserves the original subsystem boundaries and required test conditions. The source-status column and the status statement in Section 5 reflect the 2026-12-23 baseline only; they are not current implementation claims. For current source disposition, use `docs/P2_A_EXIT_REVIEW.md` (2026-12-24 authoritative reconciliation) and `docs/P2_B_AUTHORED_MACRO_CATALOG_GATE.md`. Listed Godot/runtime fixtures remain unaccepted until actually executed.

## 1. Cross-system interface matrix

| Interface | Producer / authority | Consumer | Contract payload / operation | Failure and consistency rule | Source status at 2026-12-23 baseline |
|---|---|---|---|---|---|
| World identity | WorldSession | Macro generator, chunk generator, persistence | world_id, seed, generator_version, content_catalog_version, world_schema_version | Reject missing/unsupported identity; never silently regenerate incompatible content | Not present |
| Macro model | WorldMacroGenerator | ChunkGenerator, district queries, navigation | Immutable district/road/landmark graph + deterministic hash | Validate connectivity, stable IDs and hash before chunks may consume it | Not present |
| Chunk descriptor | ChunkGenerator | Validator, ChunkSceneFactory | Data-only immutable descriptor keyed by ChunkKey | Reject invalid bounds, unknown required archetypes, duplicate IDs and incompatible seams | Not present |
| Chunk lifecycle | ChunkStreamer | Scene factory, registry, persistence | Request token, lifecycle state, desired-set changes, cancellation | Stale results are discarded; unload waits for durable capture | Not present |
| Persistent world state | WorldStateRegistry/domain owners | Snapshot coordinator, chunk materializer | Stable IDs, owner chunk, mutable state, revision | Exactly one authoritative owner; ownership transfer is atomic | Not present |
| World snapshot | Snapshot coordinator | SaveManager/storage | Coherent P1 clock + P2 manifest/deltas/entities/events snapshot | Capture at a defined simulation boundary; validate complete candidate before commit | SaveManager v5 captures current MVP/P1 state only |
| World restore | Restore coordinator | WorldSession, chunk services, P1 domains | Staged target world + validated domain snapshots | No live activation or partial success before all mandatory stages pass | Current P1 restore is sequential; some world restore is deferred |
| Simulation time | SimulationClock | WorldClockAdapter, WorldEventScheduler, P1 domains | simulation_time_usec and fixed-step signal | Read-only consumers; no wall-clock or second clock; due events idempotent | Present; exclusive coordinator enforcement is not guaranteed by API |
| World events | WorldEventScheduler | P3/P4 domain adapters | event_id, type/version, due_at_usec, target, payload | Stable identity; at-most-once consequence; persist pending/resolved state | Not present |
| P3 threat stimulus | P2 world/time/event adapter | P3 zombie ecology | Typed region/time/resource/threat stimulus | P2 does not own zombie AI, migration, group logic or encounter outcomes | Interface pending |
| P4 community stimulus | P2 world/time/event adapter | P4 survivor/community simulation | Typed region/time/resource/event stimulus | P2 does not own survivor roles, relationships, needs or community decisions | Interface pending |
| Presentation time | WorldClockAdapter | Lighting/sky/visibility presentation | Derived day index and time-of-day | Pure derivation from authoritative clock; visual changes do not mutate gameplay time | Not present; climate controller is not day/night |

## 2. P1 integration constraints verified from source

### SimulationClock

Current source contract in `scripts/simulation_clock.gd`:

- `simulation_time_usec` and `simulation_step_remainder_usec` are integer microsecond state.
- Fixed simulation quantum: 1,000,000 usec.
- Per-frame cap: six simulation steps.
- Normal rate: 12 simulation seconds per real second.
- Sleep/rest rate: 60 simulation seconds per real second.
- A frame delta above 500 ms triggers emergency pause and clears the fractional remainder.
- Focus loss pauses simulation.
- `restore_clock` rejects negative time, non-quantized simulation time, and remainder outside [0, 1,000,000).

P2 implications:
- The day index/time-of-day adapter must derive values from the authoritative clock; it must not independently accumulate delta.
- Event deadlines are absolute `due_at_usec` values on this clock.
- Event dispatch must be deterministic and idempotent when the same timestamp is observed more than once.
- Only the lifecycle coordinator may authorize clock progression, reset or restore. Current public methods do not enforce this ownership by themselves.

### SaveManager

Current source contract in `scripts/save_manager.gd`:

- `SAVE_VERSION = 5`; migration accepts v1-v4 and normalizes to v5.
- The v5 payload persists simulation time and step remainder plus P1 state.
- It does not persist world seed, generator/content versions, macro graph, chunk manifest, chunk deltas, persistent world entity registry or world event scheduler state.
- Current save capture scans live scene-tree groups for MVP entities.
- Current load validates the normalized P1 payload before restoration, then restores domains sequentially; some world-state restoration is deferred.

P2 implications:
- Keep P1 domain schema versioning distinct from world-data schema and any outer save-envelope version.
- Do not assume v5 can represent a persistent city.
- Do not choose v6 or a physical file layout until the combined snapshot/migration contract is documented.
- Stage complete world restore in isolation; a failed world restore must not leave a partially active world.
- Preserve all v1-v5 compatibility behavior and backup recovery guarantees with regression fixtures.

### SessionController

Current source only owns the MVP objective/reset behavior. It is not yet a full lifecycle coordinator. Architecture must introduce or evolve one exclusive coordinator for run/world lifecycle and clock authorization; this is a target requirement, not an existing source capability.

## 3. Mandatory automated validation matrix

| ID | Fixture / test | Pass condition | Required phase |
|---|---|---|---|
| IF-001 | World identity validation | Missing/unsupported versions fail with typed diagnostics; valid identity round-trips exactly | P2-B |
| IF-002 | Macro determinism | Same seed + generator/content versions produce identical macro hash | P2-B |
| IF-003 | Chunk order independence | A→B and B→A requests produce identical descriptor hashes | P2-B |
| IF-004 | Named stream isolation | Adding content to one subsystem does not alter unrelated subsystem outputs | P2-B |
| IF-005 | Macro connectivity | Required residential/commercial/industrial regions are connected with approved route alternatives | P2-B |
| IF-006 | Seam agreement | Adjacent chunk connectors match by stable ID/type/width/direction and nav continuity | P2-B/P2-D |
| IF-007 | Persistent ID uniqueness | Duplicate generated or runtime IDs are rejected; no overwrite | P2-B/P2-D |
| IF-008 | Lifecycle cancellation | Stale generation completion cannot activate a cancelled/replaced world or chunk | P2-D |
| IF-009 | Safe unload | A chunk cannot unload while dirty state is uncaptured or a save is pending | P2-D |
| IF-010 | Delta round-trip | Mutations/tombstones survive unload, reload and full save/load without duplication | P2-D |
| IF-011 | Entity ownership transfer | Boundary transfer has exactly one owner before and after commit; injected failure recovers safely | P2-D |
| IF-012 | Snapshot consistency | P1 clock, world manifest, chunk revisions, entities and events share one logical snapshot boundary | P2-D |
| IF-013 | Atomic world restore | Invalid chunk/event/domain payload prevents activation and preserves prior valid world/save | P2-D |
| IF-014 | P1 migration regression | v1-v5 fixtures remain valid; P2 envelope/world schema migrations are explicit | P2-D |
| IF-015 | Event idempotency | Repeated dispatch/reload cannot duplicate event consequences | P2-E/F |
| IF-016 | Clock adapter determinism | Same simulation_time_usec always derives the same day/time; pause/offline wall time has no effect | P2-F |
| IF-017 | Distant reconciliation | Aggregate event outcomes reconcile identically across unload/reload and varied chunk activation order | P2-E |
| IF-018 | P3/P4 boundary | P2 publishes typed stimuli but does not execute P3/P4-owned rules | P2-E/F |
| IF-019 | Performance budget | Generation, instantiation, memory, navigation, save/load and distant updates meet measured target budgets | P2-G |
| IF-020 | Corruption/recovery | Corrupt manifest/chunk/delta is detected; last valid snapshot/backup remains recoverable | P2-D/G |

## 4. Failure semantics required across interfaces

- **Unsupported required version/type:** fail closed with a typed diagnostic; no arbitrary fallback archetype or regenerated world.
- **Determinism mismatch/hash mismatch:** reject the candidate descriptor/snapshot and preserve the last valid world state.
- **Cancellation/stale async result:** discard by request token; never publish to a newer world session.
- **Save failure:** keep the chunk dirty and loaded; preserve the last valid committed snapshot.
- **Restore failure:** do not activate the staged world; do not report load success.
- **Duplicate persistent identity/ownership:** reject before mutation; never silently select one copy.
- **Repeated event dispatch:** no duplicate consequence; resolution record remains authoritative.
- **P3/P4 adapter unavailable:** retain typed pending stimulus/event data if required by persistence policy; do not emulate the downstream system inside P2.

## 5. P2-A closure checklist

P2-A may close only after all of the following are true:

1. Architecture boundaries and source-vs-target distinctions are reviewed.
2. World identity, version axes, deterministic stream contract and stable-ID policy are defined sufficiently to prototype.
3. Chunk lifecycle, cancellation, seam and persistence ownership contracts are explicit.
4. Combined P1/P2 snapshot and staged restore protocol is agreed without silently changing P1 v1-v5 migration behavior.
5. P3/P4 ownership and typed stimulus boundaries are explicit.
6. Required automated fixtures and failure semantics are mapped to P2-B through P2-G.
7. Remaining product/scale decisions are separated from technical choices that can be benchmarked later.
8. No runtime, parser, export or performance pass is claimed until executed under Godot 4.8.

**Historical status at publication (2026-12-23):** P2-A was IN PROGRESS. This statement is superseded by the 2026-12-24 source reconciliation in `docs/P2_A_EXIT_REVIEW.md`; runtime acceptance remains a separate pending gate.


## 6. Versioned world event envelope

The detailed transport contract is maintained in `docs/P2_WORLD_EVENT_ENVELOPE.md`. This matrix adopts the following boundary:

- P2 owns generic event identity, authoritative-clock scheduling, stable due-batch ordering, durable dispatch/replay protection and generic lifecycle.
- P3 owns zombie-ecology event type IDs, payload schemas, eligibility, conflict resolution and consequences.
- P4 owns community event type IDs, payload schemas, eligibility, conflict resolution and consequences.
- Generic event envelope version, event payload schema version, world schema version and save-envelope version are separate axes.
- Transport is at-least-once. Domain effects must be idempotent through a durable consumer inbox receipt keyed by consumer and event ID; do not claim exactly-once delivery.
- Missing/unknown required adapters or payload versions are quarantined and preserved, never silently dropped or emulated by P2.
- Same-due-time dispatch ordering is stable by event ID; domain conflict rules remain with the owning domain.

Additional mandatory event fixtures EVT-001 through EVT-014 are defined in the event envelope contract. They are not implemented or executed.

## 7. Decision and benchmark evidence register

P2 technical/product choices are tracked in `docs/P2_DECISION_BENCHMARK_REGISTER.md` (DB-01 through DB-20). DB-08 and DB-14 are closed at the logical contract level only; their implementation/physical-storage acceptance remains open. Other decisions retain their recorded OPEN status. The register specifies alternatives, measurement evidence, ownership and phase gates. No chunk size, seed encoding/RNG, city footprint, persistence layout, load radius, concurrency cap or distant cadence is approved by implication.

## 8. P2-A closure checklist update

P2-A must additionally review the event-envelope contract and benchmark register. P3/P4 domain catalogs remain deferred to their respective workstreams; P2-A only closes the generic transport boundary and records the external adapter requirements.


## Save/restore source-audit reference — 2026-12-23

See `docs/P2_SAVE_RESTORE_BOUNDARY_AUDIT.md` for the source-verified P1 save/restore sequence, the non-atomic in-memory restore limitation, coordinator-owned activation barrier, clock ownership constraints, and SR-001..SR-010 required fixtures. This evidence note is static review only; it does not represent implementation, runtime validation, or closure of P2-A.


## Restore coordinator fixtures — 2026-12-23

The staged restore and snapshot coordinator contract is detailed in `docs/P2_RESTORE_COORDINATOR_CONTRACT.md`, including RC-001..RC-014. These fixtures complement the SR/VC matrices; they are required future automated tests and are not reported as executed.


## Entity ownership and event durability fixtures — 2026-12-23

The selected canonical entity registry, derived chunk spatial indexes, movement commit and producer-outbox/consumer-inbox transaction boundaries are specified in `docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md`. Required EO-001..EO-016 fixtures supplement the event EVT and restore RC/SR fixture sets. None are claimed executed.


## Seed/RNG/coordinate conformance fixtures — 2026-12-23

`docs/P2_SEED_RNG_AND_COORDINATE_CONTRACT.md` defines SRNG-001..SRNG-014, including canonical SHA-256 derivation, xoshiro128** golden outputs, subsystem isolation, bounded integer sampling and negative-coordinate floor mapping. These fixtures are required; none are claimed executed. DB-01/DB-02/DB-05 are closed at logical-contract level only.


## Independent reference verifier — 2026-12-23

`tools/validation/verify_p2_rng_vectors.py` provides a no-dependency reference check for SRNG-003..SRNG-005 and negative-coordinate floor examples. Its equivalent reference logic was executed locally and matched the normative vector. This is not a substitute for executing the GDScript implementation or SRNG-001..SRNG-014 in Godot 4.8.


## Macro snapshot and threading fixtures — 2026-12-23

Required additional fixtures for the DB-03/DB-06 decisions:

| Fixture | Assertion |
|---|---|
| MS-001 | Macro snapshot round-trip preserves canonical bytes/hash and stable macro IDs. |
| MS-002 | Loading under a newer generator does not silently regenerate or reshape the stored macro world. |
| MS-003 | Macro snapshot integrity mismatch blocks activation and preserves source/backup. |
| MS-004 | Explicit macro migration is deterministic, versioned and recoverable. |
| MS-005 | Expansion corridors and macro topology remain stable across chunk load/unload order. |
| TH-001 | Pure-data worker output is byte-equivalent to main-thread output for identical inputs. |
| TH-002 | Cancellation during worker generation publishes no partial chunk data. |
| TH-003 | SceneTree/Node mutations occur only on the main thread. |
| TH-004 | Worker tasks access no mutable shared gameplay authority or live Nodes. |
| TH-005 | Worker scheduling does not alter named RNG stream output or stable IDs. |

These are required future fixtures; none are claimed executed. They supplement DG, RC, SR, VC, EVT, EO and SRNG fixtures.

## Persistence layout and integrity fixtures — 2026-12-23

`docs/P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md` defines PS-001..PS-014. They cover canonical inventory/root construction, per-record corruption, required/optional record behavior, revision consistency, crash-point commit selection, journal replay/compaction and same-fixture comparison of physical layouts A/B/C. These are required specifications, not executed tests. DB-10 is logically selected as SHA-256 per canonical record plus a sorted manifest root. DB-09 logical record classes are selected; physical packing remains open.


## Distant simulation fixtures — 2026-12-23

`docs/P2_DISTANT_SIMULATION_CONTRACT.md` defines DS-001..DS-010 for hybrid event/aggregate/entity representation, event-driven bounded catch-up, active-vs-distant exclusivity, deterministic reconciliation, durable deferral and P3/P4 parity ownership. These are future required fixtures, not executed evidence. DB-12/DB-13 are closed at framework-contract level only.


## P1 prepared restore and GDScript RNG test additions — 2026-12-24

Added nine participant-prepare assertions to tests/p1_foundation_test.gd and a dedicated tests/p2_seed_rng_test.gd with 20 assertions covering SRNG-001, SRNG-003..005, SRNG-009..012. The GDScript suites are authored and read back but have NOT been executed. The independent Python verifier is not a substitute for the GDScript fixtures.


## Coordinator signal-source audit fixtures — 2026-12-24

Added tools/validation/check_signal_dispatch.py and tools/validation/test_signal_dispatch_audit.py. Four Python fixtures cover direct Signal.emit rejection, direct emit_signal rejection, coordinator Callable dispatch allowance, and the current project-wide scripts/ audit. A GitHub-fetched scan of all 27 current GDScript scripts found zero direct emission call sites. The Python test suite is authored/read back but NOT RUN; it is source-level regression protection, not an engine-level guarantee.


## Canonical P1 save envelope fixtures — 2026-12-24

Added `tests/p2_save_integrity_test.gd` with 14 engine-side assertions for canonical key ordering/encoding, invalid numeric rejection, envelope round-trip, per-record SHA-256, manifest root, strict framing/field set, record tampering, byte-length/schema mismatch, and backward compatibility for unwrapped legacy payloads. These fixtures are authored/read back but NOT RUN. They cover the transitional single-record P1 envelope only; multi-record DB-09/DB-10 P2 persistence fixtures remain outstanding.


## P2-B reference model and snapshot codec additions — 2026-12-24

The engine-independent reference now checks catalog-hash integrity, fail-closed hard constraints, deterministic soft alternate paths, alternate district routing, edge/constraint identity binding, graph adjacency/provenance, and canonical macro snapshot serialization/restoration. MAC-012/013 tests now invoke the shared geometric clipping helper for per-segment ownership, continuity, seam identity and reversed road request order. The committed suite contains 19 methods and is NOT RUN in this turn. GDScript parity, parallel scheduling, Godot Navigation and runtime/performance acceptance remain open.


## P2-B GDScript macro implementation and tests — 2026-12-24

Added `scripts/p2_macro_world.gd` and `tests/p2_macro_world_test.gd` (16 assertions). Source covers seed-stream use, canonical authored catalog hash, directional district anchors, hard/soft route handling, stable graph IDs, symmetric adjacency, endpoint geometry, provenance and macro snapshot codec. Tests cover determinism, seed variation, hard conflict, soft alternate path, insertion-order invariance and snapshot corruption. The test script is authored/read back but NOT RUN. GDScript/Python parity, local streets/parcels, landmarks, Godot Navigation/scene integration and performance remain open.


## P2-D world store and dirty-chunk fixtures — 2026-12-24

Added Python WorldPersistenceStore and GDScript P2WorldPersistence for aggregate world snapshots, expected world/macro identity validation, chunk descriptor/delta restore, world-level entity registry inclusion and derived spatial-index rebuild. Dirty chunks now block unload and application snapshot until revision-CAS delta commit. Python chunk/world suite has 33 methods; GDScript test file has 46 assertions. They are authored/read back but NOT RUN.


### Extended direct-signal source scan — 2026-12-24

After adding the P2 macro/chunk/persistence GDScript modules, the full scripts/ directory was fetched from the project branch and scanned in two batches: 27 GDScript files, zero direct .emit(...) or emit_signal(...) call sites. The Python guard/test remains authored but not executed.

## Transactional P2 world snapshot integration fixtures — 2026-12-24

The coordinator/SaveManager integration now stores the active `P2WorldPersistence` canonical snapshot in the schema-v7 session payload. `tests/p2_chunk_world_test.gd` was extended to cover coordinator capture, pure preparation without publication, rejection of a P1-only legacy restore while a P2 store is attached, COMMITTING-only publication and restoration of the retained prior-store reference. `tests/p2_save_integrity_test.gd` now covers v6-to-v7 migration, reading old v6 integrity envelopes and writing/reading v7 envelopes with the P2 field.

These GDScript fixtures were written and read back but have NOT been executed. Godot 4.8 parser/import/runtime validation remains NOT RUN. The integration currently provides an explicit attachment seam; no production WorldSession startup path creates and attaches the store yet. Save data remains one transitional outer session record, not the final multi-record DB-09 layout. P2-A remains IN PROGRESS.

## WorldSession aggregate ownership fixtures — 2026-12-24

`P2WorldSession` now provides validated construction from a canonical macro model, restoration from a verified persistence snapshot, identity/hash coherence checks and canonical snapshot delegation. `WorldSessionCoordinator` owns the aggregate as its sole active P2 world-session reference and exposes explicit create/attach/get/clear APIs under lifecycle gating. The P2 chunk-world fixture now covers invalid macro rejection, coordinator construction/attachment, active-session ownership, snapshot quiescence, restore preparation without publication, COMMITTING publication and rollback to the exact prior session object.

These GDScript fixtures are authored/read back only and NOT RUN. Source-level invariant review for this checkpoint: 15/15 checks present. No Godot 4.8 parser/import/runtime acceptance is claimed. Main-scene startup still lacks an authoritative production seed/catalog flow and does not auto-create a session.


## Current source and evidence reconciliation — 2026-12-24

This section supersedes older dated source-status rows and test counts above where they conflict with the current branch.

- P1-A–P1-E and P2-A–P2-G source integrations are present for the connected sample. P1 uses SaveManager schema v7 and coordinator-staged restore/rollback; P2 world persistence uses schema v5 with record-manifest v2, exact catalog restore, canonical entity/event/aggregate records and chunk lifecycle/materialization/readiness gates.
- P2-C district site generation is v2 and local-street generation is v2. The corridor geometry, full concave containment and polygon topology validators have corresponding Python/GDScript source contracts and fixtures. P2-D projection rejects stale local-street generation provenance.
- The current Python suite inventory is 199 unittest methods across 10 test files plus the RNG golden-vector verifier. This is an inventory count only. The last observed Python PASS predates the latest code/test changes; latest-head execution is NOT RUN.
- Eight Godot SceneTree fixtures are wired in the unified runner. Godot 4.8 parser/import, all eight fixtures, GDScript/Python parity, Navigation/collision, SaveManager fault injection, Windows export and target-device performance remain NOT RUN.
- Older counts and statuses in this matrix (for example 19/33 methods, no catalog/startup integration, or SaveManager v5) are historical checkpoint evidence, not current branch status.
