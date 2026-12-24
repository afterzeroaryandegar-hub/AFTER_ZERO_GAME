# AFTER ZERO — P2 Macro World Model Contract

**Status:** P2-B design baseline — DB-16 Option B approved 2026-12-23; implementation and runtime conformance not yet claimed.  
**Authority:** `P2_CITY_WORLD_CONTRACT.md`, `P2_ARCHITECTURE_DESIGN.md`, `P2_WORLD_DATA_CONTRACT.md`, `P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`, and approved DB-16 decision.

## 1. Approved authoring split

The macro world uses a hybrid authored/procedural model:

- Authored, versioned data supplies a compact set of district and landmark anchors, protected route constraints, and macro composition rules.
- The generator deterministically constructs the connecting road graph, secondary streets, parcel/block structure, and local macro detail from the world seed.
- Authored anchors constrain and guide generation; they do not constitute a complete hand-authored city map.
- Chunk generation later materializes local content from the validated macro model. Chunk boundaries never define district boundaries or independently invent global roads.

This contract does not approve numeric city footprint, district count/density, chunk dimensions, road widths, block sizes, building counts, or a final landmark/art catalog. DB-17 and relevant engineering benchmarks remain open.

## 2. Data ownership and versioning

The macro model is immutable generated base data for a world identity. It contains no live Godot Nodes, Resources, scene paths as identity, runtime object references, or mutable gameplay state.

Required version axes remain independent:
- `world_seed`: exactly 16 bytes / 32 lowercase hexadecimal characters.
- `generator_version`: macro and procedural generation semantics.
- `content_catalog_version`: stable district/landmark/archetype identifiers and authored catalog meaning.
- `macro_schema_version`: serialized macro-model structure.
- `rng_derivation_version`: canonical stream derivation semantics.

The authored anchor/constraint catalog must have a stable catalog version and canonical content hash. A catalog change that affects anchor identity, constraints, topology, or generated placement requires an explicit compatibility/version decision; it must not silently reinterpret an existing world's stored macro snapshot.

## 3. Logical model

### 3.1 MacroWorldModel

Required logical fields:
- `world_id`, `world_seed`, `generator_version`, `content_catalog_version`;
- `macro_schema_version`, `authored_catalog_version`, `authored_catalog_hash`;
- `macro_revision`, `coordinate_frame_id`;
- `districts[]`, `landmark_anchors[]`, `road_nodes[]`, `road_edges[]`;
- `expansion_anchors[]`, `protected_constraints[]`;
- `generation_provenance`, `canonical_model_hash`.

All arrays are serialized in canonical stable-ID order. Maps/dictionaries must be canonicalized before hashing or comparison.

### 3.2 Authored district anchor

Each anchor defines:
- stable `anchor_id` and `district_id`;
- district family from the approved catalog;
- world-global X/Z anchor or bounded anchor region;
- orientation/extent constraints where needed;
- allowed and forbidden adjacency tags;
- landmark references and road-access requirements;
- optional authored placement/shape constraints, not a fully painted street layout.

Anchor positions use the world-global coordinate frame. They are not snapped to chunk boundaries.

### 3.3 Protected route constraint

A constraint defines:
- stable `constraint_id`;
- start/end anchor references or a required corridor region;
- road class/access semantics;
- allowed corridor/bounds and forbidden regions;
- connectivity requirement and stable priority;
- explicit failure policy.

Constraints are hard or soft, never ambiguously both:
- **Hard:** generation must satisfy the constraint or fail with a typed diagnostic; no silent omission or fallback that changes city identity.
- **Soft:** generator may choose a deterministic compliant alternative and must record the resolved result/provenance.

No constraint may rely on dictionary iteration order or nondeterministic floating-point tie-breaking.

### 3.4 Generated road graph

- `RoadNode`: stable ID, canonical world X/Z position, node role/tags, connected edge IDs.
- `RoadEdge`: stable ID, endpoint IDs, road class, direction/access flags, canonical polyline/control-point data, district/constraint references, expansion/continuation flags.
- Graph topology is global. Chunk-local road geometry is derived by clipping global edges against chunk bounds using one documented half-open boundary convention.
- Every edge endpoint must resolve; adjacency must be symmetric; duplicate IDs, zero-length invalid edges, dangling references and unapproved crossings fail validation.
- Major-road identity and geometry must be independent of chunk request order.

### 3.5 Expansion anchors

Southern expansion anchors reserve deterministic continuation interfaces for future world extension. They are stable macro features, not promises of a particular map size or a loaded neighboring region.

## 4. Initial macro composition invariants

