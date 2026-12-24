# AFTER ZERO — P2 World Data Contract

**Status:** P2 world data source contracts implemented through schema v5; executable/runtime validation remains pending  
**Date:** 2026-12-23  
**Authority:** `docs/P2_CITY_WORLD_CONTRACT.md` and `docs/P2_ARCHITECTURE_DESIGN.md`  
**Purpose:** Define the minimum logical data contracts required before generator, streamer, and world persistence implementation.

This document defines the logical fields and invariants beneath the implemented source format. Selected P2 baselines now include one atomic SaveManager artifact (DB-09), schema-v5 per-record SHA-256 manifest (DB-10), 40×40 chunks with bounded streaming policy (DB-04/11), and exact-version fail-closed compatibility (DB-19). Seed representation and coordinate mapping are defined in `P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`.

## 1. Identity and version separation

These identifiers answer different questions and must not be conflated:

| Field | Meaning | Changes when |
|---|---|---|
| `world_id` | Identity of one created world/save namespace | A new world is created |
| `world_seed` | Deterministic input for generated world content | A different world is generated |
| `generator_version` | Exact rules used to build macro/chunk base data | Generation semantics change |
| `content_catalog_version` | Stable catalog of district/building/prop/resource archetypes and IDs | Content identity/placement compatibility changes |
| `world_schema_version` | Encoding/meaning of persisted world records | Persisted world-data structure changes |
| `save_envelope_version` | Outer save container/migration format | Overall save envelope changes |
| `game_build_id` | Diagnostic/release build identity | A build is produced |

Do not use the game build number as a substitute for generator or data schema versions. Cosmetic changes that do not alter IDs, placement, collision, navigation, or gameplay semantics need not automatically invalidate a generated world; define catalog compatibility rules explicitly.

## 2. World manifest

A logical `WorldManifest` contains:

| Field | Type | Required | Invariant |
|---|---|---:|---|
| `world_id` | stable string/UUID-like ID | yes | Non-empty; unique in local save namespace |
| `world_seed` | integer seed | yes | Valid for the selected deterministic RNG implementation |
| `generator_version` | stable version ID | yes | Must resolve to a supported generator or explicit migration |
| `content_catalog_version` | stable version ID | yes | Must resolve to compatible stable content IDs |
| `world_schema_version` | integer | yes | Supported version with complete migration path |
| `macro_model_hash` | stable digest | yes | Must match reconstructed/stored macro model |
| `macro_model_snapshot` | data object or reference | policy-dependent | Stored or reconstructible exactly for this world/version |
| `world_simulation_time_usec` | non-negative integer | yes | Must agree with authoritative P1 SimulationClock snapshot |
| `district_index` | stable district IDs and coarse bounds | yes | No duplicate IDs; bounds consistent with macro model |
| `chunk_index` | chunk keys and persisted revision metadata | policy-dependent | Index must not claim missing required chunk data |
| `manifest_revision` | non-negative integer | yes | Monotonic per committed world snapshot |

The manifest must not duplicate mutable copies of player needs, inventory, injuries, or other P1 domain state. The outer save transaction coordinates a coherent snapshot across P1 and P2 owners.

## 3. Macro world model

The macro model is data-only and independent of scene nodes. It contains:

- district records: stable ID, district family, macro region/bounds, generation constraints and landmark references;
- road/path graph nodes and edges: stable IDs, endpoints, road class/type, connectivity and expansion flags;
- major landmark anchors and authored exceptions;
- chunk-to-district membership references or a deterministic query mechanism;
- cross-region/exit/expansion anchors;
- macro generator compatibility metadata.

Macro invariants:
1. All required initial districts are connected through the global road/path graph.
2. The connected P2 sample contains residential, commercial, industrial, medical, military and outskirts district families, with an explicit expansion anchor.
3. Authored macro anchors and constraints are connected by deterministic procedural road geometry; a redundant alternate-route threshold is not required for this P2 sample and remains a later topology/content choice.
4. Graph node/edge IDs are stable and collision-checked.
5. The graph is independent of chunk request/load order.
6. District membership is not required to align with chunk boundaries.
7. Major roads are global graph features clipped into chunks, not independently rolled local features.

