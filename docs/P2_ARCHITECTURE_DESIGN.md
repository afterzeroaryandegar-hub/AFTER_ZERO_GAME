# AFTER ZERO — P2 Architecture Design

**Status:** P2-A through P2-G source implementation is integrated for the connected sample; Python latest-head execution and Godot/runtime acceptance remain pending. Earlier design/source-status passages are historical unless superseded by the current reconciliation at the end.  
**Date:** 2026-12-23  
**Engine baseline:** Godot 4.8  
**Scope authority:** `docs/P2_CITY_WORLD_CONTRACT.md`, `docs/PRODUCT_SCOPE.md`, DEC-011, DEC-012, DEC-013, and the P1 clock/persistence contract.  
**This document proposes technical structure only. It does not silently approve unresolved product scale, numeric tuning, or runtime behavior.**

## 1. Architecture decision summary

P2 should use a **data-first, deterministic world model** with a controlled global city skeleton and independently materialized chunks:

1. Generate a compact, seed-derived **world macro model** first: district anchors/regions, arterial/local road graph, major landmarks, and future expansion corridors.
2. Generate each chunk's static content as deterministic data from the world seed, generator version, content-catalog version, chunk coordinate, and named generation stream.
3. Keep generated base data separate from player/world mutations and from live Godot scene nodes.
4. Instantiate only chunks required by the active world window; unload only after their persistent deltas are safely captured.
5. Preserve important distant outcomes through event/state aggregation rather than ticking every distant actor as if it were locally active.
6. Derive day index and time-of-day from the existing authoritative `SimulationClock`; do not create a second gameplay clock.
7. Treat world generation, chunk streaming, persistence, distant simulation, navigation, and presentation as separate subsystems connected by narrow data contracts.

**Recommendation:** adopt this as the P2 architecture direction, subject to Godot 4.8 prototype validation before implementation details such as threaded generation, chunk size, or load radius are finalized.

## 2. System boundaries and ownership

| Subsystem | Owns | Must not own |
|---|---|---|
| `WorldSession` / world identity | World ID, seed, generator version, content version, world lifecycle | Player needs, UI, scene-node persistence |
| `WorldMacroGenerator` | Deterministic district/road/landmark macro model | Chunk scene instantiation, save-file writes |
| `DistrictCatalog` | Static district definitions, tags, generation constraints and content references | Mutable player/world state |
| `ChunkGenerator` | Pure chunk descriptors from macro model + stable inputs | Live scene tree, global RNG state, file I/O |
| `ChunkStreamer` | Desired chunk set, load/unload queue, budgets, cancellation, lifecycle | Generating authoritative world truth from node order |
| `ChunkSceneFactory` | Convert validated descriptors into Godot nodes/resources | Deciding persistent state or changing seed outcomes |
| `WorldStateRegistry` | Stable IDs and mutable state of persistent world entities | Static content definitions or UI |
| `WorldPersistence` | World manifest, chunk deltas, snapshots, migrations and atomic storage | Gameplay rule ownership |
| `WorldSimulation` | Active/near/distant update policy and aggregate world outcomes | P3 zombie decision logic |
| `WorldClockAdapter` | Day index/time-of-day derived from `SimulationClock` | Advancing/resetting gameplay time |
| `WorldEventScheduler` | Eligibility, deterministic event IDs, due-time dispatch and idempotency | P3 encounter/ecology outcomes |
| `WorldPresentation` | Lighting, ambient presentation and visual transitions | Authoritative world time or gameplay state |

The current `SessionController` is only an MVP objective/reset controller; source inspection does **not** show a complete run/world lifecycle coordinator. The target architecture therefore requires a single lifecycle coordinator boundary (evolve `SessionController` or introduce a narrowly scoped `SessionCoordinator`) that alone authorizes simulation advancement and coordinates world transitions. This is a future integration requirement, not an existing capability. `SimulationClock` remains the sole time authority.

## 3. Logical runtime composition

Candidate scene/service composition (names are descriptive proposals, not committed file paths):

