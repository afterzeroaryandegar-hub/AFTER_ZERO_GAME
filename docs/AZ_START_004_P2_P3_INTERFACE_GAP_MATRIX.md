# AFTER ZERO — AZ-START-004 P2/P3 Interface Gap Matrix

**Status:** Source-grounded interface analysis — design work only  
**Date:** 2026-12-24  
**P2 source branch reviewed:** `work/p2-b-catalog-integration`  
**P3 contract branch reviewed:** `design/p3-zombie-ecology-contracts`  
**Authority:** DEC-095, P2 contracts, current P2 source and P3 package register.  
**Boundary:** This document does not authorize P3 gameplay implementation, numerical tuning, schema migration code or changes to approved gameplay behavior.

## 1. Executive result

The P2 source already has a world-level canonical entity registry, spatial index, generic event queue, inbox receipts, region aggregate storage and several staged aggregate/event operations. It does **not** yet expose all transaction capabilities required by the P3 contracts.

The material gaps are:

1. No generic canonical entity-payload update operation with expected-revision semantics.
2. No staged optional-record/group-record mutation API, despite the persistence object carrying an `optional_records` collection.
3. No single staged transaction spanning canonical entities, optional records, region aggregates, event outbox/inbox receipts and event resolution.
4. SaveManager v8 still carries a separate zombie map containing health/death flags but no zombie transforms; migration must reconcile this with P2 canonical entity records without inventing positions or discarding conflicts.

P3-A, P3-C and P3-D runtime persistence therefore remain blocked. The existing aggregate/event transactions are useful foundations, but they are not substitutes for the missing combined transaction.

## 2. Source evidence inspected

| Source | Current source fact | Consequence |
|---|---|---|
| `scripts/p2_world_persistence.gd` — blob `581b6808d48c5261edb6fb6b80925d584dd0e38b` | Snapshot schema v5; owns `entity_registry`, `entity_spatial_index`, `optional_records`, event queue and region aggregate store. Public entity methods include `register_entity` and `move_entity`. | Canonical identity and movement exist, but no generic payload update or optional-record transaction is exposed. |
| Same P2 persistence source | `commit_region_aggregate_and_event` stages aggregate and event-queue copies before publication. `commit_region_aggregate_and_receipt` stages aggregate plus inbox receipt and event resolution. | These operations establish useful aggregate-specific atomic boundaries, not an entity + optional + aggregate + event composite transaction. |
| `scripts/p2_world_event_queue.gd` — blob `7b989df45fbda5f29c323d4e1bcbbfe8757c9646` | Generic at-least-once event transport; exposes scheduling, due/redelivery batches, dispatch state, inbox receipts and resolution. Its source comment explicitly leaves consumer domain mutation + inbox-receipt atomicity to the adapter. | Event transport is not itself an atomic domain transaction. The consuming domain adapter needs a P2 transaction boundary. |
| `scripts/save_manager.gd` — blob `b8d01501b3434b2976dc4ba5b3c7624b2d6f230f` | Save schema v8; stores `p2_world_snapshot` and a separate `zombies` map. Each zombie map entry stores only `health` and `is_dead`. | The legacy map is not a canonical entity record and does not contain zombie position/transform. |
| `docs/P3_PACKAGE_CONTRACT_COMPLETION_REGISTER.md` — blob `20c0d09ca9fd11119740871115b2ebda1805825e` on P3 branch | P3-A requires staged entity mutation and atomic entity + event participation; P3-C requires staged optional-record updates; P3-D requires Save v8 zombie-map migration and a transaction spanning entity/optional records, aggregates, outbox/inbox and event resolution. | These are explicit package gates, not speculative future enhancements. |

Additional field-level inspection:

- `P2ChunkWorld.validate_entity_registry` currently validates `entity_id`, `world_id`, `entity_type_id`, `entity_schema_version`, `state_revision` and a three-coordinate `position`. It does not define a generic domain-payload field.
- `P2ChunkWorld.prepare_entity_move` clones the registry and updates only `position`, `owner_chunk` and `state_revision`; it is not a general entity-payload mutation primitive.
- `P2WorldPersistence._validate_optional_records` checks a stable map key, dictionary value, positive `schema_version` and optional nonnegative `revision`. It does not expose a staged mutation API or validate a domain namespace/type contract.
- `P2RegionAggregateStore.commit` validates an opaque domain aggregate envelope and uses expected-revision compare-and-swap. This is a useful generic pattern for the missing entity/optional-record APIs, but it does not supply their transaction boundary.

