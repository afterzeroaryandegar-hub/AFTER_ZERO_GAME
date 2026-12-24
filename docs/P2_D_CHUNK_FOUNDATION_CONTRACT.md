# AFTER ZERO — P2-D Chunk Foundation Contract

**Status:** P2-D source integration complete: chunk data/persistence, explicit-input materializer, lifecycle-to-SceneTree runtime bridge, startup handshake, typed-key streaming planner and selected initial scale policy are integrated. DB-04 baseline is 40×40 world units; enter/release radii are 60/80 units. These are engineering baselines, not measured winners. Godot SceneTree/Navigation/seam and target-device performance validation remain NOT RUN.

## 1. Scope and authority

P2-D builds the data/lifecycle foundation on the existing world-global X/Z coordinate and persistence contracts. It depends on:
- P2_WORLD_DATA_CONTRACT.md for ChunkKey, generated descriptors and sparse deltas;
- P2_SEED_RNG_AND_COORDINATE_CONTRACT.md for signed coordinates and mathematical floor;
- P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md for canonical dynamic entity ownership;
- P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md for canonical record integrity and recovery semantics;
- P2_RESTORE_COORDINATOR_CONTRACT.md for coordinator-owned snapshots and activation.

Physical dimensions are always explicit inputs to reference functions. Fixture dimensions (e.g. 4×4 or 10×10 abstract test cells) are test parameters only and do not approve DB-04.

## 2. Chunk identity and geometry

ChunkKey is the signed integer pair (x,z). For positive finite width/depth:
- chunk_x = floor(world_x / width);
- chunk_z = floor(world_z / depth);
- bounds are [x*width,(x+1)*width) × [z*depth,(z+1)*depth).

Invalid, non-finite or non-positive dimensions fail closed. No origin is stored per chunk; all chunks use the world-global origin.

## 3. Immutable generated descriptor

A descriptor is a pure-data immutable record for (world identity, ChunkKey, generator version, content catalog version, macro snapshot hash). It contains:
- stable ChunkKey and provenance;
- district references (currently only district anchors whose authored point lies in the chunk; this is not a substitute for future authored district-boundary polygons);
- deterministic clipped road-segment feature records;
- stable seam connector IDs and boundary positions;
- navigation metadata limited to road/connector hints, not a claim of Godot Navigation connectivity;
- a canonical SHA-256 descriptor hash.

Feature IDs derive from source road identity, source segment/piece identity and ChunkKey, not request order or Node identity. A global road segment is partitioned into positive-length parameter intervals; each interval has exactly one owner selected by its midpoint and mathematical-floor ChunkKey. Adjacent intervals share exact reconstructed endpoints and stable connector IDs. The source macro road remains authoritative; chunk clipping never creates or redefines global topology.

## 4. Sparse ChunkDelta

A delta is a versioned data-only record:
- ChunkKey;
- explicit delta schema version;
- monotonically increasing committed revision;
- canonical mutation records with stable IDs, mutation type, state schema and payload;
- chunk-local persistent records for non-moving/anchored generated content;
- tombstones for permanently removed generated features;
- last committed authoritative simulation timestamp;
- SHA-256 integrity hash over canonical record bytes.

A delta commit uses compare-and-swap against the expected current revision and rejects simulation-time regression. Applying a delta creates an effective view and never mutates the immutable generated descriptor. Unknown required mutation types/schemas fail closed. The physical storage layout and multi-record atomicity remain DB-09 benchmark decisions.

**Entity ownership reconciliation:** all persistent moving/dynamic entities are canonical in the world-level entity registry (DB-08). Any entity_records retained in a chunk delta are limited to chunk-local anchored records; they must not duplicate the canonical dynamic entity registry. Chunk spatial-index entries are derived references (entity_id,state_revision) and can be rebuilt.

## 5. World entity registry and spatial indexes