```text
GameRoot
├── SessionController
├── WorldSession
│   ├── WorldMacroModel             (data, not a scene tree)
│   ├── WorldMacroGenerator
│   ├── DistrictCatalog
│   ├── ChunkStreamer
│   │   ├── ChunkLoadQueue
│   │   └── ChunkSceneFactory
│   ├── WorldStateRegistry
│   ├── WorldSimulation
│   ├── WorldEventScheduler
│   └── WorldPresentation
├── PlayerRoot
├── ZombiePopulation                 (P3 owns advanced behavior)
├── UIRoot
└── AudioRoot
```

Keep static definitions, generated immutable data, mutable persistent deltas, transient simulation state, and rendered scene nodes as distinct layers.

## 4. Deterministic world identity and generation

### 4.1 World identity envelope

Every new world must carry, at minimum:

- `world_id`: stable unique identity for this world save;
- `world_seed`: canonical 128-bit seed, exactly 16 bytes / 32 lowercase hexadecimal characters, as defined by `P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`;
- `generator_version`: exact macro/chunk generation rules version;
- `content_catalog_version`: exact district/building/prop definition catalog version;
- `world_schema_version`: version for persisted world data;
- `created_at_sim_usec` or equivalent simulation-time origin only if needed by an approved rule; never use wall-clock time for gameplay progression.

These versions are distinct. A seed alone cannot reproduce a world if the generator or content catalog changes.

### 4.2 Generation pipeline

Recommended deterministic pipeline:

1. Validate world identity and supported generator/content versions.
2. Initialize a versioned macro-generation stream from the world seed.
3. Produce the global district/road/landmark graph and validate macro invariants.
4. For a requested chunk, derive independent named random streams from stable inputs (world seed, generator version, subsystem name, chunk coordinate, and optional stable subregion key).
5. Produce data-only descriptors: roads/sidewalks, building footprints/archetypes, entrances/portals, props, resource spawn anchors, and navigation metadata.
6. Validate descriptor bounds, stable IDs, district constraints, and cross-chunk seam contracts.
7. Pass descriptors to the main-thread scene factory for Godot node/resource instantiation.
8. Apply saved world mutations after generated base data exists and before the chunk becomes gameplay-active.

Do not use one shared global RNG whose call order changes when content is added. A new prop in one subsystem must not reshuffle unrelated building, road, or resource placements. Each subsystem uses a separately derived deterministic stream.

### 4.3 Macro structure versus local detail

- The macro model owns city connectivity, district extents/anchors, road hierarchy, landmark anchors, and expansion corridors.
- Chunk generation owns local geometry/detail constrained by the macro model.
- District boundaries may cross chunk boundaries. Chunk boundaries must not dictate district boundaries.
- Major roads and cross-chunk paths are generated from global graph segments, then clipped/materialized into chunks. Do not independently roll road placement per chunk; that creates disconnected seams.
- Resource tendencies may be defined by district archetypes, but actual placements remain seed-driven and later affected by approved world events and P3 systems.
- The first validation sample must connect residential (west), commercial (east), and industrial (north), with southern routes reserved for future exits/expansion. This is a conceptual orientation, not a scale commitment.

### 4.4 Stable identity

Persistent IDs must be deterministic and independent of node order, scene-tree path, memory address, frame timing, or load order. Candidate identity inputs:

- world identity namespace;
- generator/content version where identity semantics require it;
- entity category;
- stable macro anchor or chunk coordinate;
- deterministic local entity key.

ID collision detection is mandatory. A collision or duplicate persistent ID must fail validation with diagnostics; never silently overwrite one entity with another.

## 5. Chunk model and lifecycle

### 5.1 Coordinate and data model

Use an integer 2D chunk coordinate on the world XZ plane: `ChunkKey(x, z)`, mapped from the world-global origin (0,0) with signed integer coordinates and mathematical floor for negative positions. The physical width/depth, vertical layering policy and chunk dimensions remain OPEN pending navigation/building seam prototype and benchmark evidence.

Each chunk should conceptually contain:

- immutable generated base descriptors;
- district membership references (possibly more than one district at boundaries);
- road/path seam connectors and navigation boundary metadata;
- persistent mutation delta (opened/locked doors, looted containers, removed resources, destroyed/disabled objects, and other approved consequential changes);
- persistent entity records that cannot be reconstructed solely from static generation;
- transient runtime state (never written unless a gameplay consequence requires it).

### 5.2 Lifecycle state machine