The first P2-B validation macro must satisfy:
1. Residential district anchor(s) occupy the west-side conceptual region.
2. Commercial district anchor(s) occupy the east-side conceptual region.
3. Industrial district anchor(s) occupy the north-side conceptual region.
4. Southern expansion anchors exist and remain available for future exits/expansion.
5. Required initial districts are connected through the global road graph.
6. Each required district has valid road access under its authored access constraints.
7. At least one meaningful alternate route exists between required district pairs when the authored constraints permit it; exact redundancy thresholds are not fixed here.
8. District and landmark identities remain stable across chunk load order and unrelated subsystem RNG draw-count changes.
9. Macro topology is reproducible for identical world seed, generator version, authored catalog version/hash and canonical inputs.
10. Invalid or contradictory hard constraints fail closed with deterministic diagnostics; the generator must not silently drop a required district or route.

The directional layout is conceptual and does not specify distances, footprint, or proportions.

## 5. Deterministic generation stages

1. Validate world identity, version axes and authored catalog hash.
2. Canonicalize authored anchors, constraints and stable catalog records.
3. Derive the independent `district_macro` stream using the approved SHA-256/xoshiro128** stream contract.
4. Place/resolve district anchors and bounded regions under authored constraints.
5. Derive the independent `road_topology` stream; generate candidate graph topology and connective corridors.
6. Resolve hard constraints first, then soft constraints with deterministic priority/tie-break rules.
7. Generate secondary streets and parcel/block macro structure using separately named streams.
8. Validate graph connectivity, district access, expansion interfaces, stable IDs, bounds, crossings and canonical ordering.
9. Canonically serialize/hash the complete model and record generation provenance.
10. Publish the immutable model only after all validation passes.

No shared mutable global RNG is allowed. Stream keys are stable domain names, not class names, file paths or scene-node paths. Generation output must be byte-equivalent regardless of candidate iteration order, chunk request order, worker scheduling, retries or logging.

## 6. Failure semantics

Generation returns either:
- a complete validated `MacroWorldModel`; or
- a typed failure containing stable error code, implicated anchor/constraint IDs and deterministic diagnostic context.

Partial macro models must never be published as valid worlds. A failed regeneration must not overwrite an existing stored macro snapshot. Loading an existing world validates/restores its stored snapshot or follows an explicit versioned migration/incompatibility path; it must not silently regenerate a different city.

## 7. Required independent fixtures

| Fixture | Assertion |
|---|---|
| MAC-001 | Identical canonical inputs and seed produce byte-identical macro model and hash. |
| MAC-002 | Changing only the world seed changes procedural output while preserving required authored anchors/constraints. |
| MAC-003 | Authored catalog hash/version mismatch is rejected or routed through explicit compatibility handling. |
| MAC-004 | West residential, east commercial, north industrial and southern expansion invariants hold. |
| MAC-005 | All required districts are reachable in the global road graph. |
| MAC-006 | Required district road-access constraints are satisfied. |
| MAC-007 | Hard-constraint contradiction returns deterministic typed failure; no partial model is published. |
| MAC-008 | Soft-constraint resolution is deterministic and records the selected alternative. |
| MAC-009 | Stable IDs are unique, canonical and independent of array/dictionary insertion order. |
| MAC-010 | Changing road stream draw count does not perturb district anchor stream output. |
| MAC-011 | Graph endpoints, adjacency references and edge geometry are internally consistent. |
| MAC-012 | Global road edges clip into adjacent chunk regions without gaps or duplicate boundary ownership. |
| MAC-013 | Chunk request/load order does not alter macro graph or seam connectors. |
| MAC-014 | Repeated generation, cancellation/retry and serial/parallel execution yield equivalent output. |
| MAC-015 | Existing stored macro snapshot is never silently replaced by current-generator output. |
| MAC-016 | Canonical serialization and SHA-256 hash are stable for the same model. |

These fixtures are specified, not executed. Python/reference structural checks may be added before Godot runtime is available; engine parser, scene integration, runtime generation, navigation and performance acceptance remain unverified.

## 8. P2-B implementation boundary

P2-B may now implement the data-only authored catalog, macro model records, deterministic graph-generation stages, validators and engine-independent golden fixtures under this contract.

P2-B must not:
- choose DB-17 numeric city footprint/density without comparative evidence;
- choose DB-04 physical chunk dimensions by assumption;
- implement P3 zombie ecology or P4 community behavior;
- let chunk-local generation own global road topology;
- add a second gameplay clock;
- publish a partially valid macro model;
- claim Godot/runtime acceptance without executing the required environment-backed tests.

## 9. Status

DB-16 Option B is APPROVED. This document establishes the P2-B macro data/validation baseline. P2-A remains IN PROGRESS until its separate source-integration and evidence gates are met. P2-B runtime implementation and all MAC fixtures remain NOT RUN / NOT VERIFIED at document creation.


## 10. Engine-independent reference prototype — 2026-12-23

Added `tools/validation/p2_macro_world.py` and `tools/validation/test_p2_macro_world.py`.