The reference registry validates world-scoped stable IDs, entity type/schema, state revision and finite world position. Spatial indexes are derived from canonical registry records and carry the observed state revision. Cross-chunk movement is prepared on a deep copy, validates the expected prior revision, increments the canonical revision once, computes the new owner ChunkKey and rebuilds the derived index. Failure leaves the source registry unchanged. This is a reference transaction; the production coordinator must include it in the same world snapshot boundary as other state.

## 6. Chunk lifecycle state machine

Budgeted main-thread-first lifecycle:
UNLOADED → QUEUED → GENERATING_DATA → VALIDATING_DATA → INSTANTIATING → APPLYING_PERSISTENT_DELTA → ACTIVE.

Unload:
ACTIVE → QUIESCING → CAPTURING_DELTA → SAVING → UNLOADED.

Every request carries a monotonically increasing token. Results with stale tokens are rejected. Cancellation is allowed before activation; it is not allowed after activation or while quiescing/capturing/saving. A chunk cannot unload before its delta commit completes. The reference coordinator owns no Nodes and does not perform SceneTree mutation or worker-thread generation.

## 7. Required independent fixtures

- CK-001..CK-008: signed coordinates, floor behavior, bounds, deterministic descriptor, stable IDs, district-anchor references and provenance.
- CLIP-001..CLIP-008: positive-length interval partition, one owner per interval, endpoint continuity, seam identity, diagonal/corner/tangent/zero-length behavior and request-order independence.
- CD-001..CD-010: canonical ordering, mutation schema, tombstone uniqueness, integrity, revision CAS, monotonic simulation time, wrong-key rejection, immutable base preservation and delta round-trip.
- ER-001..ER-008: registry uniqueness, stable world identity, derived-index rebuild, stale revision rejection and atomic cross-chunk movement.
- LC-001..LC-008: lifecycle transition order, cancellation, stale-token rejection, save/unload ordering and safe failure state.

The current Python test file implements 33 reference methods for the above categories. These are authored/read back but are not claimed executed in this checkpoint.

## 8. Explicitly deferred

- DB-04 physical width/depth and vertical layers;
- DB-06 worker-thread generation; budgeted orchestration is the baseline until measured proof;
- DB-09 physical record packing/journal choice and multi-record atomicity;
- DB-11 numeric memory/frame-time/load budgets;
- SceneTree publication of materialized chunk roots, NavigationServer connectivity, rendering seam validation, resource lifetime and platform save durability;
- district boundary polygons and production authored local geometry.

No deferred value may be guessed from the abstract fixture.


## Reference implementation checkpoint — 2026-12-24

Added tools/validation/p2_chunk_world.py with explicit-dimension signed ChunkKey mapping, half-open bounds, immutable clipped-road descriptors, stable feature/seam IDs, canonical descriptor hashes, versioned sparse ChunkDelta sealing/validation, revision compare-and-swap, monotonic timestamp checks, immutable-base delta application, world-level entity registry validation, derived spatial-index construction, isolated cross-chunk movement preparation and a tokenized lifecycle state machine. Added 33 Python reference test methods in tools/validation/test_p2_chunk_world.py.

Added scripts/p2_chunk_world.gd and scripts/p2_chunk_lifecycle.gd as the GDScript counterparts, plus tests/p2_chunk_world_test.gd with 46 assertions. The GDScript code keeps dimensions explicit and does not perform SceneTree mutation or worker-thread work. All new source/test files are committed and read back. Python and GDScript test suites have NOT RUN; GDScript/Python byte parity and Godot runtime/navigation are not claimed.


## World persistence and unload barrier — 2026-12-24

Added WorldPersistenceStore in the Python reference and P2WorldPersistence in GDScript. The in-memory reference store ties the macro snapshot, immutable chunk descriptors, sparse chunk deltas and canonical world-level dynamic entity registry into one integrity-checked application snapshot. It validates expected world/macro identity on restore, checks descriptor dimensions against the existing chunk policy, restores chunk records in canonical key order, and deliberately rebuilds spatial indexes on demand rather than persisting derived indexes.