```text
UNLOADED
  -> QUEUED
  -> GENERATING_DATA
  -> VALIDATING_DATA
  -> INSTANTIATING
  -> APPLYING_PERSISTENT_DELTA
  -> ACTIVE
  -> QUIESCING
  -> CAPTURING_DELTA
  -> SAVING
  -> UNLOADED
```

Failure/cancellation branches must return to a known safe state and preserve the last valid persisted data. A chunk cannot become `UNLOADED` while a save is pending or while an owned persistent mutation has not been captured.

### 5.3 Streaming responsibilities

- Compute a desired chunk set from player/camera/gameplay needs and a configurable load policy.
- Maintain hysteresis between load and unload thresholds to avoid boundary thrashing; numeric radii remain OPEN.
- Prioritize chunks by player relevance and route continuity, not merely Euclidean distance.
- Bound work per frame for scene instantiation, navigation registration and resource release.
- Use request tokens/generation IDs so stale asynchronous results are discarded safely after cancellation, teleport/load transition or world replacement.
- Do not let rendering frame rate or asynchronous completion order affect generated identities or world truth.
- Worker-thread generation is only a candidate for pure data computation after a Godot 4.8 thread-safety prototype. Scene-tree mutation and any non-thread-safe resource operations remain on the main thread.
- Navigation must preserve cross-chunk path continuity; chunk seam connectors/portals are explicit data and are validated when neighboring chunks become active.

## 6. World persistence architecture

### 6.1 Generated base versus mutable delta

Do not serialize every generated static vertex/prop if it can be deterministically reconstructed. Persist:

1. world manifest and compatibility metadata;
2. generated macro-model snapshot or a deterministic reconstruction guarantee for the exact macro generator version;
3. sparse per-chunk mutation deltas;
4. persistent dynamic entity records and event/simulation state that cannot be reconstructed;
5. any migration/recovery metadata required by the save contract.

A chunk's effective state is:

`EffectiveChunk = GeneratedBase(world identity, chunk key) + PersistedDelta(chunk key)`

The persisted delta is authoritative for player/world changes. Generated base data is immutable for a given world/generator/content version.

### 6.2 Save ownership and transaction

- Extend the existing save coordination boundary; do not make chunk nodes write their own files.
- WorldPersistence requests data-only snapshots from WorldStateRegistry and relevant domain owners.
- Capture snapshots at a defined simulation transaction boundary so the player, world clock, event scheduler and chunk deltas describe one coherent logical state.
- Validate the complete candidate before mutating live state on load.
- Use temp-write, flush/close, verification, then safe promotion/backup semantics. Preserve a previous valid world save on failure.
- Serialize save/load operations; reject or queue conflicting world transitions.
- On load: validate envelope and versions -> reconstruct/restore world identity and macro model -> construct required chunks -> apply persistent deltas -> restore world events/aggregate state -> restore player/session state -> activate simulation.
- The exact physical layout (single file, manifest plus chunk files, or another local format) remains OPEN until representative size, write-amplification and recovery benchmarks exist. Do not assume the current JSON v5 file is sufficient for a full city.

### 6.3 Version compatibility

- Keep P1 save schema and world-data schema conceptually distinct, even if a common envelope ultimately contains both.
- A world save must never silently regenerate with a newer incompatible generator/content catalog.
- Preferred compatibility direction: retain versioned generator readers for supported worlds, or explicitly migrate/bake the affected generated base into a new canonical representation before retiring an old generator. The supported-old-world policy requires a release decision.
- Missing definitions, removed archetypes, duplicate IDs, invalid deltas, and unsupported versions must produce typed failures or explicit migrations; never silently substitute arbitrary content.
- P2 implementation must add fixtures and migrations without breaking P1 v1-v5 migration behavior.

## 7. Active, nearby and distant simulation

Recommended three-tier model:

| Tier | Responsibility | Update model |
|---|---|---|
| Active | Player's current chunk and immediately relevant connected space | Full local gameplay systems and interactions |
| Nearby | Loaded neighboring chunks that can affect current play soon | Reduced-frequency or event-driven updates with explicit budgets |
| Distant | Unloaded or remote regions | Aggregate state transitions and scheduled consequential events; no per-actor frame ticking |

The exact tier boundaries and update cadence remain OPEN. The design rule is that distance changes simulation cost, not the truth of consequential world outcomes.

