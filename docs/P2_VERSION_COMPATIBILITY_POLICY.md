# AFTER ZERO — P2 Version Compatibility and World Upgrade Policy

**Status:** P2 compatibility source policy selected and implemented; migration fixtures authored but not executed; DB-19 closed for the P2 baseline  
**Date:** 2026-12-23  
**Authority:** `P2_WORLD_DATA_CONTRACT.md`, `P2_SAVE_RESTORE_BOUNDARY_AUDIT.md`, `P2_WORLD_EVENT_ENVELOPE.md`, and the approved P2 city scope.

This document defines fail-closed compatibility rules. P2 source policy is selected: exact stored catalog identity, no silent remapping, stored-macro restoration without generator regeneration when the authoritative snapshot is complete, opaque optional-record preservation, and preservation-first recovery. User-facing recovery wording remains a product presentation task.

## 1. Non-conflated version axes

Persist and validate these axes independently:

| Axis | Governs | Compatibility owner |
|---|---|---|
| Save envelope | Outer container, transaction and top-level migration | Save/persistence layer |
| World schema | Manifest, macro snapshot, chunk index and world records | P2 world persistence |
| Record-manifest schema | Required-record inventory key semantics, per-record hashes and manifest root | P2 world persistence |
| Generator version | Deterministic reconstruction of generated base world | P2 generator |
| Content catalog version | Stable archetype IDs and content semantics | P2 content catalog |
| Chunk/delta schema | Persisted mutations and chunk-owned entity records | P2 domain record owners |
| Event envelope | Generic event transport record | P2 event transport |
| Event payload schema | Meaning and migration of a concrete event type | Producer/consumer domain owner (P3/P4 where applicable) |
| P1 domain schemas | Player survival, injury, treatment and other P1 state | Existing P1 domain owners |
| Game build ID | Diagnostics and support only | Release/build pipeline |

A game build ID is never sufficient evidence that a world is compatible. A cosmetic build change must not force world regeneration unless a versioned compatibility rule says the changed content affects stable IDs or gameplay semantics.

## 2. Compatibility decision matrix

| Condition | Proposed load behavior |
|---|---|
| Known envelope version with complete migration path | Migrate into a staged candidate; validate before activation |
| Unknown newer required envelope version | Reject load as unsupported; preserve original save and backup byte-for-byte |
| Known world schema with complete deterministic migration | Migrate candidate world records; validate hashes and cross-references |
| Unknown/newer world schema or missing migration edge | Reject candidate; do not strip unknown required data |
| Exact generator version available | Reconstruct generated base and verify macro/descriptor hashes |
| Exact generator unavailable, but authoritative macro and generated base snapshots are complete | Load only if the stored data contract explicitly permits snapshot-based operation and all required references validate |
| Generator differs and no approved lossless upgrade exists | Mark world incompatible; never regenerate silently from seed using the current generator |
| Content catalog version has a complete stable-ID remap | Apply explicit remap in staging; validate all references and collision/semantic constraints |
| Required content ID is missing or remap is ambiguous/lossy | Reject or quarantine the affected candidate according to approved recovery policy; never substitute an arbitrary asset |
| Unknown optional metadata with declared ignorable semantics | Preserve it through round trips where feasible; ignore only for behavior that is explicitly optional |
| Unknown required chunk mutation/entity type | Reject activation or quarantine the affected record without deleting source data |
| Unknown required event type/adapter/payload schema | Preserve in quarantine; do not dispatch or discard |
| P1 schema version has a complete existing migration | Reuse the P1 migration and regression fixtures; do not fork P1 semantics inside P2 |
| Any required component fails validation | No candidate world activation; retain source save and provide a typed failure result |

## 3. Migration graph and ordering

Migrations are explicit directed edges between known schema versions, not implicit "best effort" deserialization.

