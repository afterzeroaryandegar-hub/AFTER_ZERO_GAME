# AFTER ZERO — P2-B Authored Macro Catalog Gate

**Status:** P2-B source implementation complete: versioned six-family authored catalog, exact-version resolver, restore-safe main-scene startup and live chunk materialization are implemented; executable validation remains pending.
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

- Stable district anchors for residential west, commercial east, industrial north, medical southwest, military southeast and outskirts north.
- A connected southern expansion/exit anchor with explicit road-access policy.
- Stable, unique road constraint IDs and explicit hard/soft route intent.
- Authored landmark anchors with stable IDs, district references, placement coordinates and content/archetype references.
- Any authored road/path exceptions needed to preserve the intended street structure.

The current P2 connected-sample uses provisional initial authoring parameters: 120-unit nominal core anchor spacing, 112×112 district regions, 12-unit frontage spacing, 10×8 parcels and the 36/24/3.5 local-street policy. These are sample-only engineering/content inputs, not final city scale or density. Physical chunk dimensions remain OPEN under DB-04; 40×40 is an experimental benchmark candidate, not an approved production chunk size. Scene/streaming budgets also remain subject to runtime measurement.

## 3. Macro schema v2 and landmark contract

Macro schema v2 carries authored landmarks as first-class records. Each record requires:

- `landmark_id`: stable, unique ID.
- `district_id`: reference to an authored district in the macro model.
- `archetype_id`: non-empty content-catalog archetype reference.
- `x` and `z`: finite global world coordinates.

Landmarks are sorted by `landmark_id`, included in the authored-catalog hash and canonical macro-model hash, and persisted in `landmark_anchors`. The generator validates unique IDs, district references, a non-empty archetype ID and finite coordinates. `P2MacroWorld.validate_content_catalog_references` now resolves every landmark archetype against an explicitly supplied catalog version and archetype-ID set; `P2WorldSession.create_from_macro_model` rejects landmark-bearing models unless that resolution succeeds, and `WorldSessionCoordinator.create_and_attach_world_session` forwards the explicit catalog version and archetype IDs before publication. The v2 authored catalog asset and main-scene startup caller now provide explicit production membership for the P2 sample. The schema still does not imply final art, full-city density or unmeasured performance.

`P2ChunkWorld.generate_chunk_descriptor` projects each landmark into exactly one chunk using half-open bounds (`min <= coordinate < max`). Chunk records use a separate `landmark_descriptors` collection rather than mixing landmarks with road feature descriptors. Each projected record preserves the landmark ID, district ID, archetype ID and local-to-world position tuple.

## 4. v1-to-v2 snapshot migration

The approved compatibility policy is backward-compatible migration:

1. A v1 macro snapshot is accepted only if its original canonical hash is valid and its reserved `landmark_anchors` array is empty.
2. The model is upgraded to schema v2 with an empty landmark collection and a newly calculated canonical model hash.
3. The enclosing P2 world snapshot must still pass its original integrity hash and its stored world/macro identity must match the original v1 macro record.
4. Each legacy chunk descriptor is validated against its original descriptor hash and original macro hash. Migration then updates its macro hash, adds an empty `landmark_descriptors` collection and recalculates the descriptor hash.
5. The restored store serializes as the current v2 representation on its next snapshot. No legacy bytes are rewritten in place.

Unknown schema versions, non-empty/ambiguous v1 landmark arrays, invalid original hashes, or inconsistent world/descriptor identities fail closed. Migration does not regenerate the world or substitute current catalog content.

## 5. Generator integration requirements

Before production startup can consume an authored catalog:

1. Validate catalog identity, required district families/orientation, unique stable IDs, valid district/content references, road-graph connectivity, protected constraints, expansion connectivity and canonical hash before publishing a model.
2. Ensure the canonical macro snapshot contains the seed, generator/content/catalog versions, catalog hash, landmarks and generation provenance.
3. Keep generation pure-data and deterministic; no SceneTree mutation or implicit filesystem enumeration may affect results.
4. Keep GDScript and the engine-independent Python reference implementation schema, migration and fixture behavior aligned.

## 6. Startup and restore gate

The main scene may attach a new `P2WorldSession` only after a real production catalog and explicit world-creation request have passed the validation above. The startup path must not invent a seed, catalog version, world scale or fixture fallback.

A restored world must be reconstructed from its validated persisted macro snapshot and matching persistence snapshot. It must not depend on the current authored catalog being byte-identical unless a documented compatibility/migration rule explicitly requires it.

## 7. Current source evidence

At this checkpoint:

- `P2SeedRng.parse_seed` enforces the canonical 128-bit seed representation.
- `P2MacroWorld.generate` accepts explicit world ID, seed, generator version, content-catalog version, authored-catalog version, anchors, constraints and optional expected catalog hash.
- The generated model stores seed and generation provenance and validates its canonical model hash.
- `sample_fixture_catalog` remains test-only. A separate versioned authored sample asset now exists at `data/p2_authored_macro_catalog_v1.json` with explicit anchors, constraints, landmarks and canonical hash.
- Macro schema v2 accepts and validates authored landmark records; chunk descriptors project them with half-open single-chunk ownership.
- Landmark archetype membership now has a reusable exact-version resolver in GDScript and the Python reference; WorldSession creation and coordinator publication require successful resolution whenever landmarks are present. The v2 production catalog asset and startup caller are now present.
- Macro schema v1 snapshots with empty landmark arrays have an explicit integrity-verified migration path; enclosing world and chunk descriptor hashes are rebuilt only after their original integrity is verified.
- `P2StartupBootstrap.load_authored_catalog` and `create_authored_sample_world` provide an explicit, non-automatic main-scene startup entry point; the sample is not created on every launch.

Therefore the authored catalog and explicit startup-loader source gates are now present. Full P2-B closure still requires executable parser/import/runtime proof, actual scene materialization/navigation, and the remaining data-level validation. This is not a Godot runtime acceptance claim.

## 8. P2-B completion evidence

The earlier dated checkpoint statements in Sections 1–6 are superseded where they describe missing authored catalogs, absent SaveManager catalog resolution, or missing startup/materializer integration. The current source status is stated in the document header and the 2026-12-24 local-street generation v2 reconciliation below. Runtime parser/import/navigation acceptance remains pending.

P2-B cannot be marked complete until all are true:

- A real authored catalog asset exists with explicit version and canonical hash.
- The catalog includes the selected six-family sample, connected street topology, explicit expansion anchor and representative authored landmarks.
- The macro generator consumes and validates that catalog without fixture fallback.
- Golden and property fixtures demonstrate deterministic output and structural validity.
- The chunk materializer now projects district surfaces, macro roads, landmarks, deterministic parcel placements and clipped local streets into placeholder scene nodes. Collision/navigation adapters remain P3-owned; production art remains a later asset task.
- Godot 4.8 parser/import/runtime and actual navigation/rendering proof remain separately pending until executed.

No item above is considered passed merely because its contract or test was written.


## Explicit-input scene materialization checkpoint — 2026-12-24

Added `P2ChunkMaterializer` as a GDScript scene adapter for validated chunk descriptors. It preflights all referenced landmark archetype IDs against a caller-supplied `PackedScene` map before creating an isolated `Node3D` root. Road segment boxes use explicit positive road width and thickness arguments; landmark scenes receive stable IDs, district/archetype metadata and authored world positions. The root is returned unparented, so the caller controls the eventual main-thread SceneTree publication boundary.

This removes guessed resource paths and makes the authored catalog part of main-scene startup and SaveManager restore. District boundary polygons and placeholder surfaces are now generated/materialized. Collision/navigation, final art and runtime traversal remain later-stage integrations. GDScript fixtures are authored/read back but NOT RUN.


## Reusable authored-catalog startup entry point — 2026-12-24

Added `WorldSessionCoordinator.create_and_attach_from_authored_catalog`. It accepts explicit authored and content catalog dictionaries, requires the authored catalog's canonical hash, invokes deterministic macro generation, resolves all landmark archetype IDs against the exact content-catalog version, and attaches a coherent P2 world session. The coordinator now rejects a second active session instead of silently replacing the current owner.

The startup API is now invoked by `scenes/main.tscn`: a new world is created only when no save exists; an existing save is restored first; a failed restore never triggers destructive new-world fallback. The bootstrap then composes district content and starts bounded chunk streaming.


## Restore-time exact catalog gate — 2026-12-24

`P2WorldSession.restore_snapshot` now accepts explicit catalog version and stable archetype IDs. If the stored macro contains landmarks, restore fails closed unless the exact stored content-catalog version and every referenced archetype ID are supplied and validated. `WorldSessionCoordinator.prepare_world_persistence_restore` forwards these inputs. The existing SaveManager call site currently supplies no production catalog, so a landmark-bearing world cannot yet be restored through the production save path; that remains an explicit startup/restore integration gate, not a silent fallback. The GDScript fixture is authored/read back but NOT RUN.


World-session validity also retains the catalog version and stable archetype ID set used during creation/restore. A landmark-bearing session cannot remain valid if those exact references were never resolved; this prevents bypassing the catalog gate by constructing a session object directly. This source guard is not a substitute for loading and retaining actual production PackedScene resources.


## Replaceable primitive content catalog and main-scene bootstrap — 2026-12-24