A loaded chunk can be marked dirty after an authoritative mutation. Dirty chunks cannot unload and an application snapshot is rejected until the chunk delta is committed at the expected revision; successful commit clears the dirty marker. The store is an in-memory reference and does not choose the DB-09 physical file/record layout. Python fixtures now contain 33 test methods; GDScript chunk/world persistence fixtures contain 46 assertions. Both suites remain NOT RUN.


## DB-11 streaming policy alignment — 2026-12-24

The chunk foundation follows the DB-11 logical policy: demand and release boundaries are asymmetric; unload is forbidden while dirty/uncommitted state, active ownership residency, save/capture work or a current lifecycle operation requires the chunk. Lifecycle tokens remain the authority for rejecting stale work. Request priority must be deterministic and route-aware, with stable tie-breaking. This contract does not assign radii, per-frame quotas, concurrency, memory or frame-time budgets. Those remain benchmark inputs, not production defaults. SceneTree changes remain on the main thread.

## Save/restore coordinator integration checkpoint — 2026-12-24

`P2WorldPersistence` can now be attached to `WorldSessionCoordinator` as the active world data store. The coordinator exposes capture, pure restore preparation, COMMITTING-only publication and prior-store checkpoint restoration. `SaveManager` includes the canonical world snapshot in schema-v7 session payloads, rejects saving an attached store whose snapshot is blocked by dirty chunks, and restores P2 before P1 clock/session participants. Rollback restores the retained previous store reference before restoring the clock and reopening the notification barrier.

The v1-v6 P1 save migration chain remains supported through v7; legacy P1-only data receives an explicit empty P2 snapshot. If a P2 store is already attached, attempting to restore such a legacy save fails closed rather than silently dropping the active world. The physical storage layout remains DB-09 benchmark-open.

**Not yet complete:** no runtime WorldSession startup path currently creates and attaches a production store; scene/chunk activation, runtime entity adapters, event durability participants and end-to-end transaction fixtures remain open. The new GDScript fixtures are authored/read back but NOT RUN; Godot 4.8 parser/import/runtime validation remains NOT RUN.

## WorldSession aggregate ownership checkpoint — 2026-12-24

Added `P2WorldSession`, a validated aggregate owning the macro model and the matching `P2WorldPersistence` store. It can be created only from a macro model passing canonical validation, or restored from a valid integrity-checked world snapshot. The aggregate validates world ID and macro hash agreement and delegates canonical snapshot capture to its persistence store.

`WorldSessionCoordinator` now retains one active WorldSession aggregate, with explicit create/attach/get/clear operations. Snapshot capture remains QUIESCING-only; restore preparation remains PREPARING-only; publication remains COMMITTING-only; rollback restores the exact prior aggregate reference. SaveManager's schema-v7 P2 snapshot path now flows through this aggregate rather than exposing a bare persistence store as the session owner.

The main-scene startup path is not yet connected: no authoritative production world seed/catalog creation source is present, and fixture values are not used as a runtime fallback. GDScript fixtures were updated/read back but NOT RUN; Godot 4.8 parser/import/runtime NOT RUN.


## Generic event transport and snapshot schema v2 — 2026-12-24

Added `P2WorldEventQueue` in GDScript and a matching engine-independent Python reference. The queue validates the generic envelope and simulation-time bounds, makes identical event submissions idempotent, rejects conflicting event-ID reuse, returns deterministic due batches ordered by event ID, tracks dispatch attempts, exposes pending redelivery until an inbox receipt exists, and requires that receipt before terminal resolution. Cancellation is limited to pre-dispatch events; unsupported records can be quarantined and retained.

The consumer adapter must call `record_inbox_receipt` only after atomically committing its domain effect and durable receipt. The generic queue does not implement P3/P4 domain effects or claim exactly-once delivery. Inbox/outbox physical durability, retention and compaction remain open under DB-09/DB-14.

