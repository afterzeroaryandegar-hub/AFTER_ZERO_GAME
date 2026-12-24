---
name: afz-persistent-worlds
description: Implement and review AFTER ZERO persistent-world, macro-world, landmark, chunk and snapshot systems while preserving deterministic and migration contracts.
---

# AFTER ZERO Persistent Worlds

## Read contracts first

Before editing, inspect the current P2 architecture documents and the relevant implementations/tests. At minimum, identify the ownership boundary among authored catalog data, macro-world model, chunk descriptors, world session, scene materialization and persistence.

Preserve established contracts for canonical ordering/hashing, schema versions, snapshot integrity, validation and fail-closed behavior. Do not replace project-specific contracts with generic Godot examples.

## Deterministic data

- Keep canonical serialization and hashing stable; reject malformed digests and noncanonical inputs.
- Keep authored identifiers unique and validate references against the actual catalog at the appropriate boundary.
- Keep generation independent of construction order and unrelated random streams.
- Use explicit ownership rules for multi-cell features. Chunk boundary ownership is half-open where the current contract specifies it; test exact boundaries and negative coordinates.
- Preserve all required descriptor fields through Python reference code and GDScript implementation, and verify canonical order.

## Persistence and migration

- Treat live scene nodes as runtime materialization, not the canonical persistent record.
- Keep semantic IDs and explicit versioned data; do not persist unstable node paths or instance IDs.
- Verify snapshot integrity before accepting or migrating data. Rehash only according to the existing approved migration contract.
- Do not introduce a new catalog-retention, remapping, quarantine, backup or restore policy without explicit approval.
- Generic ResourceSaver/JSON examples are not authoritative for AFTER ZERO's existing snapshot architecture.

## Open decisions

- DB-17 city scale/footprint/density remains open. Comparative fixtures are test-only, not production targets.
- DB-19 catalog compatibility and version-evolution policy remains open. Do not infer retention/remap rules.
- Production catalog membership, actual resource paths and startup/materialization wiring must be proven from real authored assets and call paths, not fixtures.

## Acceptance

A data descriptor existing is not proof that a scene node was materialized. A session factory accepting a catalog is not proof that production startup supplies the catalog. Report each boundary independently.
