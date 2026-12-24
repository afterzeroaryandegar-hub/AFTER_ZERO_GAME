# AFTER ZERO — P2 Generic Transaction Implementation Contract

**Status:** DRAFT — Option A placement approved; record-deletion policy awaiting product-owner decision  
**Date:** 2026-12-24  
**Target branch:** `work/p2-b-catalog-integration`  
**Authority:** User approval of Option A on 2026-12-24; DEC-065; DEC-095; current P2 source contracts  
**Related documents:** `docs/P2_P3_TRANSACTION_API_PROPOSAL.md`, `docs/AZ_START_004_P2_P3_INTERFACE_GAP_MATRIX.md`

## 1. Scope and authorization

The product owner approved **Option A: extend the existing `P2WorldPersistence`**. The implementation must not introduce a second transaction coordinator, entity registry, event queue, aggregate store, save manager or simulation clock.

This contract defines the smallest P2-owned generic persistence capability needed by future domain consumers. P2 validates storage identity, envelope shape, revisions, canonical serialization and transaction integrity. Domain-specific payload meaning remains with the owning domain.

This authorization does **not** authorize:
- SaveManager v7 zombie migration or selection of its unmatched-record policy;
- P3 gameplay, zombie AI, numerical tuning or P3 domain reducers;
- changes to approved encounter, bite, Health, infection, safe-close or simulation-clock behavior;
- a SaveManager/world snapshot schema bump unless source evidence proves it is unavoidable and the product owner separately approves it.

## 2. Existing ownership to preserve

`P2WorldPersistence` remains the sole owner of:
- `entity_registry` and its derived `entity_spatial_index`;
- `optional_records`;
- `event_queue`;
- `region_aggregate_store`;
- `snapshot_revision` and the canonical world snapshot.

The current entity API supports registration and position/revision movement, not generic domain-payload updates. The optional-record collection is included in snapshot/restore and validated, but does not expose staged CRUD. Existing aggregate/event methods stage aggregate and event-queue copies, but do not cover entities and optional records in one transaction.

No new public mutable store or second authority is permitted.

## 3. Generic record contracts

### 3.1 Entity domain payload

An entity update targets an existing canonical entity by:
- expected world ID;
- stable entity ID;
- expected entity `state_revision`;
- a versioned opaque payload envelope.

The envelope's minimum generic fields are:
- non-empty `namespace`;
- positive `schema_version`;
- dictionary `data`.

P2 must not inspect or interpret `data`. P2 validates that it is canonical-serializable, then stages the updated entity record and rebuilds/validates the spatial index using the existing world/chunk geometry inputs. The entity state revision advances exactly once for an accepted mutation. Identity, type, position and owner-chunk fields remain unchanged by a payload-only update.

The first implementation supports one payload envelope per entity unless the current P2/P3 consumer contract demonstrates a concrete need for multiple namespaces. Do not build a plugin registry or generalized schema framework.

### 3.2 Optional/group records

The generic stored record contains:
- world ID;
- domain namespace;
- stable record ID;
- record type ID;
- positive schema version;
- nonnegative revision;
- dictionary payload.

P2 owns record identity, revision CAS, canonical ordering, snapshot inclusion and transaction mechanics. It does not interpret group membership or other domain semantics.

Create requires absence of the stable identity and starts at revision 1. Update requires an exact expected revision and advances by one. Delete behavior is intentionally left to the product-owner choice in Section 8; implementation must not begin optional-record deletion until that choice is approved.

### 3.3 Transaction request

The public entry point belongs on `P2WorldPersistence`. Its request is a dictionary contract containing:
- expected world ID and expected `snapshot_revision`;
- stable transaction/idempotency ID;
- zero or more entity payload create/update operations (initial implementation only updates existing entities; entity creation remains the existing `register_entity` responsibility);
- zero or more optional-record create/update operations;
- zero or more aggregate mutations;
- zero or more outbox event additions;
- zero or more inbox receipt + event-resolution operations.

Duplicate targets within one request are rejected. Unknown fields, invalid types, invalid identities, stale revisions, unsupported schema versions and noncanonical payloads fail closed with stable typed error codes. Exact method and field names must follow current GDScript conventions and be finalized in the implementation diff; do not expose mutable internal dictionaries.

## 4. Transaction algorithm and publication guarantee

1. Validate request shape, world identity, transaction ID, expected world snapshot revision and duplicate targets.
2. Take canonical snapshots of all participating stores.
3. Restore candidate entity/aggregate/event participants from those snapshots and deep-copy optional records.
4. Apply all operations to candidate participants only, enforcing each participant's existing validation and expected-revision rules.
5. Rebuild and validate the candidate spatial index after entity changes.
6. Validate the complete candidate optional-record map, aggregate snapshot, event-queue snapshot, world scoping and canonical serialization.
7. Compute a deterministic receipt from transaction ID, resulting snapshot revision and canonical participant result hashes.
8. Publish the already-validated candidate references synchronously in one method, then increment `snapshot_revision` exactly once.
9. On any failure before publication, discard candidates and leave all live participant references and `snapshot_revision` unchanged.

The implementation must not compose the transaction by calling existing live-mutating public methods sequentially. The publication section must contain only the final reference swaps and revision increment; no callbacks, signals, parsing, validation or fallible work may occur after the first live reference is replaced.

