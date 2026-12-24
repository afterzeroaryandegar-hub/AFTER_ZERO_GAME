# AFTER ZERO — P2 Generic Transaction API Proposal for P3

**Status:** PROPOSAL — NOT APPROVED FOR IMPLEMENTATION  
**Date:** 2026-12-24  
**Related audit:** `docs/AZ_START_004_P2_P3_INTERFACE_GAP_MATRIX.md`  
**Authorities:** DEC-065, DEC-095, P2 world persistence contracts, P3 package contract register  
**Purpose:** Propose the smallest generic P2 extension that closes the documented P3-A/C/D persistence blockers without moving P3 domain logic into P2.

## 1. Problem statement

Current P2 source has:
- world-scoped canonical entity records and a derived spatial index;
- entity registration and position/revision movement;
- a generic at-least-once event queue and inbox receipts;
- region aggregate compare-and-swap;
- staged aggregate + event scheduling and aggregate + receipt/resolution operations;
- versioned snapshot integrity and SaveManager restore coordination.

Current P2 source does not have:
- a generic entity domain-payload update operation;
- staged optional-record create/update/delete operations;
- one transaction that stages and publishes entity records, optional records, aggregates and event queue/receipt changes together.

DEC-095's P3-A, P3-C and P3-D gates require these capabilities. Adding zombie-specific persistence fields or a P3-owned save authority would violate the approved P1/P2/P3 ownership boundaries.

## 2. Design principles

1. **P2 owns mechanics, P3 owns meaning.** P2 validates identity, version, revision, canonical serialization and transaction integrity. P3 validates threat memory, group semantics, cohort rules and zombie-domain payload meaning.
2. **One authoritative store per concern.** No parallel entity registry, event queue, aggregate store, save manager or simulation clock.
3. **Prepare before publish.** Every participant is staged and validated before any live reference changes.
4. **Compare-and-swap revisions.** Every mutable record carries an expected/current revision; stale writes fail with typed conflicts.
5. **Atomic logical publication.** One synchronous transaction publishes all staged participants together and increments the world snapshot revision once.
6. **Fail closed.** Any validation, staging or injected commit failure leaves the prior state intact; rollback failure disables world activation.
7. **Deterministic and idempotent.** Canonical ordering, stable IDs, event deduplication and receipt conflict checks are mandatory.
8. **Minimal change.** Extend the existing P2 persistence owner; do not introduce a second transaction authority unless source evidence proves the existing owner cannot safely host the capability.

## 3. Placement options

| Option | Description | Advantages | Risks |
|---|---|---|---|
| A — Extend `P2WorldPersistence` (recommended) | Add generic prepare/stage/commit operations inside the existing canonical world-persistence owner; use its current entity registry, optional records, aggregate store and event queue. | Smallest ownership change; snapshot already captures all participants; avoids another coordinator and parallel authority. | P2WorldPersistence grows in responsibility; requires careful decomposition into private helpers and strong fixtures. |
| B — New `P2WorldTransactionCoordinator` | A separate coordinator stages participants and publishes them through P2WorldPersistence. | Separates transaction orchestration from storage representation. | Risks duplicating lifecycle/snapshot ownership; adds a new object and API surface; requires proof that Option A is unmaintainable. |

**Recommendation:** Option A. Keep transaction helpers small and private. Do not add a new coordinator pre-emptively.

## 4. Proposed generic data envelopes

These are conceptual shapes, not finalized serialized schemas or public API signatures.

### 4.1 Entity domain payload

An entity record retains its current P2 identity/position fields and gains an optional versioned domain payload envelope:

```json
{
  "entity_id": "stable-world-entity-id",
  "world_id": "world-id",
  "entity_type_id": "zombie",
  "entity_schema_version": 1,
  "state_revision": 4,
  "position": [0.0, 0.0, 0.0],
  "owner_chunk": {"x": 0, "z": 0},
  "domain_payload": {
    "namespace": "p3.zombie_ecology",
    "schema_version": 1,
    "data": {}
  }
}
```

P2 must not interpret the fields inside `data`. It validates the generic envelope, stable identity, version, canonicalizable payload and expected revision. P3 owns the schema and semantic validator.

Open design question: whether one entity may carry multiple domain namespaces. The first implementation should support only the minimum shape justified by actual consumers; do not create a generalized plugin framework without need.

### 4.2 Optional/group record

```json
{
  "world_id": "world-id",
  "namespace": "p3.zombie_ecology",
  "record_id": "stable-group-or-domain-record-id",
  "record_type_id": "group_state",
  "schema_version": 1,
  "revision": 3,
  "payload": {}
}
```

P2 owns storage, canonical ordering, revision checks, snapshot manifest and transaction behavior. P3 owns group membership, group state transitions, merge/split rules and payload migration semantics.

Delete semantics (hard removal versus versioned tombstone) remain OPEN. The choice must be consistent with replay, migration and event idempotency before implementation.

### 4.3 Transaction request envelope

A staged transaction request conceptually carries:
- expected world ID and expected world snapshot revision;
- zero or more entity create/update candidates with expected entity revisions;
- zero or more optional-record create/update/delete candidates with expected record revisions;
- zero or more aggregate candidates with expected aggregate revisions;
- outbox event additions;
- inbox receipts and event-resolution operations;
- an idempotency/transaction identity and diagnostic correlation ID.

The exact public shape should be finalized in a P2 contract before code is written.