The source references above were fetched from GitHub during this review. This is static source inspection only; no Python, GDScript or Godot tests were run.

## 3. Capability-by-capability gap

| Capability | Existing P2 support | Missing requirement | Affected package |
|---|---|---|---|
| Canonical entity identity | World-scoped registry; stable entity records; duplicate-ID rejection; spatial index | No generic update of domain payload fields with expected entity revision and staged publication | P3-A |
| Entity + event transaction | Event queue and aggregate/event transaction hooks exist | Atomic entity payload mutation together with outbox/inbox participation and event resolution | P3-A, P3-B, P3-D |
| Optional/group records | `optional_records` is carried in persistence and validated during snapshot/restore | No public staged create/update/delete operation, record revision policy or atomic commit API | P3-C, P3-D |
| Aggregate + event | Aggregate/event scheduling transaction exists | Does not include canonical entity or optional records | P3-D |
| Aggregate + receipt + resolution | Aggregate, inbox receipt and event acknowledgement can be staged together | Does not include canonical entity or optional/group records | P3-D |
| Composite world transaction | Coordinator and snapshot/restore barriers exist | No shared prepare/validate/commit boundary for entity + optional + aggregate + queue/receipts | P3-D |
| Save v8 zombie-map migration | SaveManager v8 preserves zombie health/death flags and P2 snapshot | Need explicit reconciliation of legacy zombie map with canonical entity registry; no transform may be fabricated | P3-D |
| Bounded distant-event orchestration | P2 event queue, bounded dispatch/reconciliation and authoritative clock integration are source-integrated | P3 still needs its domain-specific reducer and catch-up semantics to use those generic hooks | P3-E |

## 4. Required P2 capability contracts

The following are capability requirements, not final API signatures. Exact method names and payload schemas should be chosen only after contract review.

### 4.1 Canonical entity-payload update

Required semantics:

- Accept a world-scoped stable entity ID, expected entity state revision and a typed/versioned domain payload update.
- Validate world identity, entity existence, payload schema, finite/range constraints and revision before publication.
- Stage a deep-copied candidate entity registry and rebuild/validate any affected derived spatial index.
- Increment the entity state revision exactly once on successful commit.
- Support an optional event outbox candidate in the same transaction so the entity mutation and resulting event cannot diverge.
- Reject stale revisions, duplicate/conflicting IDs and invalid payloads without mutating live state.
- Keep P2 generic: no zombie-specific fields, threat-memory rules or P3 reducer logic in the P2 implementation.

### 4.2 Staged optional-record mutation

Required semantics:

- Use explicit namespace, stable record ID, schema version, owner/world identity and record revision.
- Support staged create/update/delete (or explicit tombstone) without direct mutation of the live optional-record map.
- Validate schema, namespace ownership, revision and canonical serialization before commit.
- Preserve deterministic ordering and manifest/integrity coverage in snapshots.
- Support restore/migration with fail-closed handling for unsupported versions and conflicting identities.
- Keep group membership and group behavior semantics in P3; P2 supplies only generic record storage and transaction mechanics.

### 4.3 Composite staged transaction

Required participant set for P3-D:

1. Canonical entity records and entity spatial-index derivation.
2. Optional/group records.
3. Region aggregate records.
4. Event outbox additions.
5. Event inbox receipts and event resolution/acknowledgement.

Required transaction semantics:

- Prepare and validate every candidate without mutating live authorities.
- Verify all expected revisions and world identity.
- Commit all participants as one logical publication boundary.
- Any prepare/validation/commit failure must leave all live participants at the prior consistent state; rollback failure must fail closed and prevent world activation.
- Duplicate event delivery and duplicate transaction requests must be idempotent; conflicting reuse must return a typed failure.
- Snapshot capture must observe either the complete pre-transaction state or complete post-transaction state, never a partial mix.
- Add deterministic failure injection at each participant boundary and preserve the last valid save artifact.

The existing aggregate+event and aggregate+receipt methods should be reused where appropriate, but the composite transaction must not be implemented by sequentially calling live-mutating public methods.

## 5. SaveManager v8 zombie-map migration constraints

Current v8 source facts:

- The save payload contains a separate `zombies` dictionary keyed by persistent zombie ID.
- Each entry contains `health` and `is_dead`; it does not contain a world position or transform.
- P2 world persistence has a separate canonical entity registry and derived spatial index.