Distant simulation should operate on compact region/chunk summaries, such as resource availability bands, community activity state, threat pressure inputs, and scheduled event records. Exact fields and P3/P4 ownership must be agreed before implementation.

- Do not simulate every distant zombie individually.
- Do not advance arbitrary random outcomes on every load. Outcomes must be tied to stable event IDs and due simulation times.
- When a region becomes active, reconcile aggregate outcomes deterministically and materialize only the entities required by the current world state.
- If an event has already been resolved, unloading/reloading must not replay it.
- P3 owns advanced zombie ecology, migration, group behavior and encounters. P2 provides region/time/event interfaces and generic persistence only.

## 8. World time, day/night and event scheduling

- `SimulationClock.simulation_time_usec` remains the sole gameplay time source.
- Derive day index and time-of-day using integer arithmetic from the approved in-game day duration; do not maintain a second mutable clock.
- DEC-068's conversion (2 real hours = 24 in-game hours) and the P1 fixed-step/catch-up rules remain authoritative. Any sleep/rest acceleration follows the existing approved P1 clock mode; P2 must not alter it.
- `WorldClockAdapter` is read-only and publishes derived time values/signals.
- `WorldPresentation` maps derived time to lighting/sky/ambient presentation. Exact curves, sunrise/sunset, night visibility and rendering settings remain open for benchmark and gameplay review.
- `WorldEventScheduler` stores deterministic event IDs and absolute `due_at_usec` values. Event evaluation must be idempotent at repeated timestamps and after save/load.
- World events may publish typed stimuli to P3/P4 interfaces. P2 does not decide advanced zombie response or community simulation rules.
- Night increases risk through approved systems but never imposes a hard travel prohibition.

## 9. Navigation and cross-boundary continuity

- Global road/path topology is owned by the macro model, not independently invented by each chunk.
- Every chunk edge that carries a road/path declares compatible seam connectors with stable IDs and direction/width/type metadata.
- Neighbor activation validates seam compatibility before exposing the new path to gameplay.
- Building interiors and floor transitions use explicit portals/door links; their navigation and visibility ownership must remain separate from exterior chunk streaming.
- Navigation bake/registration cost and cross-chunk path behavior require a Godot prototype; do not assume a particular NavigationServer workflow is performant at city scale.
- The first sample must contain meaningful alternate routes between the three districts. Connectivity checks should include graph reachability and route redundancy, not visual inspection alone.

## 10. Deterministic validation and test strategy

Automated tests should cover:

- same seed + same generator/content versions => identical macro model and chunk descriptors, regardless of request order;
- different seeds => meaningful variation while preserving structural invariants;
- generation order independence (chunk A then B equals B then A);
- stable IDs and collision detection;
- district coverage and required west/east/north sample orientation;
- all districts reachable and alternative route existence;
- cross-chunk road/path seam agreement;
- chunk lifecycle cancellation, stale result rejection, load/unload/reload;
- mutation persistence across unload/reload and full save/load;
- no lost/duplicated persistent entities or world events;
- deterministic distant event reconciliation and idempotency;
- save corruption, backup recovery, and migration fixtures;
- bounded generation/instantiation work and measured memory/frame-time behavior.

Static checks are useful but do not replace Godot 4.8 parser/import, runtime, export, and target-hardware profiling.

## 11. Proposed implementation sequence after architecture review

1. **P2-A closure:** confirm system boundaries, world identity/version model, generation determinism strategy, chunk lifecycle, persistence boundary, and interfaces to P1/P3/P4.
2. **P2-B prototype:** data-only macro model and connected three-district graph; prove reproducibility/connectivity without high-density visuals.
3. **P2-B scene proof:** instantiate a small representative set of buildings/roads and validate traversal, navigation seams and camera readability.
4. **P2-D foundation:** implement chunk descriptors, lifecycle and persistent delta round-trip before scaling district content.
5. **P2-C expansion:** add medical/military/outskirts and local detail only after macro/chunk contracts hold.
6. **P2-E/P2-F:** add distant aggregate simulation, day/night and idempotent world events through authoritative clock.
7. **P2-G:** profile, stress, persistence and regression-test; determine city scale and streaming budgets from evidence.