The aggregate world snapshot is now schema v2 and includes the canonical event-queue snapshot. Schema-v1 world snapshots are integrity-verified before migration and receive an explicit empty event queue; legacy macro-v1 descriptor hash migration remains integrity-first. Python and GDScript source/test fixtures have been added and read back. They have NOT RUN; Godot 4.8 parser/import/runtime and physical disk durability remain NOT RUN.


## Event and aggregate snapshot envelope evolution — 2026-12-24

The aggregate world snapshot now uses schema v3. Schema v1 migrates to v3 with empty event and region-aggregate collections; schema v2 preserves its event queue and initializes an empty region-aggregate registry. The original snapshot integrity hash is verified before either migration. Schema v3 includes canonical event queue and opaque P3/P4 region aggregate records alongside macro, chunk and entity state.

This versioning change does not select a physical file layout or journal. The store remains an in-memory reference; platform durability and multi-record atomic commit remain open.


## Scene runtime bridge checkpoint — 2026-12-24

Added `P2ChunkSceneRuntime` to connect the existing persistence store, tokenized lifecycle state machine, descriptor validation, explicit-input materializer and caller-provided in-tree `Node3D` parent. Activation is one caller-triggered chunk at a time and performs data load → validation → materialization → persistent-delta state → SceneTree publication → ACTIVE. Clean unload validates/captures the already committed sparse delta, then follows QUIESCING → CAPTURING_DELTA → SAVING → persistence unload → UNLOADED. Uncommitted dirty chunks are refused and remain active.

This bridge does not choose chunk dimensions, load radii, object budgets, worker threading, catalog assets, road dimensions or navigation policy; those remain explicit inputs or open decisions. The caller must invoke SceneTree publication on the main thread. Regression fixtures are authored/read back but NOT RUN; Godot 4.8 parser/runtime, Navigation connectivity, seam rendering and performance remain NOT RUN.


## Persistent-delta SceneTree handoff — 2026-12-24

The chunk runtime bridge now attaches the validated effective sparse-delta state to the materialized chunk root before SceneTree publication: committed mutation records, chunk-local entity records, tombstones and delta revision are retained as root metadata. This closes the prior gap where activation restored the delta in the persistence layer but exposed only its revision to the scene. The metadata is a generic handoff contract; P2 does not instantiate domain-specific entity nodes or interpret owner-defined mutation payloads without their owning adapters. GDScript regression fixtures now assert all three collections survive activation. Fixtures are authored/read back but NOT RUN; Godot parser/runtime and domain-specific visual application remain NOT RUN.


## Descriptor geometry semantic validation hardening — 2026-12-24

A source audit found that a descriptor with a recomputed valid integrity hash could still carry road geometry outside its owning chunk, and seam connector positions were only checked for array length. Both GDScript and Python validators now require finite 2D road endpoints within the chunk's closed geometric bounds (shared boundaries are permitted), a non-empty road class, and finite seam positions lying on an actual chunk boundary and within that chunk. This complements integrity hashing with semantic ownership checks; it does not change the half-open ownership rule for positive-length road pieces or approve physical chunk dimensions.

Regression fixtures rehash deliberately invalid road geometry before validation, proving that rejection is semantic rather than merely a stale-hash failure. Fixtures are authored/read back but NOT RUN; Python suite, GDScript suite and Godot parser/runtime remain NOT RUN.


## Stored descriptor-to-macro provenance verification — 2026-12-24

World snapshot restore previously verified each stored chunk descriptor integrity hash and macro-hash label, but did not prove that its contents were actually generated from the stored macro model. A descriptor could be edited (for example, by adding an unrelated district reference), rehashed, and accepted as long as the enclosing snapshot integrity hash was also recomputed.

For current macro schema v2, restore now regenerates each descriptor from the verified stored macro model using the descriptor key and explicit dimensions, then compares the complete canonical descriptor before accepting it. Legacy macro v1 migration remains on its existing compatibility path and is not regenerated under v2 rules. Python reference and GDScript implementation are aligned. Regression fixtures rehash both the descriptor and enclosing snapshot after injecting a forged district reference, and require restore to reject with STORED_CHUNK_DESCRIPTOR_MACRO_MISMATCH.