Mandatory migration behavior:

1. Read and integrity-validate the original v8 artifact before attempting migration.
2. Reconcile zombie IDs against canonical P2 entity records; compare overlapping health/death values and detect mismatches.
3. Never synthesize a missing transform, position, owner chunk or canonical entity identity from guesswork.
4. Never silently overwrite one authority with another. Conflicts require a typed migration failure and retained recovery data.
5. Define an explicit policy for a legacy zombie entry with no canonical position-bearing entity record before implementing migration; until then, preserve the original save and fail closed rather than inventing location.
6. Write only the new canonical schema after all participants validate; keep the original artifact/backup intact on failure.
7. Make migration idempotent: reopening and migrating an already migrated save must not duplicate entities, events, receipts or aggregates.

This report does not choose which conflicting record wins and does not authorize a new zombie persistence schema. Those are contract decisions to be completed with traceable evidence.

## 6. Required acceptance fixtures

| Fixture family | Minimum cases |
|---|---|
| Entity-payload update | Valid update; unknown entity; stale expected revision; wrong world; invalid schema; invalid numeric payload; duplicate/conflicting event ID; spatial-index rebuild; snapshot/restore round-trip |
| Optional records | Create/update/delete; duplicate ID; stale revision; wrong namespace; unsupported schema; tombstone persistence; deterministic manifest ordering; restore round-trip |
| Composite transaction | Success path; failure during each participant prepare; failure during each commit boundary; rollback success/failure; snapshot during transaction; duplicate delivery; conflicting receipt; restart/replay idempotency |
| Save v8 zombie-map migration | Matching legacy/canonical zombie; health mismatch; death-state mismatch; legacy zombie with no canonical entity; canonical entity with no legacy map entry; duplicate ID; corrupted v8 artifact; backup recovery; repeated migration |
| P3-A integration | Recorded vision/hearing observations; expected entity revision; threat-memory payload update; event outbox atomicity; deterministic arbitration and decay |
| P3-C integration | Group record creation/update/removal; canonical member identity; duplicate/conflicting membership; deterministic merge/split decisions |
| P3-D integration | Individual-to-cohort handoff; one-owner invariant at snapshot boundary; crash/restart between every transaction stage; count reconciliation; no implicit cohort-to-individual transform invention |
| P3-E integration | Bounded catch-up; deterministic aggregate reducer; event backlog; duplicate/reordered delivery; world-response event idempotency |

All applicable fixtures require:
- Python reference expected results.
- GDScript parity against the same canonical fixtures.
- Godot 4.8 SceneTree/fault-injection execution.
- Save/load and restore-before-activation coverage.
- Exact commit SHA, tool/engine version, command and raw result.

Authored fixtures do not pass themselves. Every unexecuted case remains NOT RUN.

## 7. P3 package gate disposition

| Package | Contract status | Current integration gate | Implementation authorization |
|---|---|---|---|
| P3-A | Contract baseline recorded; sampling/tuning details remain open | Blocked by entity-payload + event transaction capability | Not authorized by DEC-095 alone |
| P3-B | State/transition and attack-intent boundaries recorded | Blocked for integrated acceptance by physics/attack idempotency and EncounterCoordinator mapping | Not authorized by DEC-095 alone |
| P3-C | Stateless group coordinator and overlay contract recorded | Blocked by staged optional-record updates | Not authorized by DEC-095 alone |
| P3-D | Ownership and cohort policy recorded | Blocked by the pending Save v8 zombie-map migration and composite P2 transaction | Not authorized by DEC-095 alone |
| P3-E | Aggregate/reducer ownership recorded | Blocked by P3-D cohort/handoff contract and bounded adapter integration | Not authorized by DEC-095 alone |

## 8. Next controlled sequence

1. Review and approve the generic P2 entity-payload update contract.
2. Review and approve the generic P2 optional-record mutation contract.
3. Define the composite staged transaction and failure-injection contract.
4. Define the v7 zombie migration conflict policy without inventing missing positions.
5. Add reference/GDScript/Godot fixtures and source-level implementations only after the contracts are consistent.
6. Re-run the exact-revision Python and Godot validation gates when a verified checkout and Godot 4.8 runtime are available.
7. Only after P2 capabilities pass their gates, request separate authorization before any P3 gameplay implementation.

No existing code or asset was changed by this analysis. No P3 implementation, balance selection, PR merge or user playtest is authorized here.