The reference prototype implements typed anchor/constraint records, canonical JSON and stable IDs, the approved SHA-256/xoshiro128** named-stream initialization, deterministic abstract road-graph construction, seed-dependent route geometry, stable adjacency, hard-constraint fail-closed behavior, canonical model hashing and validation. Its included authored catalog uses abstract layout units solely for conformance fixtures; it does not approve production city dimensions or density.

The 16 unittest cases map to MAC-001..MAC-016 at reference-contract level. Important limits: MAC-012/013 currently prove that the macro model is independent of a simulated chunk-request ordering; actual geometric clipping/seam ownership is not implemented. MAC-014 currently proves deterministic retry equivalence, not parallel execution. Soft-constraint recording is covered, but a full alternative-corridor optimizer is not implemented. Landmark catalog, secondary-street hierarchy, parcels/blocks and Godot scene/navigation integration remain future implementation work.

**Evidence status:** source-level Python prototype and fixture implementation added. The exact committed files must be run in the target checkout before their results are treated as verified. No Godot 4.8 parser/import, GDScript parity, runtime, navigation or performance acceptance is claimed. P2-B is IN PROGRESS; P2-A remains IN PROGRESS.


## Reference prototype expansion — 2026-12-24

The engine-independent macro reference in `tools/validation/p2_macro_world.py` has been strengthened beyond the initial graph skeleton:

- Authored anchor/constraint catalogs are canonicalized before hashing; a supplied catalog-hash mismatch fails closed.
- The three required district anchors are validated exactly once, with deterministic connectivity and a cycle/alternate route when no authored soft corridor explicitly prohibits that direct pair.
- Hard route contradictions fail closed. Soft prohibited corridors are not materialized as direct edges; a deterministic shortest alternate edge path is recorded in the resolved constraint record.
- Road edge IDs are derived from canonical endpoint identity. Authored constraints are linked back to their stable edge IDs; node adjacency is validated in both directions. Provenance, graph ordering, endpoint geometry, duplicate IDs, expansion connectivity and model hash are checked.
- A canonical macro snapshot codec now serializes the complete model and restores it only after strict envelope/schema/canonical-byte/hash validation. Existing stored bytes are independent of later generation attempts.
- MAC-012/013 reference fixtures now exercise actual polyline-to-chunk geometric clipping and seam connector identity using the shared DB-04 geometry helper, including request-order invariance. This remains Python geometry validation, not Godot mesh/Navigation behavior.
- The committed Python fixture file now contains 19 test methods. It is authored/read back but has NOT been executed in this turn. MAC-014 still proves deterministic retry equivalence only; parallel execution remains unverified. Landmark catalog, full secondary-street/parcel authoring, Godot generator parity, SceneTree/navigation integration and performance remain open. No city footprint/density or chunk dimensions have been selected.


## GDScript macro implementation checkpoint — 2026-12-24

Added `scripts/p2_macro_world.gd` as a pure-data GDScript implementation of the initial three-district macro graph and canonical snapshot codec. It consumes the shared `P2SeedRng` named stream implementation; canonicalizes authored anchors/constraints; validates catalog hashes, required directional anchors, hard/soft route semantics, stable road IDs, edge-to-constraint references, symmetric adjacency, endpoint geometry, provenance and model hash; and supports strict canonical snapshot serialization/restoration. Fixture coordinates remain explicitly abstract and are not production city dimensions.

Added `tests/p2_macro_world_test.gd` with 16 assertions for deterministic output, seed-dependent route geometry, catalog mismatch, hard fail-closed behavior, soft alternate paths, insertion-order stability, graph consistency and snapshot tamper/framing checks. The GDScript and tests are written/read back but NOT RUN. The Python reference and GDScript implementations are intended to share the same logical algorithm and named RNG contract; exact byte/hash parity still requires execution. The GDScript implementation currently covers the initial macro graph only: full secondary-street/parcel templates and authored landmark catalog remain open, as do parallel equivalence, Godot navigation/scene integration and performance. DB-17 and DB-04 physical chunk dimensions remain unselected.


## Secondary district-family topology extension — 2026-12-24

The macro generator now accepts additional authored anchors for the `medical`, `military`, and `outskirts` families alongside the required residential-west, commercial-east, and industrial-north core. Each secondary district anchor is attached to the nearest already-connected district anchor using Manhattan distance and a stable anchor-ID tie-break; the connector has the explicit `district_connector` road class. Secondary anchors participate in the canonical authored-catalog hash, macro model hash, district references, road graph and landmark district-reference validation.

The original three-district connected sample and its alternate-route requirement remain the core acceptance fixture. Secondary district counts, coordinates, region boundaries and density remain authored inputs; the generator does not invent them. Python and GDScript conformance fixtures cover all six family types and connected secondary anchors, but the suites have NOT RUN.