This is a semantic provenance check, not a signature or defense against a party able to replace both the macro and all world data. Tests are authored/readback only; Python and Godot test suites remain NOT RUN.


## Deterministic streaming planner — 2026-12-24

Added P2ChunkStreamingPlanner and a Python reference. It applies the selected DB-11 asymmetric enter/release hysteresis, always retains the player-occupied chunk, ranks loads deterministically by safety/player occupancy, movement direction, route relevance, distance and signed ChunkKey, and orders unloads deterministically. Unload candidates are blocked by dirty state, authoritative ownership, in-flight save/capture or an invalid lifecycle token. Per-pass load/unload quotas and all radii are explicit inputs; the planner does not execute SceneTree operations or invent budgets. Python and GDScript conformance fixtures are authored/readback only and NOT RUN.


## Seeded district-content chunk projection and materialization — 2026-12-24

P2ChunkWorld.project_district_placements now validates each canonical P2DistrictComposer composition and assigns each placement to exactly one chunk using the existing half-open world-global X/Z ownership rule. P2ChunkMaterializer accepts the canonical compositions, revalidates their hashes, projects only the owning placements, preflights exact archetype PackedScenes and stable IDs, then instantiates Node3D content with placement/site/district metadata. P2ChunkSceneRuntime.activate_chunk carries the same composition input through the existing lifecycle barrier. Python projection fixtures and GDScript projection/materialization/runtime fixtures are authored/readback only and NOT RUN.


## Snapshot schema v5 — authored district-region catalog

P2WorldPersistence snapshot schema v4 now carries the exact versioned district-region catalog alongside the stored macro snapshot. The catalog's canonical hash, content-catalog version and exact district coverage are validated before snapshot publication and again through P2WorldSession restore. Schema v1/v2/v3 snapshots migrate in memory with an empty optional region catalog; no legacy snapshot is rewritten until the normal SaveManager save boundary. The six-district authored sample catalog v2 supplies six non-overlapping authored region polygons and explicit frontage spacing/offset/output budget. Tests are authored/readback only and NOT RUN.


## P2-C/P2-D local street, parcel and scene bridge — 2026-12-24

The six-family authored region catalog now includes explicit frontage spacing, road half-width, setback, parcel frontage/depth, local-street spacing/length/width and bounded generation budgets. P2DistrictSiteGenerator creates geometry-derived frontage sites, rejects parcels outside their district or overlapping another parcel/local-street corridor, and preserves parcel polygons in deterministic placements. P2DistrictLocalStreetGenerator creates connected perpendicular local-street spurs from macro road edges, clips each corridor to its authored district region, and rejects overlapping street corridors. The generated local-street set and region catalog identity are included in the canonical site-generation hash.

P2DistrictWorldComposer validates the complete site-generation envelope and emits a canonical world composition containing district placements and local streets. P2ChunkWorld clips local street centerlines into chunk bounds; P2ChunkMaterializer creates the local-street meshes and stable placement nodes; P2ChunkSceneRuntime validates and caches the full district-content derivation before activating chunks. Python/GDScript conformance fixtures are authored/readback only and NOT RUN.


## Record manifest v5

World snapshots now carry a sorted per-record SHA-256 manifest and manifest root. The inventory covers chunk descriptors/deltas, entity records, event queue, region aggregates, macro snapshot, authored region catalog and opaque optional records. Chunk runtime validation is cached per complete district-content hash so the expensive site/local-street derivation check runs once per runtime content version, not on every chunk activation.


The selected initial materialization policy rejects any chunk whose combined macro-road, landmark, district-placement and clipped local-street scene-node count exceeds 128. Streaming activates at most two chunks and releases at most two chunks per pass, with a hard cap of 24 active chunks. These are deterministic workload limits, not measured frame-time guarantees.


