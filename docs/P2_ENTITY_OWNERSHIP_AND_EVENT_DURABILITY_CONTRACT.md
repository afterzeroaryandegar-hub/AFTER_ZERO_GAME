# AFTER ZERO — Persistent Entity Ownership and Event Durability Contract

**Status:** P2 entity ownership and event durability source implementation is integrated; Godot/runtime and performance acceptance remain pending. Earlier contract decisions remain normative; current source reconciliation is recorded at the end.  
**Scope:** Persistent dynamic entity identity/ownership, spatial indexing, cross-chunk movement, durable event dispatch and consumer receipts.  
**Dependencies:** P2 World Data Contract, World Event Envelope, Restore Coordinator Contract, Version Compatibility Policy.

## 1. Normative ownership decision

**Decision:** Persistent dynamic entities are owned by a world-level authoritative entity registry. Chunks are spatial partitions and maintain derived spatial indexes/references; they do not own the canonical mutable state of a moving entity.

This is the selected logical ownership model for DB-08. It avoids transferring canonical entity records between chunk save files whenever an entity crosses a boundary and removes chunk load order from entity authority.

The physical storage placement of the registry remains part of DB-09 and is not selected here. The registry may later be stored in a world snapshot, partitioned records, or a journal-backed hybrid without changing this ownership contract.

## 2. Identity and authoritative record

Every persistent entity has one stable `entity_id` within `world_id`. Identity must not depend on current chunk, scene path, Node instance ID, memory address, frame, load order, or worker scheduling.

Canonical record fields:

| Field | Requirement |
|---|---|
| `world_id` | Required world namespace |
| `entity_id` | Required stable unique ID |
| `entity_type_id` | Required stable domain type |
| `entity_schema_version` | Required payload schema version |
| `state_revision` | Monotonic revision for committed canonical state |
| `lifecycle_state` | Explicit alive/despawned/archived state; absence is not an implicit deletion |
| `origin_key` | Optional immutable generation/spawn provenance |
| `position` | Canonical world-space position/transform data |
| `owner_region_key` | Optional macro-level authoritative region assignment where domain rules require it |
| `payload` | Versioned data-only domain state |

The entity registry is the sole authority for canonical dynamic entity state. Scene Nodes, chunk-local indexes, navigation registrations, render instances and nearby simulation caches are derived runtime projections.

## 3. Chunk spatial index

Each loaded or persisted chunk may contain a spatial index of entity references:

- `entity_id`;
- observed `state_revision`;
- coarse spatial cell/bounds entry;
- optional local query metadata explicitly marked derived.

A chunk index entry is not a second canonical entity record. It may be rebuilt from the registry and is invalid if its observed revision is stale. Duplicate index references are tolerated only as detectable derived-index corruption; duplicate canonical records are forbidden.

Chunk unload removes runtime projections and releases resources; it does not delete or transfer canonical entity ownership. An entity may exist in the registry while no chunk containing it is loaded.

## 4. Cross-chunk movement transaction

Movement across a chunk boundary is a single logical entity-state commit:

1. Validate the entity's current `state_revision` and expected prior position.
2. Compute the new canonical position and destination spatial keys.
3. Produce the next canonical entity record with `state_revision + 1`.
4. Update the entity registry record and the affected spatial-index revision entries in one coordinator snapshot transaction.
5. Publish the new runtime projection only after commit.

The old and new chunk indexes are derived projections. They must never be treated as independently authoritative writes. If the process crashes before the transaction commits, reload uses the prior canonical record. If it crashes after commit, reload reconstructs the new position and indexes. There is no state in which two chunks both own canonical copies.

For high-frequency movement, the physical implementation may batch position commits at a deterministic simulation boundary. The batching interval, write amplification and memory budget are performance decisions under DB-09/DB-11; they may not weaken the single-authority and snapshot-consistency invariants.

## 5. Spawn, despawn and deletion semantics

- Spawn creates one canonical registry record with a stable ID and initial revision.
- Despawn is an explicit lifecycle transition committed through the coordinator; it removes derived spatial indexes after commit.
- Permanent deletion/compaction is a separate retention policy and must not be inferred from chunk unload, missing index entry, or entity inactivity.
- Repeated spawn/despawn commands must be idempotent under a stable operation/event ID.
- Unknown required entity types or unsupported entity schema versions block safe activation; they are never silently dropped or replaced with defaults.

## 6. Entity registry and restore

The registry is a required restore participant under the WorldSessionCoordinator.

- Validate uniqueness of `(world_id, entity_id)`, schema compatibility, state revisions, lifecycle state and domain references before live mutation.
- Prepare the complete candidate registry in isolation.
- Rebuild or stage chunk spatial indexes from candidate canonical positions.
- Validate that each derived index reference resolves to exactly one canonical entity record and carries a compatible revision.
- Commit registry and derived-index generation as one activation unit while simulation, input and event dispatch remain blocked.
- A failed prepare/commit cannot publish a partially rebuilt index or a partially restored registry.

## 7. Event durability decision boundary

P2 retains the generic event envelope and at-least-once delivery model. This document fixes the logical durability rules, not the physical file/journal layout.

### 7.1 Producer outbox

When a domain mutation must emit an event, the mutation and its outbox record are one logical commit in the same coordinator snapshot boundary. A producer may not commit a domain change and then rely on an unrecorded in-memory callback to create the corresponding durable event.

Outbox identity is stable and unique within the world. Repeated submission of the same event ID with identical immutable content is idempotent. Reuse of an event ID with different immutable content is a hard identity conflict.

### 7.2 Consumer inbox

The consumer's domain consequence and durable inbox receipt keyed by `(consumer_id, event_id)` must commit atomically at the domain boundary. A receipt records the terminal outcome and stable `resolution_id`.