1. Identify the outer envelope version and validate its minimum framing/integrity.
2. Apply envelope migrations in a deterministic, ordered chain. A missing edge is a hard compatibility failure.
3. Validate world identity and all independent version axes.
4. Apply world-schema migrations to a staged data representation.
5. Resolve generator compatibility. A schema migration does not imply that generated world semantics can be upgraded.
6. Resolve content-catalog stable IDs using an explicit versioned remap or a compatible catalog.
7. Migrate chunk deltas/entity records through their owning domain adapters.
8. Migrate event envelope records in P2; migrate event payloads only through the registered type owner.
9. Reconcile P1 payloads using the existing P1 migration path and validate cross-domain references.
10. Recompute/verify integrity hashes and all stable-ID, ownership, macro, seam and event references.
11. Activate only after the complete staged candidate passes the world restore barrier.

Migration functions must be deterministic, side-effect-free with respect to the active world, and idempotent on an already migrated target representation. Persist the target version only as part of a successful complete save transaction. A failed migration must not partially rewrite the source save.

## 4. Generator and content compatibility are not schema migration

Changing a serializer field name is a world-schema concern. Changing road placement, district topology, building footprint rules, deterministic RNG derivation or stable feature IDs is a generator concern. Changing an archetype's stable identity or gameplay-relevant semantics is a content-catalog concern.

These are not interchangeable:

- A world-schema migration may preserve all values while changing representation.
- A generator upgrade may change the generated base even if the serialized manifest still parses.
- A content remap may preserve references while changing the asset or behavior those references resolve to.

Therefore, do not claim that a world is upgraded merely because its JSON/binary records parse under the current build. Hashes and semantic invariants must be checked. If an upgrade cannot prove compatibility, retain the original world and report it unsupported rather than replacing it with a different city.

## 5. Backup, rollback and downgrade rules

- Migration runs against a staged copy; the source primary and backup are immutable inputs until the new candidate is fully validated and committed.
- A failed candidate must not overwrite, delete or downgrade the last known-good source.
- Backup recovery must identify which source artifact was selected and why; recovery must not silently overwrite the only recoverable copy.
- A newer save opened by an older build is a downgrade case, not an invitation to strip unknown fields. Reject it and preserve the file.
- A successful upgrade should retain a recoverable pre-upgrade artifact until the new save has passed integrity verification and the commit protocol has completed.
- Retain one verified pre-upgrade backup until the new primary passes integrity verification and the atomic commit completes. Never delete the only recoverable source during migration. Disk-space failure blocks the new commit and leaves the source/backup intact. Player-facing recovery wording remains a product presentation task.

## 6. P2/P3/P4 ownership

P2 owns world schema, generator/catalog compatibility plumbing, chunk delta envelope and generic event envelope compatibility. P2 does not invent or migrate P3 zombie ecology payload semantics or P4 community simulation payload semantics. The owner of a concrete event type must register its supported payload versions and deterministic migration adapters. If that owner is unavailable, the event remains preserved but non-dispatchable.

## 7. Required automated fixtures

These extend (not replace) SR-001..SR-010 and EVT-001..EVT-014:

- **VC-001:** Every supported envelope migration edge succeeds; every missing edge fails closed.
- **VC-002:** Newer unknown required envelope/world versions are rejected without modifying primary or backup bytes.
- **VC-003:** A world generated by an unavailable generator is not silently regenerated by the current generator.
- **VC-004:** Exact generator reconstruction matches stored macro and golden chunk hashes.
- **VC-005:** Content catalog remap preserves all required stable references or fails without arbitrary substitution.
- **VC-006:** Unknown optional metadata survives load/save round trip according to its declared preservation policy.
- **VC-007:** Unknown required chunk mutation/entity records prevent unsafe activation and remain recoverable.
- **VC-008:** Unknown event payload types/schemas are quarantined and retained; no dispatch occurs.
- **VC-009:** P3/P4 payload migrations are invoked only through the registered owning adapter.
- **VC-010:** Migration failure at every stage leaves active world, source primary and source backup unchanged.
- **VC-011:** Downgrade attempt from a newer save is rejected without destructive rewrite.
- **VC-012:** Successful migration is deterministic and repeatable; hashes and normalized state match golden fixtures.