## 5. Proposed transaction algorithm

1. Reject invalid world identity, transaction identity, duplicate operation targets and stale world snapshot revision.
2. Deep-copy the entity registry and optional-record map.
3. Rebuild/validate the candidate spatial index after entity changes.
4. Restore candidate aggregate-store and event-queue copies from their canonical snapshots.
5. Apply entity updates to the candidate registry using expected entity revisions.
6. Apply optional-record changes using expected record revisions and explicit delete/tombstone policy.
7. Apply aggregate changes using the existing aggregate compare-and-swap rules.
8. Apply outbox event scheduling, inbox receipts and resolution/acknowledgement to the candidate event queue; reject duplicate/conflicting event IDs and receipt conflicts.
9. Validate every participant and canonical serialization; no live participant has changed yet.
10. Publish the staged entity registry/index, optional records, aggregate store and event queue synchronously in one method, then increment `snapshot_revision` exactly once.
11. Return a deterministic transaction receipt containing transaction ID, resulting revision and participant result hashes.
12. On any failure before publication, discard staged copies. Add test-only failure injection around every publication boundary; if an unexpected partial publication is possible, restore the prior participant references and leave the coordinator fail-closed if rollback cannot be proven.

A transaction must not be implemented as sequential calls to existing live-mutating public methods. Such calls could expose partial state between participants.

## 6. P3 package mapping

| P3 package | Required transaction use |
|---|---|
| P3-A | Update one canonical zombie entity's versioned threat/perception payload and schedule any derived event in the same producer transaction. Consumer reducers commit entity effects with inbox receipt/resolution atomically. |
| P3-B | Persist only approved encounter-relevant zombie domain state through the entity transaction; movement/physics remains a runtime adapter, and attack requests/results must preserve existing EncounterCoordinator/Health/bite boundaries. |
| P3-C | Create/update/remove group records in the optional-record store; group membership remains an overlay over canonical member entities, not a second owner of zombies. |
| P3-D | Atomically transfer ownership between individual entities and regional cohorts using entity, optional-record, aggregate and event participants. Enforce exactly one authoritative representation at each committed snapshot boundary. |
| P3-E | Update regional aggregates and schedule world-response events using the same P2 transaction boundary and bounded catch-up framework. |

## 7. SaveManager v7 migration — unresolved policy

Current source facts:
- SaveManager envelope version is 7.
- P2 world snapshot has its own independent schema version (currently v5); these version axes must remain separate.
- The legacy `zombies` map contains health and `is_dead` only; no transform/position is stored there.
- The P2 canonical entity registry stores world-scoped identity and position separately.

Mandatory invariants:
- Never invent a zombie position, owner chunk or canonical ID.
- Never silently choose between conflicting health/death state authorities.
- Preserve the original v7 artifact and verified backup on migration failure.
- Make migration idempotent and write only the new canonical representation after complete validation.

Two policy options require explicit decision before migration implementation:

| Option | Behavior for an unmatched legacy zombie or missing canonical position | Trade-off |
|---|---|---|
| A — Fail closed (safest) | Reject migration/activation, preserve source and backup, report a typed recovery error. | Strongest data-integrity guarantee; may prevent loading older saves until a recovery path is defined. |
| B — Quarantine legacy record | Preserve unmatched data in a versioned legacy/quarantine collection and block that zombie's simulation/activation until a deterministic mapping is available. | Better data retention/future recovery flexibility; adds quarantine lifecycle and UI/diagnostic complexity. |

Recommendation: do not choose silently. The migration contract should compare the exact v7 zombie map with canonical position-bearing records, detect duplicate/missing/conflicting IDs, and ask the product owner to choose A or B before implementation. A quarantined record must never become an active zombie without a canonical position and identity.

## 8. Required fixtures before implementation can be considered complete

- Entity payload: valid update, unknown entity, wrong world, stale revision, invalid schema, invalid payload, duplicate transaction ID and spatial-index consistency.
- Optional records: create/update/delete, duplicate record ID, stale revision, unsupported schema, tombstone behavior and snapshot round-trip.
- Event operations: outbox duplicate/conflict, inbox duplicate/conflict, unknown consumer, invalid resolution and redelivery idempotency.
- Composite transaction: success, failure at each participant prepare/publication boundary, no partial visibility, rollback success/failure, snapshot during transaction and restart/replay.
- Migration: v7 matching record, missing entity, missing position, conflicting health/death flags, duplicate ID, corrupt primary, valid backup and repeated migration.
- Parity: Python reference and GDScript produce identical canonical results for the same fixtures.
- Engine: Godot 4.8 parser/import and SceneTree/fault-injection fixtures execute on the exact commit.

No fixture passes by being authored. Exact commit SHA, command, tool version and raw results are required.

## 9. Approval boundary

This proposal does not change current architecture or authorize code changes. Before implementation, the product owner must approve:

1. Option A (extend `P2WorldPersistence`) or Option B (new coordinator).
2. The generic entity domain-payload envelope.
3. Optional-record delete/tombstone semantics.
4. Composite transaction semantics and failure behavior.
5. Save v7 unmatched-zombie migration policy (fail closed or quarantine).
6. The implementation scope and acceptance fixtures for the P2 extension.

P3 gameplay implementation remains separately unauthorized by DEC-095 alone. Numeric P3 tuning remains OPEN. Existing P1 encounter, bite, Health, infection and safe-close behavior remains unchanged.