A production rollback subsystem is not to be added speculatively. Tests should inject failures at each prepare/validation boundary and prove no partial live mutation. If source inspection shows a real fallible operation is unavoidable during publication, stop and document the evidence before expanding the design.

## 5. Idempotency and deterministic behavior

- Transaction IDs are non-empty stable strings.
- Repeating an already committed transaction ID with identical canonical request content returns the original deterministic receipt without mutating state or incrementing revision.
- Reusing a transaction ID with different canonical request content returns a transaction-ID conflict.
- Transaction receipts are deterministic for the same initial state and request.
- Event scheduling continues to use the existing event queue's duplicate/content-conflict semantics.
- Inbox receipt creation and event resolution remain in the same candidate queue participant as their associated domain mutations.
- No wall-clock time, random values, iteration-order dependence or domain-specific interpretation may enter transaction results.

The storage location/retention strategy for transaction receipts must be minimal and snapshot-compatible. Do not add a separate persistent ledger service.

## 6. Revision and snapshot rules

- A successful non-empty composite transaction increments world `snapshot_revision` once, regardless of participant count.
- A failed transaction, exact idempotent replay or empty/no-op request does not increment it.
- Every changed entity/optional/aggregate record advances its own revision exactly once under expected-revision CAS.
- Existing direct APIs retain their current behavior unless a focused compatibility change is strictly required and covered by regression tests.
- Preserve current world snapshot schema v5 and record manifest schema v2 if the new envelopes are backward-compatible within the existing optional-record/entity validation contract. If a schema bump is demonstrably necessary, stop before implementing it and request approval with migration impact.

## 7. Required acceptance fixtures

### Request and concurrency guards
- wrong world, stale world snapshot revision, empty/invalid transaction ID;
- duplicate entity/optional/aggregate/event targets;
- stale entity, optional-record and aggregate revisions;
- invalid envelope types, missing fields, unsupported versions and noncanonical/non-finite values;
- exact replay returns identical receipt without revision change;
- same transaction ID with changed request returns conflict.

### Entity and spatial-index behavior
- valid opaque payload update increments entity revision once;
- identity, position, owner chunk and entity type remain unchanged;
- unknown entity and wrong world fail without mutation;
- spatial index equals a fresh rebuild after commit;
- invalid candidate never changes live registry or index.

### Optional records
- create and update with revision CAS;
- duplicate create, unknown update and stale update fail closed;
- chosen deletion semantics have tests for deletion, stale replay, snapshot/restore and ID reuse.

### Composite atomicity
- success spanning entity, optional record, aggregate and event queue;
- receipt + resolution committed with associated entity mutation;
- injected failure at each participant preparation/validation boundary leaves every live participant and world revision unchanged;
- no partially visible participant state;
- snapshot immediately after commit round-trips to the same canonical state;
- restart/restore preserves idempotent replay behavior.

### Compatibility and regression
- existing entity registration/movement tests remain unchanged and pass;
- existing aggregate/event transaction fixtures remain unchanged and pass;
- snapshot v5 / manifest v2 compatibility fixtures remain valid;
- Python reference parity and GDScript parity use identical canonical fixtures where a Python reference exists;
- Godot 4.8 parser/import and SceneTree fixtures run against the exact implementation commit before runtime acceptance is claimed.

Authored fixtures are not passing tests. Every executed result must record exact commit SHA, command, tool version and raw outcome. If the required Godot 4.8 environment is unavailable, the gate remains NOT RUN / NOT VERIFIED.

## 8. Product-owner decision required before optional-record deletion code

Two valid policies remain:

**A — Hard delete with revision-guarded absence**
- Delete removes the record from `optional_records` after exact expected-revision validation.
- Subsequent updates fail as not-found; recreation is a new create at revision 1.
- Smallest storage and snapshot footprint.
- A stale replay cannot update a missing record, but a later create using the same stable ID can reuse it.

**B — Versioned tombstone (recommended)**
- Delete changes the record to a tombstone with an incremented revision; identity remains reserved.
- Repeated delete/replay is deterministic and stale creates cannot silently resurrect the same stable ID.
- Snapshot and restore preserve deletion state.
- Costs additional persisted records and requires a later explicit compaction/retention policy; compaction is not part of this implementation.

Recommendation: **B — versioned tombstone**, because stable group/domain IDs and event redelivery make prevention of stale resurrection more valuable than the small snapshot-space saving. This is a recommendation, not an approved decision.

## 9. Explicitly deferred decisions

SaveManager v7 unmatched-zombie migration remains unresolved between fail-closed and quarantine. This P2 transaction API can be implemented and validated without choosing or implementing that migration policy. No zombie migration code may be added under this contract.

## 10. Review gates

Before code:
- product owner confirms Section 8 deletion policy;
- implementation signatures and error-code names are checked against the current source;
- no schema bump or gameplay scope is introduced.

Before commit:
- minimal-diff review;
- independent code review for atomicity, revision handling, replay and snapshot integrity;
- static source checks and all feasible Python tests;
- exact Godot 4.8 parser/SceneTree tests where environment permits;
- GitHub read-back of every changed file.

**Specialist review guides consulted:** Agency Agents Software Architect, Minimal Change Engineer, Code Reviewer, Database Reliability Engineer, Technical Writer, Senior Project Manager and Game Designer. These are role-specific review guides applied by the project coordinator, not autonomous workers. The browser-oriented Test Automation Engineer profile was reviewed but not treated as a Godot testing specialist.