## District surface materialization — 2026-12-24

Authored district polygons are clipped against each chunk's closed geometric bounds using deterministic Sutherland–Hodgman clipping, deduplicated, area-checked and sorted by district ID. The materializer triangulates each clipped polygon into a placeholder family-colored mesh. Surfaces are below roads/buildings in the chunk scene, and each surface counts toward the 128-node materialization cap. The Python reference and geometry fixtures cover clipping, stable area and invalid non-finite polygons.


## Streaming planner typed-key parity hardening — 2026-12-24

A source audit found that the GDScript planner accepted route/safety priority keys as string identities while the Python reference accepted typed ChunkKey values. This made equivalent callers produce different validation behavior and allowed malformed priority entries to be silently ignored in GDScript. Both implementations now require typed chunk-key records for candidate, route-relevance and safety-priority collections; malformed entries fail closed with collection-specific diagnostics. Python candidate type validation now precedes set construction so malformed unhashable entries cannot escape as an incidental TypeError. Regression fixtures cover malformed candidate/route/safety keys and the GDScript fixture now uses the same typed-key contract. Changes are source-reviewed and readback-verified; Python/GDScript/Godot test execution remains NOT RUN.


The same audit also reconciled the load-priority calculation: movement direction is now compared against the normalized vector from the player to each candidate chunk center in both references, while route relevance remains the next tie-break before distance. GDScript sort comparisons use strict numeric ordering rather than approximate equality, avoiding a non-transitive comparator around near-equal scores. New paired fixtures assert route relevance wins over distance when movement-direction scores are equal. These are source-level parity corrections; fixtures remain NOT RUN.


## Streaming quiescence barrier integration — 2026-12-24

The main-scene bootstrap now skips chunk streaming while WorldSessionCoordinator is outside ACTIVE lifecycle. This prevents unload/activation SceneTree work from racing a snapshot capture or staged restore; the presentation-only time adapter continues independently. This enforces the existing save/capture safety gate at the production call site instead of passing false in-flight flags to the pure planner. Source readback verified; Godot lifecycle execution remains NOT RUN.


## Player activation readiness gate — 2026-12-24

P2StartupBootstrap publishes world_runtime_ready only after a successful initial chunk streaming/materialization pass. A later failed streaming pass clears readiness; a successful retry restores it. PlayerController holds physics movement/input while the P2 runtime is not ready, in addition to the existing WorldSessionCoordinator lifecycle gate. This prevents partial or failed chunk activation from presenting a playable-but-incomplete world. This is a source-level activation guard; runtime recovery behavior remains NOT RUN.


## P2-D source-baseline reconciliation — 2026-12-24

The earlier runtime-bridge checkpoint's open startup/numeric-budget note is superseded for source integration: main-scene startup/restore handshake, runtime readiness gating, 40×40 chunk dimensions, 60/80-unit enter/release radii, 24-active-chunk cap, 128-node materialization cap and two-load/two-unload per-pass limits are now selected and wired through P2ChunkScalePolicy. These are first-playable engineering baselines, not measured performance winners. Godot SceneTree/Navigation and target-device performance acceptance remain pending.


The readiness gate is owned by WorldSessionCoordinator and is included in the captured world-persistence restore checkpoint, so a failed staged restore cannot accidentally mark a prior or candidate runtime ready. SimulationClock checks the coordinator flag before advancing; P2 runtime failure therefore freezes authoritative fixed-step progression as well as player physics until a successful streaming pass reopens the gate.


## Source-baseline disposition — 2026-12-24

The previous introductory statement that physical dimensions remain OPEN is superseded. The selected source baseline is 40×40 world units, 60/80-unit enter/release hysteresis, a 24-active-chunk cap, a 128-node materialization cap, and at most two loads/two unloads per streaming pass. These values are selected engineering limits only; they are not measured performance guarantees or final city-scale/product decisions. The normative implementation is wired through `P2ChunkScalePolicy`; runtime calibration remains pending.
