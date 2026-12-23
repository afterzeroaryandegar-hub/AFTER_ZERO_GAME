# AFTER ZERO — P2-B Authored Macro Catalog Gate

**Status:** P2-B authoring contract; production catalog content NOT YET PRESENT.
**Scope:** Establish the evidence required before a production WorldSession may be created from authored city data.

## 1. Non-negotiable provenance

A production world creation request must provide all of the following explicitly:

- `world_id`: a new, non-empty world/save namespace identity.
- `world_seed`: exactly 32 lowercase hexadecimal characters representing 16 bytes.
- `generator_version`: a stable version identifying macro-generation semantics.
- `content_catalog_version`: a stable version identifying compatible content IDs/archetypes.
- `authored_catalog_version`: a stable version identifying the authored macro layout.
- Authored catalog data and its expected canonical SHA-256 hash.

The generator must reject missing or malformed provenance. A missing seed must never be replaced silently. Seed creation may use the engine/platform cryptographic random-byte API once at world creation; after creation, the exact seed is persisted and reused. Restore must load the stored macro snapshot and provenance, not regenerate a different world.

## 2. Production catalog boundary

`P2MacroWorld.sample_fixture_catalog()` and `generate_fixture_world()` are test fixtures only. They are forbidden as production startup fallbacks.

A production authored catalog is versioned, immutable input data. It supplies:

- Stable district anchors for residential west, commercial east and industrial north.
- A connected southern expansion/exit anchor.
- Stable, unique road constraint IDs and explicit hard/soft route intent.
- Authored landmark anchors with stable IDs, district references, placement coordinates and content/archetype references.
- Any authored road/path exceptions needed to preserve the intended street structure.

No city footprint, district dimensions, landmark density, street spacing, chunk dimensions or content quantities are implied by this contract. Those remain governed by approved product decisions and benchmark evidence.

## 3. Generator integration requirements

Before production startup can consume an authored catalog:

1. Extend the macro input/model contract to carry authored landmark anchors as first-class data; the current generator emits an empty `landmark_anchors` array and accepts no landmark input.
2. Version any change to the persisted macro model schema and provide explicit compatibility behavior; do not silently reinterpret existing snapshots.
3. Validate catalog identity, required district families/orientation, unique stable IDs, valid district/content references, road-graph connectivity, protected constraints, expansion connectivity and canonical hash before publishing a model.
4. Ensure the canonical macro snapshot contains the seed, generator/content/catalog versions, catalog hash, landmarks and generation provenance.
5. Keep generation pure-data and deterministic; no SceneTree mutation or implicit filesystem enumeration may affect results.
6. Add fixtures for malformed/missing provenance, catalog-hash mismatch, duplicate IDs, dangling landmark references, disconnected required districts, alternate routes, same-seed reproducibility and different-seed structural validity.

## 4. Startup and restore gate

The main scene may attach a new `P2WorldSession` only after a real production catalog and explicit world-creation request have passed the validation above. The startup path must not invent a seed, catalog version, world scale or fixture fallback.

A restored world must be reconstructed from its validated persisted macro snapshot and matching persistence snapshot. It must not depend on the current authored catalog being byte-identical unless a documented compatibility/migration rule explicitly requires it.

## 5. Current source evidence

At this checkpoint:

- `P2SeedRng.parse_seed` enforces the canonical 128-bit seed representation.
- `P2MacroWorld.generate` accepts explicit world ID, seed, generator version, content-catalog version, authored-catalog version, anchors, constraints and optional expected catalog hash.
- The generated model stores seed and generation provenance and validates its canonical model hash.
- The only supplied catalog helper is explicitly named `sample_fixture_catalog`; its values are abstract fixture coordinates.
- The generator currently emits `landmark_anchors: []` and has no authored-landmark input.
- `scenes/main.tscn` remains the current MVP scene and does not create/attach a production P2 WorldSession.

Therefore production startup wiring is intentionally blocked until the authored catalog and landmark-capable, versioned macro input are implemented. This is a source/contract finding, not a Godot runtime test.

## 6. P2-B completion evidence

P2-B cannot be marked complete until all are true:

- A real authored catalog asset exists with explicit version and canonical hash.
- The catalog includes the approved three-district sample, connected street topology, alternate routes and representative authored landmarks.
- The macro generator consumes and validates that catalog without fixture fallback.
- Golden and property fixtures demonstrate deterministic output and structural validity.
- A data-level scene proof demonstrates that the authored macro model can be materialized into the intended district/street/landmark representation.
- Godot 4.8 parser/import/runtime and actual navigation/rendering proof remain separately pending until executed.

No item above is considered passed merely because its contract or test was written.