These are required future tests, not implemented or executed evidence.

## 8. Selected DB-19 compatibility and retention policy

1. **Generator retention:** old generator implementations are not required for ordinary restore when the save contains a complete authoritative macro snapshot, exact generator provenance, validated chunk descriptors and all required references. Restore the stored snapshot; never regenerate from the current seed/version. If required authoritative data is missing or fails provenance checks, preserve the save and block activation.
2. **Catalog retention/remap:** exact content catalog version and stable archetype IDs are required. No automatic remap, substitution or fallback is permitted. A future remap must be an explicit versioned migration map, run in staging, and prove every required reference; otherwise fail closed.
3. **Optional records:** schema-v5 `optional_records` stores opaque future extension records with explicit integer schema versions. Unknown optional payloads survive restore/re-save without interpretation.
4. **Unknown required records:** fail closed for world activation. Event records may remain quarantined; no required record is discarded to force a load.
5. **Backup retention:** keep one verified previous artifact through a successful atomic replacement. A failed migration/write leaves primary and backup unchanged. No automatic destructive reset.
6. **Downgrade:** reject older builds that cannot understand a newer required schema; never strip newer fields.

DB-19 is CLOSED for the P2 baseline. Future content migrations may add explicit versioned maps but cannot weaken these rules. User-facing recovery wording remains outside the data contract. Godot parser/runtime, migration fixtures and performance have not been executed in this environment.


## Deterministic generation conformance reference — 2026-12-24

See `docs/P2_DETERMINISTIC_GENERATION_CONFORMANCE.md` for the implemented source contract: canonical seed/input encoding, isolated named RNG streams, stable ordering and IDs, numeric/hash constraints, chunk-order independence, versioning triggers and DG-001..DG-014. GDScript and independent Python reference implementations plus golden/property fixtures are present. The current Python golden-vector PASS recorded in BUILD_STATUS is historical relative to the latest source additions; latest-head Python execution, Godot/GDScript parity, thread-schedule independence and cross-platform runtime proof remain NOT RUN.

## Save schema v7 migration checkpoint — 2026-12-24

The implementation now uses SaveManager payload schema v7 to add the P2 world snapshot field. The migration graph in code is explicit: v1-v5 continue through the existing v1→v6 normalization path, then v6→v7 adds an empty `p2_world_snapshot` for legacy P1-only saves. Current v7 saves require that field to be a string. The canonical single-record envelope reader accepts existing v6 and current v7 record schemas and verifies that the embedded payload version exactly matches the envelope record schema before migration.

This is a save/session schema migration only; it does not select or migrate the independent world schema, generator version, content catalog version, chunk delta schema or event payload schemas. A legacy P1-only save is rejected when a P2 store is already attached, preventing silent loss of active world data. Migration fixtures were added but are authored/read back only; they have NOT been executed. Godot 4.8 runtime validation remains NOT RUN.


## P2 compatibility implementation checkpoint — 2026-12-24

The current source implements the following explicit, loss-preserving compatibility edges:

- P1 save envelope: existing v1-v6 payload migration chain into schema v7; legacy P1-only saves receive an explicit empty P2 snapshot and cannot erase an already attached P2 world.
- P2 world snapshot: schemas v1–v4 migrate to schema v5 after verifying the original outer integrity hash and preserving all known required records. Schema v5 adds the per-record SHA-256 manifest, manifest root and opaque optional-record preservation; aggregate/outbox and aggregate/inbox transactions publish one in-memory world revision.
- Macro snapshot: schema v1 is accepted only with a valid original canonical hash and an empty reserved landmark collection; it migrates to schema v2 with a new hash. Legacy chunk descriptors are verified against their original hash before the macro hash and descriptor hash are rebuilt.
- Event envelope: only the current generic envelope schema is accepted; unsupported required event types/adapters are retained in quarantine rather than dispatched.
- Content catalog: landmark archetype resolution requires an exact catalog-version match and explicit stable archetype IDs on both new-world creation and world-session restore. `P2ContentCatalogRegistry` supplies the exact versioned catalog to restore; no remap or substitution is performed.

