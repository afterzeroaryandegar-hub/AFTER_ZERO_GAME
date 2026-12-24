# AFTER ZERO — Persistence Layout and Integrity Contract

**Status:** P2-A v1 persistence policy selected: one canonical world snapshot inside the existing atomic SaveManager artifact; logical P2 records remain versioned within that snapshot. Save/load performance and platform durability acceptance remain runtime gates.

## 1. Goals and invariants

The persistence layer must preserve a coherent world snapshot, support sparse world mutation, isolate corruption, retain a last-known-good recovery path, and avoid regenerating an existing world when stored data is missing or incompatible.

Mandatory invariants:

- One coordinator snapshot boundary and one authoritative simulation timestamp per committed world snapshot.
- The world manifest identifies all required records and their schema/version/hash.
- Generated immutable base data and player/world mutations remain distinct.
- A missing or corrupt required record blocks activation; it is never silently replaced by regenerated content or defaults.
- A failed save or migration leaves the previous committed snapshot recoverable.
- Chunk unload does not delete canonical world-level entity state.
- Outbox, inbox receipts and pending event envelopes are included in the same consistency boundary as their domain state.

## 2. Logical record decomposition — DB-09

Select the following logical record classes, independent of their eventual physical packing:

1. **World manifest:** world identity, seed, generator/content provenance, world/save schema versions, macro snapshot reference, committed revision, authoritative simulation timestamp, and an ordered inventory of required records.
2. **Macro snapshot:** canonical immutable districts/regions, global road topology, landmark/portal references and expansion metadata. Persist once per macro revision; never silently regenerate on load.
3. **Chunk delta records:** sparse persistent mutations keyed by signed ChunkKey and record revision. Generated base geometry/data remains reproducible from seed + generator/catalog versions and is not copied into every save unless a later compatibility policy explicitly requires a canonical bake.
4. **World entity registry records:** canonical persistent dynamic entity state and revisions, independent of chunk load state. Chunk spatial indexes are derived and rebuildable.
5. **Event durability records:** producer outbox, pending envelopes, consumer inbox receipts and terminal resolution metadata.
6. **Coordinator/session snapshot:** P1 state, authoritative clock timestamp/remainder, and other globally owned state captured at the same barrier.
7. **Recovery metadata:** previous committed manifest reference and the information needed to identify the selected primary/backup candidate.

This decomposition is the logical baseline for DB-09. It does **not** select one file per record, one file per chunk, a monolithic container, a journal, or a specific binary/JSON encoding. Those physical alternatives must be benchmarked against the same fixtures.

### 2.1 Selected v1 physical layout

**Candidate A — one atomic world snapshot container — is selected for P2 v1.** The P2 world snapshot is embedded in the existing SaveManager save artifact as one canonical nested value. Logical ownership remains decomposed inside that snapshot (macro model, chunk deltas, entity registry, event queue, region aggregates and recovery metadata), but v1 does not split these into independent physical files and does not add an append journal.

The selection reuses the existing quiesced save boundary, temporary write, flush, exact read-back, schema/integrity verification, last-known-good backup rotation and final rename. It avoids multi-file manifest publication and journal replay/compaction before measured write amplification demonstrates a need. Static generated geometry remains derived from the stored macro model and deterministic chunk descriptors rather than being persisted per object.

Candidate B (manifest plus partitioned records) and C (snapshot plus append journal) remain future migration alternatives only. Any move away from A requires a versioned migration and evidence from target-device save size, latency, corruption isolation and recovery measurements. This is a v1 engineering decision, not a measured performance result.

## 3. Integrity algorithm — DB-10

Select SHA-256 over canonical serialized record bytes as the logical integrity primitive.

For every required record:

- Serialize using the record type's canonical encoding and explicit schema version.
- Compute record_hash = SHA256(canonical_record_bytes).
- Store record type, stable record key, schema version, byte length, revision and hash in the manifest inventory.
- Sort inventory entries by (record_type, stable_record_key) using ordinal bytewise ordering before computing the manifest root.
- Compute manifest_root = SHA256(canonical_manifest_header || canonical_sorted_inventory). The root excludes its own root field and any non-deterministic presentation metadata.
- Verify byte length, per-record hash, required-record presence and cross-record revision constraints before activation.
- Hash the exact persisted canonical bytes, not a parsed-and-reserialized approximation of potentially unknown data.

SHA-256 is for integrity and corruption detection, not authenticity, confidentiality or anti-cheat. No secret key or HMAC is introduced. Transport/storage permissions remain outside this contract.

A record may be independently verified and quarantined for diagnosis, but a required record cannot be omitted from activation merely because other records are valid. Optionality must be declared by the owning schema and preserved according to compatibility policy.

## 4. Commit and recovery protocol

The logical protocol is independent of the physical layout:

1. Coordinator quiesces at the authoritative fixed-step boundary.
2. Capture all participant snapshots at the same simulation timestamp and manifest revision.
3. Produce a new candidate snapshot/journal segment without modifying the current committed snapshot.
4. Flush and close all candidate data.
5. Reopen candidate data and verify framing, byte lengths, record hashes, manifest root, required references and revision consistency.
6. Publish a new commit marker/manifest pointer using the selected backend's recoverable atomic-commit primitive.
7. Retain the prior committed snapshot until the new commit has been reopened and verified.
8. Resume simulation only after commit success; on failure, preserve the previous committed world and resume the unchanged live session.

A temporary file rename alone is not sufficient evidence for multi-record atomicity. The selected backend must demonstrate its commit semantics on supported target platforms. Directory flush/durability behavior and power-loss guarantees require platform-specific tests.

Recovery selects the newest fully verified committed candidate. It never combines arbitrary records from different revisions unless a future format explicitly defines a transactionally consistent shared revision set.

## 5. Journal rules if candidate C is selected

- Journal entries have monotonically increasing sequence numbers within a world revision.
- Every entry carries a stable transaction ID, record key/type, base revision, resulting revision, payload length and integrity hash.
- A transaction's domain mutations, outbox append and required inbox receipt updates are committed as one logical unit.
- Replay is deterministic and idempotent by transaction ID and resulting revision.
- A torn or incomplete trailing transaction is ignored only if the commit framing proves it was never committed; committed-entry corruption blocks activation/recovery past that point.
- Compaction writes and verifies a new snapshot before retiring journal segments covered by that snapshot.
- Journal growth limits, compaction thresholds and retention are benchmark decisions, not fixed numeric constants in this contract.

## 6. Required fixtures

| Fixture | Assertion |
|---|---|
| PS-001 | Manifest inventory ordering is canonical regardless of source dictionary iteration order. |
| PS-002 | A one-byte record mutation is detected by the per-record SHA-256. |
| PS-003 | Missing or corrupt required records block activation without regeneration. |
| PS-004 | Manifest root changes when any required inventory entry changes. |
| PS-005 | Unknown optional records are preserved according to their schema policy. |
| PS-006 | A candidate with mismatched record/manifest revisions is rejected. |
| PS-007 | Failed candidate verification leaves the previous committed snapshot unchanged. |
| PS-008 | Crash before commit marker selects the previous committed snapshot. |
| PS-009 | Crash after commit marker selects the new snapshot only if full verification passes. |
| PS-010 | Recovery never mixes records from unrelated committed revisions. |
| PS-011 | Journal replay is deterministic and idempotent for a committed transaction ID. |
| PS-012 | Torn trailing uncommitted journal transaction is safely ignored; committed corruption is not. |
| PS-013 | Compaction preserves entity registry, chunk deltas, outbox, inbox and event scheduler state. |
| PS-014 | Physical candidates A/B/C are compared using identical seeded fixtures and raw latency, write-amplification, file-count, memory and recovery measurements. |

These are required future fixtures; none are claimed executed.

## 7. Decision register impact

- **DB-09:** v1 physical packing is selected as one canonical P2 world snapshot embedded in the SaveManager atomic artifact. No separate journal or multi-file manifest is used in v1; write amplification is accepted pending measured evidence.
- **DB-10:** CLOSED at logical algorithm level: SHA-256 per canonical record plus a canonical manifest inventory root. Runtime cost, incremental verification strategy and platform behavior remain acceptance gates.
- **DB-14:** the previously selected outbox/inbox logical transaction boundary is mapped into this record model; no physical journal implementation is implied.
- **DB-18:** coordinator snapshot/commit barrier remains mandatory and is the transaction boundary for every candidate layout.

## 8. Non-goals

This document does not select a final physical container, compression algorithm, encryption, cloud synchronization, anti-cheat mechanism, chunk dimensions, journal compaction threshold, or Godot API implementation. It does not claim runtime or power-loss testing.


## Current P1 save-envelope implementation checkpoint — 2026-12-24

SaveManager now writes schema-v6 session snapshots inside a canonical integrity envelope. The transitional envelope currently contains one required `session_snapshot/active_session` record; it is deliberately not represented as the final multi-record P2 physical layout. Canonical JSON recursively sorts string dictionary keys, preserves array order, rejects non-finite floats and unsupported Variant types, and emits compact UTF-8 bytes. The envelope stores record schema/revision/byte length/SHA-256 and a manifest root derived from the canonical inventory header. Reads verify canonical envelope framing, the exact field set, record length, record digest, manifest root, schema version, and canonical record bytes before returning the payload to the existing v1-v5 migration/compatibility path.

Existing unwrapped v1-v6 payloads remain readable for backward compatibility; newly written v6 saves use the integrity envelope. The current single-record wrapper is a migration bridge for the P1 save file, not completion of the DB-09 world manifest/macro/chunk/entity/event record decomposition. It does not yet provide multi-record atomic commit, persisted world identity/revision inventory, journal/outbox/inbox storage, authenticity, encryption, or power-loss durability guarantees.