This ordering intentionally brings persistence/chunk lifecycle proof forward before broad city content; otherwise content may need to be rebuilt around an unsuitable streaming model.

## 12. Open decisions and evidence required

| Open item | Candidate directions | Evidence required before selection |
|---|---|---|
| Chunk dimensions | Small/medium/large world-space cells | Representative building/road footprint, nav seams, memory and load-time benchmarks |
| World footprint/district count | Incremental districts vs fixed final footprint | Travel-time/gameplay design and measured content/streaming budget |
| Macro road topology | Authored graph templates, constrained procedural graph, hybrid | Three-district prototype, route alternatives, seed variation |
| Generation threading | Main-thread budgeted generation vs worker data generation | Godot 4.8 thread-safety and frame-time prototype |
| Persistence layout | Single world file vs manifest + per-chunk records | Save size, mutation frequency, atomicity and recovery benchmarks |
| Generator compatibility | Keep old generator versions vs bake canonical base snapshots | Release support policy and storage/maintenance cost |
| Distant simulation | Scheduled event model vs aggregate region state + events | P3/P4 ownership contracts and consequence-preservation tests |
| Day length/presentation curve | Existing approved clock conversion; visual curve variants | Existing P1 rules, visibility/gameplay review and renderer benchmark |
| Streaming thresholds/budgets | Configurable hysteresis and per-frame work caps | Target-hardware profiling; no numeric assumptions beforehand |

## 13. Static audit alignment and current implementation gap

The source audit recorded in `docs/P2_CITY_WORLD_CONTRACT.md` found:

- `scenes/main.tscn` and `scenes/neighborhood_blockout.tscn` represent a bounded authored 3D sample, not a generated city.
- No city generator, chunk streamer, world-region persistence registry or P2 test suite currently exists in the source tree.
- `SimulationClock` is the authoritative fixed-step clock in current source; P2 must consume it.
- Save schema v5 has no world seed, generator/content version, chunk manifest or chunk delta payload.
- `world_climate_controller.gd` is not a day/night/event system.

These are static repository observations. Godot 4.8 import/parser/runtime/performance checks remain unexecuted.

## 14. P2-A status

- System boundaries and data flow: **SPECIFIED; partially source-integrated**.
- Deterministic world identity/generation: **IMPLEMENTED at reference/source level; engine conformance NOT RUN**.
- Chunk data/lifecycle/streaming: **PARTIALLY IMPLEMENTED; production SceneTree/navigation and budgets remain open**.
- World persistence and compatibility: **PARTIALLY IMPLEMENTED; snapshot v3 and explicit migrations exist; DB-09 physical layout and DB-19 retention/remap remain open**.
- Distant simulation: **PARTIALLY IMPLEMENTED; aggregate store, atomic event transactions, bounded dispatcher and clock-step gate exist; P3/P4 adapters/parity remain pending**.
- Day/night/event architecture: **SPECIFIED; event transport implemented at reference level; day/night curve and DB-15 remain open**.
- Godot prototype and runtime validation: **NOT RUN**.
- P2-A: **IN PROGRESS pending DB-09/DB-19 decisions, full interface review and acceptance evidence**.


## 15. Detailed data contract reference

The logical field-level contracts for the world manifest, macro model, chunk key/descriptor, persistent chunk delta, entity ownership, world event records, snapshot consistency and required fixtures are maintained in `docs/P2_WORLD_DATA_CONTRACT.md`. This is a companion proposal; it does not fix open numeric or serialization choices.


## 13. Source-to-architecture integration audit — 2026-12-23

This addendum distinguishes target architecture from capabilities actually present in the P2 branch source.

### 13.1 Lifecycle ownership

- The current `scripts/session_controller.gd` owns the MVP supply-run objective flag and resets domain services. It does not expose a complete Running/Paused/Loading/Transitioning/Ended lifecycle state machine or world-transition transaction.
- Therefore, the earlier statement that the current SessionController already owns full lifecycle authority is not a source fact. The target requires one lifecycle coordinator (evolve SessionController or introduce SessionCoordinator) with exclusive authority to enable/disable/reset/restore the SimulationClock and to gate world activation.
- No second gameplay clock or independent domain-level time progression is permitted.

### 13.2 Save/load integration boundary