Following explicit approval, added six primitive PackedScene placeholders for the six district families. P2PlaceholderContentCatalog exposes the exact content-catalog version placeholder_content_v1, stable placeholder archetype IDs, and the corresponding scene map. Every entry is marked as placeholder-only; these scenes are technical stand-ins and must be replaced by final authored assets.

Added P2StartupBootstrap to scenes/main.tscn. It loads and validates the placeholder content catalog and exposes an explicit create_new_world(authored_catalog) entry point. That call generates a fresh 128-bit seed with the engine cryptographic API and forwards the caller-supplied authored catalog to WorldSessionCoordinator.create_and_attach_from_authored_catalog. It does not silently use sample_fixture_catalog(), invent macro anchors, or auto-create a world without an explicit authored macro catalog.

SaveManager now supplies the exact placeholder content-catalog version and archetype-ID set to prepare_world_persistence_restore; landmark-bearing snapshots therefore remain fail-closed on catalog mismatch. GDScript conformance checks were added for the six catalog IDs and scene resources but are NOT RUN.

**Remaining P2-B gate:** the authored macro-layout asset itself is still absent. The bootstrap is connected and callable, but no production world is auto-created until an authored catalog with approved anchor coordinates, route constraints, landmarks and canonical hash exists. The primitive scene approval does not approve city scale, anchor coordinates, topology, or landmark placement. Godot parser/import/runtime and all GDScript execution remain NOT RUN.


## Versioned authored sample catalog and startup loader — 2026-12-24

Added data/p2_authored_macro_catalog_v1.json with an explicit catalog version and canonical SHA-256. It defines the residential-west, commercial-east and industrial-north anchors, the southern expansion interface, protected/alternate route intent, and three stable landmark IDs mapped to the replaceable primitive placeholder archetypes. The selected first-sample coordinates reuse the representative DB-04 geometry fixture's 120-unit district spacing and 112-unit district envelope; this is an explicit initial sample baseline in the project's 1 world unit = 1 scene meter convention, not a final city footprint, district-density or chunk-size decision.

P2StartupBootstrap.load_authored_catalog loads and parses this asset, and create_authored_sample_world is the explicit entry point that creates a fresh cryptographic seed and delegates to the exact-version catalog gate. It is not called automatically on every main-scene launch, so it cannot silently replace an existing save/world. GDScript and Python asset-hash/generation fixtures are authored/readback only and NOT RUN.


## Exact-version catalog retention implementation — 2026-12-24

Added P2ContentCatalogRegistry. World restore now resolves the content catalog version stored in the persisted macro model rather than assuming the currently loaded catalog version. The registry returns only exact retained versions; it validates the complete stable archetype-ID set and landmark references. SaveManager passes no guessed current version and delegates resolution to this registry. An unavailable catalog version returns CONTENT_CATALOG_VERSION_UNAVAILABLE and leaves the original save untouched; there is no silent archetype remap. The initial registry retains placeholder_content_v1. Future catalog releases must add an immutable version entry before they can replace the current one.


## Six-district authored catalog v2 and persisted region provenance — 2026-12-24

Added data/p2_authored_macro_catalog_v2.json. It includes all six district families, three core topology constraints, the southern expansion interface, six stable placeholder landmarks and a separately versioned/hash-protected district-region catalog. Region polygons are explicit 112×112 world-unit regions aligned to the 120-unit core anchor spacing; the site-generation policy is explicit (12-unit frontage spacing, 2.5-unit road half-width, 2-unit setback, 512-site hard budget). These are initial sample authoring parameters, not measured final density or city scale.

P2WorldPersistence schema v5 persists this exact region catalog; P2WorldSession can regenerate candidate sites and seeded compositions after restore. The v2 catalog is now the explicit startup loader target. Schema v1/v2/v3 migration preserves existing saves with an empty region catalog and does not regenerate old worlds.


## Six-family city content generation — 2026-12-24

The v2 authored catalog is the active startup asset. Its region catalog now specifies: 12-unit frontage spacing, 2.5-unit road half-width, 2-unit setback, 10×8-unit parcels, 36-unit local-street spacing, 24-unit local-street spur length, 3.5-unit local road width, 2048 candidate-site attempts and 512 local-street attempts. These are explicit initial sample policy values. Parcel geometry is rejected when it escapes its district polygon, overlaps another parcel, or intersects a generated local-street corridor. The local street network is deterministic and connected to the authored macro road graph; all outputs are versioned and hashed.

P2WorldSession.compose_district_content regenerates the complete content from the persisted macro model and exact region catalog after restore. P2ChunkSceneRuntime accepts the full district-content envelope, verifies its derivation against the stored macro/catalog and caches the validation hash before chunk materialization.