Added `tests/p2_save_integrity_test.gd` with 14 engine-side assertions covering deterministic key order, compact canonical encoding, non-finite rejection, envelope creation/round-trip, SHA-256 field shape, record tampering, manifest tampering, length/schema/field-set rejection, canonical framing, and legacy unwrapped payload compatibility. The test is authored and read back but NOT RUN. No runtime or cross-platform integrity acceptance is claimed.


## DB-09 candidate policy decision — 2026-12-24

Candidate C (hybrid committed snapshots plus append journal) is selected as the primary benchmark reference only. Candidate B (manifest plus partitioned records) is the fallback comparator; candidate A (monolithic container) is the baseline. This is an experiment ordering decision, not approval of a production physical layout. Every candidate must preserve the same logical records, canonical per-record integrity, manifest inventory root, coordinator-quiesced snapshot boundary, verified commit publication, previous-snapshot recovery and no-regeneration/no-overwrite rules. Selection of the actual backend remains contingent on identical-fixture measurements of write amplification, latency, corruption isolation, file count, compaction and crash recovery.

## P2 world snapshot integration checkpoint — 2026-12-24

Save schema v7 now carries `p2_world_snapshot` inside the existing canonical `session_snapshot/active_session` record. The field contains the canonical, self-integrity-checked `P2WorldPersistence` aggregate snapshot; the outer session-record SHA-256 and manifest root also cover the complete P1+P2 payload. Save capture fails closed if an attached P2 store has dirty/uncommitted chunks or cannot produce a valid snapshot.

Restore prepares and validates the P2 candidate store before entering `COMMITTING`; the coordinator publishes it as the first P2 participant and retains the prior store reference for rollback. A P1-only legacy save cannot clear an already attached P2 world. v1-v6 payloads/envelopes remain on the explicit migration/compatibility path; v6 migrates to v7 with an empty P2 field. This is still one transitional outer session record, not the final multi-record manifest/inventory layout. No physical DB-09 choice is implied.

No production WorldSession startup currently attaches a store, and no new GDScript/Godot execution is claimed.


## DB-09 v1 layout decision — 2026-12-24

Use the existing SaveManager artifact as the sole physical commit unit for P2 v1. The world snapshot remains a canonical nested record with its own schema, world/macro identity, revision and integrity hash; it is captured only at the coordinator quiescent boundary. SaveManager writes a temporary artifact, flushes, reopens and verifies exact bytes and schema, rotates the last-known-good backup, then renames the temporary file into place. The in-memory P2 store already provides compare-and-swap revisions and atomic aggregate/event transactions before this snapshot boundary. This avoids cross-file manifest publication and journal replay before any measured need exists. Static generated geometry is regenerated from the stored macro model and deterministic descriptors rather than serialized as per-object files. DB-09 is CLOSED for v1; save latency, size growth and platform durability remain runtime acceptance measurements.


## Schema v4 region catalog persistence

Snapshot schema v4 adds the canonical authored district-region catalog as an optional versioned field. Its canonical hash, content-catalog version and exact macro district coverage are validated before snapshot capture; P2WorldSession performs full polygon, content-option and generated-site validation using the retained content catalog before activation. v1/v2/v3 snapshots migrate in memory with an empty region catalog. The catalog is persisted in the existing single atomic SaveManager artifact; no separate physical record or journal is introduced.


## Snapshot schema v5 — record manifest and optional-record preservation

Snapshot schema v5 adds a deterministic record manifest inside the single atomic SaveManager artifact. The manifest inventories macro snapshot, district-region catalog, each chunk descriptor and delta, each entity-registry record, event queue, region aggregates, metadata and optional extension records. Each entry records stable type/key, schema version, byte length, revision and SHA-256 of canonical record bytes. Entries are sorted by `(record_type, stable_key)`; the manifest header includes required record types and record count; `manifest_root` hashes the canonical header+inventory. The outer snapshot integrity hash then covers the manifest and all payload fields.

Restore verifies the outer envelope first, then independently rebuilds and compares the complete record manifest before constructing a store. Missing required inventory, record mutation, byte-length/hash mismatch, or stale manifest root is fail-closed. `optional_records` is an opaque dictionary preserved byte-for-byte at the canonical data level across restore/re-save; future unknown optional record keys are not discarded. Schema v1–v4 migrate in memory with an empty optional-record set and a newly generated v5 manifest on the next save. No legacy snapshot is rewritten during restore.

The manifest is a corruption/integrity inventory, not an authenticity signature: a party able to replace the entire save and recompute all hashes can still forge a complete snapshot. Atomic write/replace remains the physical commit boundary selected by DB-09.