- Current `scripts/save_manager.gd` writes P1 save schema v5 and includes `simulation_time_usec` plus `simulation_step_remainder_usec`; it does not contain world identity, generator/catalog versions, macro model, chunk manifest, chunk deltas, or world-event records.
- Current save capture scans live scene-tree groups for MVP entities. Current restore validates the normalized P1 payload before the first restore call, but then restores several domains sequentially and defers some world-state restoration through `call_deferred`. This is not yet a whole-world isolated restore transaction.
- P2 must introduce a coordinator-level snapshot/restore protocol that collects data-only snapshots from domain owners, validates the complete combined candidate in isolation, stages the target world, and activates it only after every mandatory restore succeeds. Existing P1 schema v1-v5 migration behavior must remain covered.
- Do not silently call the next envelope version v6: decide whether the outer envelope and world schema are separate version axes, then document the migration path before implementation.

### 13.3 Clock adapter constraints

- Source inspection confirms `SimulationClock` uses integer microseconds, a one-second simulation quantum, a six-step per-frame cap, normal rate 12, sleep/rest rate 60, and a 500 ms frame-stall emergency pause. P2 must consume emitted fixed steps/current accumulated time and must not bypass these policies.
- The clock source exposes direct enable/restore/reset methods. Exclusive lifecycle coordination is therefore an architectural invariant to enforce in integration tests, not a guarantee currently enforced by the API surface.
- Runtime behavior remains unverified because Godot 4.8 has not been executed in this environment.

### 13.4 Required integration gates

Before P2-A closure, the interface/validation matrix in `docs/P2_INTERFACE_VALIDATION_MATRIX.md` must be reviewed alongside this proposal. It records producer/consumer ownership, current source status, failure behavior, and mandatory automated evidence for the P1 clock/save boundary and P3/P4 extension points.


## 15. Event transport and unresolved-decision references

- The generic event envelope, durable inbox/outbox handshake, replay protection, failure semantics and P3/P4 adapter contract are specified in `docs/P2_WORLD_EVENT_ENVELOPE.md`.
- The decision/benchmark evidence plan is specified in `docs/P2_DECISION_BENCHMARK_REGISTER.md` (DB-01 through DB-20).
- P2 dispatches generic versioned envelopes only. P3 and P4 retain exclusive ownership of their event type catalogs, payload schemas, eligibility, conflict resolution and gameplay consequences.
- Event transport is at-least-once; domain effects must be idempotent through durable consumer receipts. No exactly-once delivery claim is made.
- Unknown required event schemas/adapters are preserved in quarantine; P2 must not silently discard or emulate P3/P4 behavior.
- DB-01/02/03/05/06/08/10/12/13/14/18 are closed at logical-contract level only; DB-16 is product-approved. Remaining benchmark/product decisions retain their explicit OPEN/PARTIAL status in `P2_DECISION_BENCHMARK_REGISTER.md`. No logical closure implies implementation or runtime acceptance.


## Save/restore source-audit reference — 2026-12-23

See `docs/P2_SAVE_RESTORE_BOUNDARY_AUDIT.md` for the source-verified P1 save/restore sequence, the non-atomic in-memory restore limitation, coordinator-owned activation barrier, clock ownership constraints, and SR-001..SR-010 required fixtures. This evidence note is static review only; it does not represent implementation, runtime validation, or closure of P2-A.


## Version compatibility policy reference — 2026-12-23

See `docs/P2_VERSION_COMPATIBILITY_POLICY.md` for the proposed fail-closed compatibility matrix, independent version axes, staged migration ordering, generator/catalog compatibility rules, downgrade/backup safeguards and VC-001..VC-012 required fixtures. This is a technical proposal; version retention, old-generator support, quarantine UX and destructive recovery behavior remain open. No runtime validation is claimed.


## Deterministic generation conformance reference — 2026-12-23

See `docs/P2_DETERMINISTIC_GENERATION_CONFORMANCE.md` for the cross-platform determinism contract: canonical input/seed encoding requirements, isolated named RNG streams, stable ordering and IDs, numeric/hash constraints, chunk-order and thread-schedule independence, versioning triggers, and fixtures DG-001..DG-014. This narrows the semantic requirements for DB-01/DB-02 without selecting the seed width, PRNG, digest, numeric precision, or platform guarantee. It is a proposal; no generator implementation or runtime/cross-platform test is claimed.