These are source-level implementation facts. Python/GDScript fixtures are authored/read back but NOT RUN; Godot parser/import/runtime validation is NOT RUN.

DB-19 is CLOSED by the selected policy in Section 8. Old generator code is not required when the stored authoritative macro/descriptor snapshot is complete; otherwise restore fails closed. No silent catalog remap is permitted.


## DB-19 stored-generator preservation fixture — 2026-12-24

Added Python and GDScript regression fixtures that create a world under an explicitly named legacy generator version, persist its authoritative macro snapshot, restore it, and assert that the stored generator provenance and canonical macro hash remain unchanged. This demonstrates snapshot-based restoration without invoking the current generator. The selected DB-19 policy is now explicit: complete stored macro/descriptor snapshots are authoritative; missing provenance blocks activation; no silent catalog remap. Fixtures are authored/read back but NOT RUN.


## Schema v5 record-manifest compatibility — 2026-12-24

P2 world snapshot schema v5 carries an independently verifiable inventory of required records and opaque optional extension records. Restore checks the outer snapshot integrity hash, rebuilds the record inventory, and verifies record type/key, schema version, canonical byte length, revision, per-record SHA-256 and manifest root before accepting the candidate. Schemas v1–v4 migrate in memory; the next successful save emits v5. Optional records require an integer `schema_version` and may include a nonnegative `revision`; their payload remains opaque and is preserved. The manifest is integrity/corruption detection, not a cryptographic authenticity signature.


## District region catalog v1-to-v2 migration — 2026-12-24

Verified `district_regions_v1` catalogs migrate deterministically to `district_regions_v2` after their original canonical hash and district membership are validated. The migration preserves every authored district ID, family and polygon, raises the bounded candidate-attempt budget to at least 2048, and adds the selected parcel/local-street defaults (10×8 parcels, 36 spacing, 24 length, 3.5 width, 512 segment attempts). The migrated catalog receives a new canonical hash. Unknown catalog versions or invalid source hashes fail closed. Site-generation and world-composition records are versioned as v2 to reflect the new parcel/local-street output.


## Record-manifest v1-to-v2 and geometry generator compatibility — 2026-12-24

- P2 world snapshot schema remains v5. Its independently versioned record-manifest schema is now v2. Version 2 identifies each region aggregate by the composite stable key `[domain_namespace, region_id]`, avoiding collisions where two domain namespaces use the same region ID. Restore accepts verified manifest v1 using its historical key rule, then re-snapshots using v2. The Python reference and GDScript implementation share the same canonical key semantics and fixtures.
- District site generation is version 2; connected local-street generation is version 2. Version 2 fixes corridor width orientation (the corridor width axis is the source-road tangent, perpendicular to the generated spur direction), validates full polygon-edge containment for concave regions, rejects malformed/self-intersecting/adjacent-backtracking region polygons, and requires chunk projection to consume the exact current local-street generation version. The generator output embeds both algorithm versions and provenance in its canonical hash.
- These changes do not alter P2 world snapshot schema v5 or the authored district-region catalog v2 data. They do alter deterministic derived geometry relative to the earlier defective local-street output; no prior generated site-generation output is persisted as authoritative world state.
- Python and GDScript regression fixtures now cover corridor width/length/containment, malformed polygon rejection, version parity and manifest v1-to-v2 resnapshot. The new/updated tests are authored and read back; latest-head Python execution and all Godot fixtures remain NOT RUN.