The macro snapshot is small relative to full geometry and should be stored in the manifest or represented by a verified deterministic reconstruction plus hash. Which strategy is selected remains subject to measurement; a world must never silently reconstruct a different macro graph.

## 4. Chunk key and generated descriptor

### 4.1 Chunk key

Logical key:

- `x`: signed integer chunk coordinate on world XZ plane;
- `z`: signed integer chunk coordinate on world XZ plane;
- optional `layer`: only if a proven multi-level/underground world requirement needs it.

Physical chunk dimensions, vertical partitioning and chunk bounds remain open. World-global X/Z origin (0,0), signed chunk coordinates and mathematical-floor mapping are defined in `P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`.

### 4.2 Generated chunk descriptor

A generated descriptor is immutable for a fixed world identity and generation/content versions:

| Field | Type | Purpose |
|---|---|---|
| `chunk_key` | ChunkKey | Stable spatial identity |
| `generator_version` | version ID | Prevents ambiguous reconstruction |
| `content_catalog_version` | version ID | Resolves stable archetype IDs |
| `district_refs` | array of stable IDs | District membership, including boundary overlap |
| `feature_descriptors` | typed array | Roads, footprints, buildings, entrances, props and spawn anchors |
| `seam_connectors` | typed array | Cross-chunk road/path/portal contracts |
| `navigation_metadata` | data object | Traversable surface and connectivity hints |
| `descriptor_hash` | stable digest | Detects nondeterministic or incompatible output |

Each generated feature needs a stable deterministic ID, a known archetype/content ID, transform/placement data, and only the static properties required to instantiate it. Mutable player/world changes do not modify this base descriptor.

### 4.3 Deterministic stream contract

A random stream is derived from a canonical tuple:

`(world_seed, generator_version, subsystem_key, chunk_x, chunk_z, stable_region_key)`

Not every subsystem needs every tuple element; the derivation rule must be versioned and documented. Separate streams are required for macro layout, roads, building footprints, building variants, props, resources, and other independent placement domains.

The exact RNG algorithm and seed encoding must be fixed before implementation and covered by golden fixtures. Never depend on iteration order of dictionaries, scene nodes, filesystem enumeration, thread completion, or a shared mutable global RNG.

## 5. Persistent chunk delta

A `ChunkDelta` stores only mutable state that cannot be reconstructed from the generated base:

| Field | Type | Invariant |
|---|---|---|
| `chunk_key` | ChunkKey | Matches owning chunk |
| `delta_schema_version` | integer | Explicitly migratable |
| `revision` | non-negative integer | Increases after committed mutations |
| `mutations` | array | Stable entity ID + type + state version + validated payload |
| `entity_records` | array | Chunk-local anchored persistent records only; moving/dynamic entities are canonical in the world-level entity registry (DB-08) |
| `tombstones` | array of stable IDs | Records generated entities permanently removed/consumed where needed |
| `last_simulation_time_usec` | non-negative integer | Last committed logical world time for this delta |
| `integrity_hash` | digest | Detects truncation/corruption if adopted by storage format |

Mutation records must be data-only. A record must not serialize a live Node, Resource instance, object pointer, scene path as sole identity, or arbitrary script state.

Unknown required mutation types or unsupported state versions must fail validation or enter an explicit migration. Unknown optional presentation-only fields may be ignored only if the schema explicitly marks them optional.

## 6. Persistent entity identity and ownership

Every persistent dynamic entity has one stable world-scoped `entity_id`, type/schema version, monotonic state revision, explicit lifecycle state, origin provenance where applicable, canonical world position and data-only payload. The world-level entity registry is the sole authority for canonical mutable entity state.

Chunks are spatial partitions only. They may maintain derived spatial index references containing entity ID and observed state revision; they do not own canonical copies of moving entities. Chunk unload cannot delete canonical entities. Crossing a chunk boundary updates the canonical registry record and derived spatial-index generation in one coordinator snapshot transaction. Indexes are rebuilt from the registry and stale revisions are rejected/rebuilt.

The detailed record schema, movement transaction, spawn/despawn semantics and EO-001..EO-016 fixtures are specified in `docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md`. This closes DB-08 at the logical architecture level; physical registry placement and performance remain open under DB-09/DB-11.

## 7. World event record

A persistent scheduled event has:

- `event_id`: deterministic, globally unique within the world;
- `event_type_id`: stable event definition ID;
- `event_schema_version`: payload version;
- `due_at_usec`: absolute authoritative simulation time;
- `status`: pending, resolved, cancelled, or another explicitly approved lifecycle value;
- `region_ref` / `chunk_ref`: optional target scope;
- `payload`: validated data-only event context;
- `resolution_id`: stable result identity when resolved.

Event processing must be idempotent. Reprocessing the same event at the same or later simulation timestamp must not duplicate its consequence. Event randomness, if any, must derive from the event's stable ID and versioned event stream, not from load order or frame count.

P2 defines generic scheduling and persistence only. P3 owns zombie ecology/encounter event semantics; P4 owns community event semantics.

## 8. Snapshot consistency and load ordering

A world snapshot must capture the same logical simulation point across:

1. authoritative P1 SimulationClock;
2. world manifest and macro identity;
3. chunk mutation revisions;
4. persistent entity ownership/state;
5. scheduled/resolved world event records;
6. player/session references that depend on the world.

Recommended load sequence:

1. Read and validate outer envelope and all schema/version metadata.
2. Validate world identity and generator/content compatibility.
3. Reconstruct or restore the exact macro model and verify its hash.
4. Validate chunk index, deltas, entity IDs, ownership and event references.
5. Build required runtime chunk data and scene instances in an isolated target world.
6. Apply deltas and persistent entity records.
7. Restore event scheduler and aggregate region state.
8. Restore P1 clock/session/player state under the approved lifecycle boundary.
9. Activate simulation only after the complete world is coherent.

If any mandatory step fails, do not partially mutate the active world. Preserve source saves and report a typed failure/recovery result.

## 9. Required validation fixtures

Before P2 data contracts are considered implementation-ready, create automated fixtures for:

- same world identity/version -> same macro hash;
- same chunk requested in any order -> same descriptor hash;
- independent subsystem stream stability after unrelated content additions;
- macro road graph connectivity and alternate route checks;
- district membership and boundary-crossing chunks;
- seam connector agreement between neighboring chunks;
- unique IDs across generated and persistent entities;
- chunk delta apply/reapply idempotency;
- entity ownership transfer without duplication/loss;
- event scheduling/resolution idempotency;
- save/load round trip and world-version rejection/migration;
- corruption and backup recovery.

## 10. Open items

The following cannot be fixed by this logical data contract alone:

- seed integer width, signedness, and exact RNG algorithm;
- exact world/chunk coordinate units and chunk dimensions;
- macro graph encoding and whether the macro snapshot is stored or reconstructed;
- persistence file partitioning and integrity hash algorithm;
- entity ownership policy for moving entities;
- supported old generator/content versions and world upgrade policy;
- exact distant-region aggregate fields and P3/P4 event payload contracts;
- save frequency/trigger and player-facing recovery policy.

P2-A source implementation is complete: the logical records below are persisted in one atomic artifact with schema-v5 per-record inventory, explicit migration gates and opaque optional-record preservation. Executable and power-loss acceptance remain pending.


## Version compatibility policy reference — 2026-12-23

See `docs/P2_VERSION_COMPATIBILITY_POLICY.md` for the proposed fail-closed compatibility matrix, independent version axes, staged migration ordering, generator/catalog compatibility rules, downgrade/backup safeguards and VC-001..VC-012 required fixtures. This is a technical proposal; version retention, old-generator support, quarantine UX and destructive recovery behavior remain open. No runtime validation is claimed.


## Deterministic generation conformance reference — 2026-12-23

See `docs/P2_DETERMINISTIC_GENERATION_CONFORMANCE.md` for the cross-platform determinism contract: canonical input/seed encoding requirements, isolated named RNG streams, stable ordering and IDs, numeric/hash constraints, chunk-order and thread-schedule independence, versioning triggers, and fixtures DG-001..DG-014. This narrows the semantic requirements for DB-01/DB-02 without selecting the seed width, PRNG, digest, numeric precision, or platform guarantee. It is a proposal; no generator implementation or runtime/cross-platform test is claimed.


## Entity registry ownership reference — 2026-12-23