## Restore coordinator contract reference — 2026-12-23

The detailed coordinator ownership, staged restore, participant commit/rollback, async generation token and save snapshot guarantees are specified in `docs/P2_RESTORE_COORDINATOR_CONTRACT.md`. This is a logical architecture contract; current P1 SaveManager does not yet implement it.


## Canonical entity registry and durable event transaction reference — 2026-12-23

`docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md` selects a world-level canonical entity registry; chunks are derived spatial indexes, not owners of moving entity state. It also specifies producer mutation+outbox and consumer effect+inbox atomic logical commits. DB-08 and DB-14 are closed at logical-contract level only; physical persistence, batching and performance remain open. Required EO-001..EO-016 fixtures are not yet executed.


## Seed, PRNG and coordinate baseline — 2026-12-23

`docs/P2_SEED_RNG_AND_COORDINATE_CONTRACT.md` selects a 128-bit canonical world seed, SHA-256 domain-separated named streams feeding xoshiro128**, and a world-global X/Z grid with mathematical-floor negative coordinate mapping. DB-01/DB-02/DB-05 are logically specified; GDScript/cross-platform conformance remains a required gate. Chunk dimensions remain undecided under DB-04.


## Macro snapshot and chunk scheduling policy — 2026-12-23

- **DB-03:** the canonical macro model is persisted per world with generator/content provenance and integrity hash; restore validates and loads it rather than silently regenerating it under current generator code. Physical format/size remains open.
- **DB-06:** begin with budgeted main-thread lifecycle orchestration; only pure-data tasks may later run on workers after thread-safety, cancellation, stream isolation and byte-equivalence fixtures pass. SceneTree mutation remains main-thread-only. This is a safety baseline, not a performance result.


## Persistence architecture baseline — 2026-12-23

The logical persistence model is defined in `docs/P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md`: manifest + macro snapshot + sparse chunk deltas + canonical entity registry + durable event records + coordinator/session snapshot + recovery metadata. SHA-256 per canonical record and a canonical manifest inventory root are selected for integrity. Physical layout A/B/C remains benchmark-open; coordinator quiescence and preservation of the last known-good snapshot are mandatory.


## Distant simulation baseline — 2026-12-23

The P2 distant-simulation framework is defined in `docs/P2_DISTANT_SIMULATION_CONTRACT.md`: durable discrete events + domain-owned region aggregates + canonical unique entities; event-driven wakeups with deterministic bounded catch-up. Active and distant authority may never advance the same state simultaneously. P3/P4 own domain semantics, parity and any approximation approval. Numeric cadence and budgets remain open.


## Current source reconciliation — 2026-12-24

The initial architecture and source-audit sections above document the 2026-12-23 design phase. Their statements that P2-A is in progress, P2-B–G are partial/not started, SaveManager restore is deferred, or chunk/catalog integrations are absent are historical and are superseded by the current branch source and `docs/P2_A_EXIT_REVIEW.md` / `docs/P2_CITY_WORLD_CONTRACT.md`.

- P2-A–P2-G source integration is complete for the connected six-district sample: deterministic macro/catalog generation, local district sites/composition, chunk descriptors/materialization/streaming lifecycle, persistent entity registry, region aggregates, durable event queue/receipts, world-time presentation adapter, startup readiness and staged SaveManager restore are integrated.
- P2 world persistence uses schema v5 with canonical record manifest/integrity checks inside the atomic SaveManager schema-v7 save artifact. The implementation uses one atomic save artifact; no separate journal/chunk-file layout is claimed.
- Initial engineering baselines are recorded in `P2_DECISION_BENCHMARK_REGISTER.md`; they are source policies, not measured runtime winners. Final art, navigation acceptance, full-city expansion and target-device performance remain later gates.
- Latest code/test source commit is recorded in `docs/BUILD_STATUS.md`. Current Python test inventory is 196 unittest methods plus the RNG verifier; latest-head execution remains NOT RUN. Godot 4.8 parser/runtime and eight SceneTree fixtures remain NOT RUN.

**Disposition:** P2-A–P2-G source-complete for the connected sample; runtime, visual, performance and latest-head execution gates remain open.