The authored region catalog is carried as a separately hashed record inside the v5 manifest. The manifest inventory also covers every generated local street and district composition through the site-generation and world-composition hashes; chunk projection revalidates the full envelope against the stored macro model and region catalog before materialization.


## Current P2-B completion record — 2026-12-24

The main scene's `P2StartupBootstrap` validates the placeholder content catalog, creates a new six-family authored world only when the save file is absent, waits for the player restore path when a save exists, and refuses to replace an existing save after restore failure. Once a valid session exists it composes deterministic district content, creates `P2ChunkSceneRuntime`, supplies the authored district regions and archetype scenes, and starts bounded streaming. The runtime materializes clipped district-family surface meshes, macro road segments, landmarks, parcel placements and local-street spurs. Save restore uses exact catalog version/ID resolution. This closes P2-B source integration; collision/navigation and final art remain outside the P2 source gate. Tests are authored but not executed.


## Startup/restore ordering handshake — 2026-12-24

A main-scene lifecycle audit identified an ordering race: the bootstrap and player both resumed after process_frame, so startup runtime initialization could observe no active session before the player's SaveManager restore had completed. The bootstrap now initializes immediately only when a new/restored session already exists; the player explicitly notifies it after SaveManager.load_game returns. Initialization is idempotently guarded against duplicate calls. Existing saves are therefore not treated as failed merely because restore has not yet run, and a failed restore still cannot trigger a replacement world. Source integration is readback-verified; Godot execution remains NOT RUN.


## Runtime readiness activation gate — 2026-12-24

The startup handshake now exposes an explicit world-runtime readiness state. It becomes true only after the initial chunk streaming/materialization pass succeeds; subsequent failed streaming passes revoke readiness until a successful pass recovers. Player physics is held while the P2 runtime is not ready, so a valid SaveManager session cannot become playable with an incomplete chunk runtime. The guard is optional in scenes that do not include the P2 bootstrap. Source integration and source-contract fixtures are present; Godot execution remains NOT RUN.


## Restore catalog-gate status reconciliation — 2026-12-24

The earlier checkpoint above stating that SaveManager supplied no catalog data is superseded by the later P2ContentCatalogRegistry integration: SaveManager now delegates restore-time lookup to the registry, which resolves the exact catalog version and archetype-ID set recorded by the stored macro. The registry currently retains the placeholder_content_v1 release. Missing versions/IDs still fail closed; no implicit remap is permitted.


The readiness state is coordinator-owned and participates in restore rollback checkpoints. SimulationClock does not advance while the P2 runtime is unready, so a failed startup cannot continue P1 fixed-step progression behind the blocked player. Scenes without an active P2 runtime retain the coordinator's default ready state unless the main-scene bootstrap explicitly closes the gate.


## Final startup sequencing correction — 2026-12-24

Runtime initialization is now performed exclusively from PlayerController's post-SaveManager callback. P2StartupBootstrap may create a new authored session during _ready when no save exists, but it never initializes chunk runtime before the player's save-restore attempt has returned. This removes reliance on sibling _ready/process_frame continuation order for both new and existing worlds. The bootstrap callback is idempotent; readiness remains closed until initial streaming succeeds.


## Save-artifact-aware first-world creation guard — 2026-12-24

First-world creation now occurs only when no active P2 session exists and none of the primary, backup or temporary SaveManager artifacts exists. A missing primary file with a surviving backup or interrupted temporary artifact therefore cannot trigger a fresh world that masks the recovery case. The existing SaveManager restore path remains responsible for primary/backup validation; if neither can restore, the P2 runtime stays unready and simulation remains gated. Source-contract fixture coverage was added; execution remains NOT RUN.


## Local-street generation v2 and district geometry QA — 2026-12-24

- P2-C site generation and local-street generation now carry explicit versions: site generation v2 and local-street generation v2. The local-street corridor is a true rectangle whose width axis follows the source-road tangent; its length follows the perpendicular spur direction. This corrects the earlier degenerate corridor and changes derived parcel rejection/placement accordingly.
- Local-street generation validates district polygons before processing: finite coordinate pairs, nonzero edges/area, no repeated/adjacent-backtracking vertices, no collinear overlaps and no self-intersections. Concave containment checks test complete edges, not only vertices or sample points.
- P2-D chunk projection accepts only the exact current local-street generation version. Python and GDScript use the same version constant and provenance/hash contract; stale v1 derived geometry fails closed rather than being rendered as if it were current.
- Python and Godot fixtures now cover generated corridor width/length/area, containment, malformed polygon rejection, exact version projection and stale-version rejection. These tests are authored/read back but latest-head execution remains NOT RUN.