See `docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md` for the selected world-level canonical entity registry, chunk-derived spatial indexes, cross-chunk movement transaction, restore requirements and EO-001..EO-016 fixtures. Chunk ownership of dynamic entities is no longer the logical persistence model. Physical storage remains benchmark-dependent.


## Seed, RNG and coordinate contract reference — 2026-12-23

See `docs/P2_SEED_RNG_AND_COORDINATE_CONTRACT.md` for the selected 128-bit seed representation, canonical stream derivation, xoshiro128** transition, golden vector, independent subsystem streams, world-global coordinate origin and negative-coordinate mapping. DB-01/DB-02/DB-05 are closed at logical-contract level only; chunk dimensions remain DB-04 OPEN and no runtime conformance is claimed.


## Canonical macro snapshot policy — 2026-12-23

The generated macro world is stored as authoritative immutable per-world data after world creation: district/region anchors, global road topology, landmark and portal references, expansion corridors and stable macro IDs. The snapshot records generator/content provenance and a canonical integrity hash. Loading restores and validates the stored macro model; it does not silently regenerate it under a newer generator. Changes require an explicit versioned migration or a fail-closed incompatibility result. This closes DB-03 at source-contract level; DB-09 selects the atomic artifact and DB-10 selects the schema-v5 record manifest. Runtime size and power-loss measurements remain pending.


## Persistence record and integrity contract reference — 2026-12-23

See `docs/P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md` for the logical world record decomposition and DB-10 SHA-256 integrity scheme. The decomposition separates manifest, macro snapshot, district-region catalog, sparse chunk descriptors/deltas, world entity registry, durable event records, region aggregates, optional extension records and recovery metadata. The selected physical artifact is one atomic SaveManager record; internal logical records are individually hashed by the schema-v5 manifest. No power-loss guarantee is claimed without execution on target storage.


## Approved macro model authoring baseline — 2026-12-23

DB-16 Option B is approved. The P2-B macro data model, authored anchor/constraint records, deterministic global road graph, validation invariants, failure semantics and MAC-001..MAC-016 fixtures are specified in `docs/P2_MACRO_WORLD_MODEL_CONTRACT.md`. This supplements the logical macro fields above; it does not select numeric city scale/density or chunk dimensions, and the fixtures are specified but not executed.


## Chunk entity ownership clarification — 2026-12-24

The ChunkDelta entity_records field is restricted to chunk-local anchored persistent records that do not migrate between chunks. All persistent moving/dynamic entities are canonical only in the world-level entity registry selected by DB-08. Chunk spatial-index entries are derived references containing entity_id and observed state_revision; they are rebuildable and never second canonical copies. This resolves the apparent overlap between the original ChunkDelta field list and the later entity-registry ownership contract.


## P2-D chunk foundation implementation reference — 2026-12-24

See docs/P2_D_CHUNK_FOUNDATION_CONTRACT.md for the engine-independent descriptor, sparse delta, entity-registry/spatial-index and lifecycle implementation baseline. The Python reference and GDScript source are present with 25 Python test methods and 30 GDScript assertions, authored/read back but NOT RUN. DB-04 physical dimensions, DB-09 storage layout and DB-11 performance budgets remain open.


### World snapshot and dirty-chunk barrier implementation — 2026-12-24

P2-D reference stores now aggregate the macro snapshot, chunk descriptors, chunk deltas and world-level entity registry into a canonical integrity-checked world snapshot. Runtime loaded-chunk state and spatial indexes are omitted and rebuilt. Dirty chunks block unload and application snapshot until the delta is committed. Chunk descriptors persist the explicit width/depth inputs they were generated against; attempting to reuse a descriptor with different dimensions fails closed. These are source/reference semantics only; DB-09 physical persistence and DB-04 production dimensions remain open.


## Current source implementation status — 2026-12-24

P2-A through P2-G source contracts and selected initial baselines are implemented. World snapshots are schema v5; the manifest inventories required records with stable keys, schema versions, canonical byte lengths, revisions and SHA-256 hashes, then hashes the inventory root. `optional_records` preserves future unknown optional payloads. The macro/region catalog is restored by exact version and hash; no silent generator regeneration or archetype remap occurs. P2-C produces deterministic local streets and non-overlapping parcel placements; P2-D projects them into chunks and materializes them under bounded scene/streaming caps. Python/GDScript/engine and performance validation remains unexecuted.