- If a matching receipt already exists, return the recorded outcome without repeating the consequence.
- If no receipt exists, apply the domain mutation and receipt as one commit.
- A typed rejection may be durably recorded only when the domain contract defines it as terminal and replay-safe.
- A crash before commit permits redelivery; a crash after commit returns the prior receipt.
- P2 marks the envelope resolved only after the durable consumer acknowledgement is available.

Transport remains at-least-once. Exactly-once delivery is not claimed; idempotent effects arise from the atomic inbox/domain commit.

### 7.3 Ordering and causal links

Events are ordered by authoritative `due_at_sim_usec`, then stable `event_id` tie-break. Causation/correlation IDs are preserved through producer and consumer records. Domain conflict resolution remains with the owning P3/P4 adapter; P2 does not invent gameplay priority.

## 8. Snapshot consistency

A coherent world snapshot includes, at minimum:

- canonical entity registry records and registry revision;
- manifest revision and macro/world identity;
- chunk spatial-index revision metadata or enough information to rebuild it;
- producer outbox records not yet acknowledged;
- scheduler state and pending event envelopes;
- consumer inbox receipts required for duplicate protection;
- terminal event resolution metadata needed for replay safety;
- the authoritative simulation timestamp.

All records belong to one coordinator snapshot boundary. A snapshot with mismatched entity/index revisions, missing required outbox/inbox data, or unresolved cross-references is rejected before activation.

## 9. Required fixtures

| Fixture | Assertion |
|---|---|
| EO-001 | One entity ID resolves to exactly one canonical registry record per world. |
| EO-002 | Entity identity is stable across chunk unload/reload and different load orders. |
| EO-003 | Crossing a chunk boundary updates canonical position/revision once; no canonical duplicate is created. |
| EO-004 | Crash before movement commit restores prior state; crash after commit restores new state. |
| EO-005 | Stale spatial-index revision is detected and rebuilt from registry authority. |
| EO-006 | Chunk unload cannot delete canonical entities. |
| EO-007 | Explicit despawn is durable and idempotent. |
| EO-008 | Unknown required entity type/schema blocks activation without data loss. |
| EO-009 | Producer mutation and outbox event are committed together or neither is published. |
| EO-010 | Duplicate identical event submission does not create multiple outbox records. |
| EO-011 | Reuse of an event ID with different immutable content is rejected. |
| EO-012 | Consumer domain mutation and inbox receipt commit atomically. |
| EO-013 | Redelivery after a pre-commit crash applies the consequence once. |
| EO-014 | Redelivery after a post-commit crash returns the prior receipt and does not repeat the consequence. |
| EO-015 | Snapshot rejects mismatched entity/index revisions and incomplete inbox/outbox state. |
| EO-016 | Save/restore round-trip preserves entity revisions, pending events and receipts. |

## 10. Decision register impact

- **DB-08:** CLOSED at logical architecture level — world-level entity registry is canonical; chunks are spatial indexes only. Implementation and performance acceptance remain open.
- **DB-14:** Logical producer outbox/consumer inbox atomicity is specified. Physical persistence choice (snapshot, journal, hybrid), compaction, write amplification and crash-recovery measurements remain OPEN.
- **DB-03:** Stable entity identity remains governed by the deterministic identity contract; ID algorithm/encoding decisions remain open where they depend on DB-01/DB-02.
- **DB-09/DB-11:** Physical registry layout, movement batching, persistence frequency and memory/performance budgets remain open for prototype evidence.

## 11. Non-goals

This contract does not define P3 zombie/ecology behavior, P4 community simulation, entity AI, combat, encounter selection, authored entity catalogs, final chunk dimensions, physical persistence files, or a Godot runtime implementation.


## Entity registry reference implementation checkpoint — 2026-12-24

The P2-D Python reference now validates world-scoped canonical entity records, derives chunk spatial indexes with observed state revisions, and prepares cross-chunk movement on an isolated candidate copy with expected-revision checking and one revision increment. The GDScript counterpart exists in scripts/p2_chunk_world.gd. These are source/reference implementations only; coordinator integration, durable physical registry storage, crash-point behavior and runtime execution remain open. No entity-registry test suite was executed in this checkpoint.


### World-level entity snapshot implementation — 2026-12-24

P2WorldPersistence now includes the canonical world-level entity registry in the aggregate world snapshot and deliberately omits derived chunk spatial indexes. Restore validates entity identity/schema/revision/position and leaves the index empty until the caller supplies the approved chunk dimensions and requests a rebuild. Cross-chunk moves increment the entity revision once and are persisted in the next world snapshot. This is reference implementation only; disk durability, event inbox/outbox integration and crash recovery remain open.


## Current source implementation reconciliation — 2026-12-24

- `P2ChunkWorld` owns the canonical world-level entity registry and derives chunk spatial indexes; chunk load/unload does not transfer canonical entity ownership.
- `P2WorldEventQueue` provides versioned durable event envelopes, deterministic ordering, deduplication, quarantine and inbox receipts. Region aggregate updates and consumer receipt/event acknowledgement are staged and published through a single validated transaction in `P2WorldPersistence`.
- World snapshots persist the entity registry, event queue, region aggregates, chunk descriptors/deltas and exact macro/catalog provenance under schema v5 with per-record integrity and a canonical manifest.
- The physical storage decision is the single canonical P2 world snapshot embedded in the atomic SaveManager v7 artifact. No journal or independent chunk-file store is implemented or claimed.
- Source-level regression coverage is present in Python and Godot fixtures. Latest-head Python execution and all Godot runtime/fault-injection acceptance remain pending; performance/write-amplification measurements remain a later Godot/target-device gate.
