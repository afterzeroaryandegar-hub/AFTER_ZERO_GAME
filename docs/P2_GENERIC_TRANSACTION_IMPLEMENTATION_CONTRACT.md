# AFTER ZERO — P2 Generic Transaction Implementation Contract

**Status:** APPROVED; IMPLEMENTATION IN PROGRESS — Option A placement and versioned-tombstone deletion policy approved by product owner on 2026-12-24  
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

Create requires absence of the stable identity and starts at revision 1. Update requires an exact expected revision and advances by one. Delete uses the approved versioned-tombstone policy: retain the stable identity, set `is_deleted: true`, and increment the record revision exactly once. Tombstones remain in snapshots/manifests and cannot be updated or recreated under the same ID. Repeated deletion with the original expected revision is a stale-revision failure; exact transaction replay is handled by transaction idempotency.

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


### 3.4 Initial public request shape

The first GDScript API is `commit_composite_transaction(request: Dictionary)`. The request requires exactly these top-level keys; unknown or missing keys fail closed:

- `world_id`, `transaction_id`, `expected_snapshot_revision`, `chunk_width`, `chunk_depth`;
- `entity_updates`: `{entity_id, expected_revision, payload_envelope}` entries;
- `optional_record_operations`: `create` entries `{operation, record}`, `update` entries `{operation, domain_namespace, record_id, expected_revision, payload}`, or `delete` entries `{operation, domain_namespace, record_id, expected_revision}`;
- `aggregate_updates`: `{record, expected_revision}` entries;
- `outbox_events`: complete event envelopes accepted by `P2WorldEventQueue`;
- `inbox_resolutions`: `{consumer_id, event_id, resolution_id, result_hash}` entries.

The entity spatial index is rebuilt with the request's positive finite chunk dimensions when entity payloads change. Empty requests fail with `EMPTY_TRANSACTION`; no receipt or world revision is written for an empty request.

Idempotency receipts are stored as ordinary manifest-covered optional records under the reserved P2 namespace `p2.transaction_receipts`, keyed by transaction ID. Public optional-record create/update/delete operations cannot write into this namespace. Each receipt records the canonical request hash, committed snapshot revision and resulting participant-state hash. This reuses the existing v5/v2 snapshot and manifest instead of introducing a new persistent store or schema version.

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
- delete produces a versioned tombstone and increments revision exactly once;
- tombstones survive snapshot/restore and remain reserved against ID reuse;
- stale delete/update and attempted recreation of a tombstoned ID fail closed.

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

## 8. Approved optional-record deletion policy — versioned tombstone

The product owner explicitly approved **B — versioned tombstone** on 2026-12-24.

- Delete validates the exact expected record revision, preserves the record's world/domain/stable identity and type/schema metadata, sets `is_deleted: true`, and increments `revision` exactly once.
- The tombstone remains in `optional_records`, canonical snapshots and record manifests. It is not physically removed by this implementation.
- Update against a tombstone fails with a stable `OPTIONAL_RECORD_DELETED` error. Create using the same stable identity fails with `OPTIONAL_RECORD_ID_RESERVED`; a tombstoned identity is never silently reused.
- A second delete using an old revision fails with `OPTIONAL_RECORD_REVISION_CONFLICT`. A transaction replay with the same transaction ID and identical canonical request returns its original receipt without another revision increment.
- Tombstone state must round-trip through snapshot/restore without a snapshot schema bump; if current validation or manifest behavior requires a schema bump, stop and request separate approval.
- Tombstone compaction/retention is explicitly deferred. No compaction, purge, or identity-reuse mechanism may be introduced in this implementation.

Rationale: stable group/domain IDs and event redelivery make prevention of stale resurrection more valuable than the small snapshot-space saving.

## 9. Explicitly deferred decisions

SaveManager v7 unmatched-zombie migration remains unresolved between fail-closed and quarantine. This P2 transaction API can be implemented and validated without choosing or implementing that migration policy. No zombie migration code may be added under this contract.

## 10. Review gates

Before code:
- product owner has approved the Section 8 versioned-tombstone deletion policy;
- implementation signatures and error-code names are checked against the current source;
- no schema bump or gameplay scope is introduced.

Before commit:
- minimal-diff review;
- independent code review for atomicity, revision handling, replay and snapshot integrity;
- static source checks and all feasible Python tests;
- exact Godot 4.8 parser/SceneTree tests where environment permits;
- GitHub read-back of every changed file.

**Specialist review guides consulted:** Agency Agents Software Architect, Minimal Change Engineer, Code Reviewer, Database Reliability Engineer, Technical Writer, Senior Project Manager and Game Designer. These are role-specific review guides applied by the project coordinator, not autonomous workers. The browser-oriented Test Automation Engineer profile was reviewed but not treated as a Godot testing specialist.

## 11. Implementation progress — 2026-12-24

**Completed in the first implementation slice:**
- Added update_entity_domain_payload to P2WorldPersistence; it uses expected entity revision, validates the opaque envelope, stages a candidate registry/index and preserves entity identity/type/position/owner data.
- Added create_optional_record, update_optional_record, delete_optional_record and get_optional_record; create/update/delete use candidate-map publication and advance the world snapshot revision only after validation.
- Implemented approved versioned tombstones with reserved stable identity, revision increment and snapshot/restore persistence using the existing snapshot v5 / manifest v2 envelope.
- Added GDScript acceptance cases for payload revision/preservation, stale updates, optional-record CAS, tombstone deletion, identity reservation and snapshot/restore.

**Composite implementation authored in the current P2 source (runtime acceptance remains NOT VERIFIED):**
- Added `commit_composite_transaction(request)` to the existing `P2WorldPersistence`; no coordinator or parallel store was introduced.
- The method stages entity registry/spatial index, optional records, aggregate store and event queue candidates; applies entity payload CAS, optional create/update/tombstone operations, aggregate CAS, outbox scheduling and inbox receipt + event resolution before publication.
- Added deterministic request hashing and replay receipts in the reserved, manifest-covered `p2.transaction_receipts` optional-record namespace. Exact replay returns the stored receipt without a world revision change; changed content under the same ID conflicts.
- Successful non-empty commits publish candidate references synchronously and increment `snapshot_revision` once. Prepare/validation failure returns before publication.
- Added GDScript fixtures for a multi-participant commit, entity/optional/aggregate/outbox/inbox participation, aggregate/outbox/inbox abort boundaries, exact replay, conflicting replay, snapshot round-trip and replay after restore.
- Preserved snapshot schema v5 and record manifest schema v2; receipt storage is included in existing optional-record manifest inventory.

**Still pending:**
- Exact-revision Godot 4.8 parser/import and SceneTree execution. The Godot workflow now includes this working branch and the P2 SceneTree fixture, but run #209 failed before any job steps were reported (`steps: null`, no job log URL); no parser/import or GDScript test execution is evidenced. The current execution environment also has no local Godot binary or project checkout.
- Recover the Python pre-Godot CI path: workflow runs #32, #35 and #36 completed with job failure before any job steps were reported (`steps: null`, no job log URL); log retrieval returned unavailable. The cause cannot be attributed to source/tests, and no Python test execution or PASS is evidenced.
- Python reference parity only if a matching reference implementation is found in the repository; no such parity run is claimed here.

No production fault-injection switch was added. Failure fixtures trigger deterministic validation failures at staged participant boundaries and assert that earlier candidates remain unpublished. These are authored tests, not passing test evidence. P3 gameplay remains unauthorized; SaveManager v7 migration remains unresolved and untouched.
