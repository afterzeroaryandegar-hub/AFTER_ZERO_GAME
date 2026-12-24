# AFTER ZERO — P2 Chunk Dimension Benchmark Plan

**Status:** DB-04 source baseline selected as 40×40 world units for P2ChunkScalePolicy v1; Godot runtime calibration and target-device performance acceptance remain pending  
**Date:** 2026-12-23  
**Authority:** `P2_DECISION_BENCHMARK_REGISTER.md`, `P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`, `P2_MACRO_WORLD_MODEL_CONTRACT.md`

## 1. Decision boundary

DB-04 selects the horizontal physical extent of a chunk (X width and Z depth). The world-global X/Z origin and signed integer coordinate mapping are already defined by DB-05; mathematical floor and half-open ownership remain mandatory. Chunk dimensions must not define district boundaries or global road topology.

A candidate value is a benchmark input only. It is not a product decision, default, or approved world scale. No candidate may be promoted to production solely from static geometry counts.

## 2. Source-backed screening

Current source geometry in `scenes/neighborhood_blockout.tscn` includes:
- one road footprint: 40 × 5 world units;
- two sidewalk footprints: each 40 × 1.1;
- three building footprints: each 7 × 6;
- several small props, trees, a lamp pair and one vehicle.

The selected footprints occupy a compact envelope of approximately 40 × 30 world units. The macro reference catalog in `tools/validation/p2_macro_world.py` places three district anchors at normalized abstract coordinates (-8,0), (8,0), (0,8), with a southern expansion anchor (0,-8). Its source explicitly labels these as abstract fixture units, not production scale. Neither source defines a representative city block or a calibrated conversion between macro units and scene units.

A standard-library half-open AABB/grid screen over the road, sidewalks, three building footprints, three tree canopies and the vehicle gives:

| Square candidate (world units) | Occupied chunk cells | Object-to-chunk references | Objects spanning more than one cell |
|---:|---:|---:|---:|
| 10 × 10 | 16 | 30 | 6 |
| 15 × 15 | 11 | 26 | 8 |
| 20 × 20 | 4 | 13 | 3 |
| 40 × 40 | 4 | 13 | 3 |
| 80 × 80 | 4 | 13 | 3 |

These are deterministic geometric bookkeeping counts, not measured memory, CPU, instantiation, Navigation, streaming, or save costs. They also depend on treating selected visible footprints as independent AABBs; they do not include every scene node or runtime object. The 20/40/80 candidates become indistinguishable in this small, origin-centered sample. This is evidence that the present blockout cannot discriminate among plausible larger chunk sizes—not evidence that 20, 40, or 80 is best.

## 3. Required representative fixture before selection

Build one common, deterministic 3-district sample under the approved DB-16 authoring split:
- residential west, commercial east, industrial north, and southern expansion interfaces;
- multiple connected road classes, intersections, alternate routes, sidewalks, block/parcels and representative building footprints;
- content extending across positive and negative X/Z coordinates and across several candidate chunk boundaries;
- identical geometry, density, seed, generator/catalog versions and persistent mutation set for every candidate;
- fixed test paths crossing chunk seams, including dynamic entity boundary crossings;
- low, typical and stress content-density variants without changing the underlying macro topology.

The fixture must use a documented world-unit convention. If scene units are not yet calibrated to intended physical scale, report the benchmark in world units and keep the physical/product-scale question open.

## 4. Candidate sweep

Use a rectangular sweep rather than assuming square chunks. Candidate dimensions are to be treated as experiment settings only. Start with a coarse set that spans smaller, medium and larger extents (for example 20×20, 40×20, 20×40, 40×40, 80×40 and 80×80 world units); revise the set if the representative fixture shows that it does not bracket meaningful seam and occupancy differences.

Do not encode these examples as defaults in production code. Record the exact candidate list and fixture hash before running a comparison.

## 5. Correctness and geometric measurements

For every candidate:
- verify global-to-chunk mapping with mathematical floor at negative coordinates and exact boundaries;
- clip global road edges with one documented half-open ownership convention;
- prove adjacent chunk pieces cover the source geometry without gaps, overlap ownership, duplicate stable IDs or missing connectors;
- verify district and road-graph connectivity is invariant under chunk partitioning and request order;
- count intersected chunks per primitive, unique occupied chunks, cross-boundary primitives, seam connectors and per-chunk object/reference counts;
- test entity movement and persistent ownership across chunk boundaries without transferring canonical ownership away from the world registry;
- compare save locality using the same logical record and mutation fixture; do not infer physical storage layout from geometry counts.

## 6. Engine/runtime benchmark requirements

When Godot 4.8 and representative target hardware are available, compare every candidate on the exact same fixture and build:
- generation-data time and allocations;
- scene instantiation and Navigation registration time;
- first-visible latency and frame-time median/p95/p99/worst case;
- peak memory and per-active/near chunk object counts;
- boundary traversal, streaming churn, cancellation and visible-gap behavior;
- save capture/load latency and bytes written for localized mutations.

Record OS, hardware, Godot version, renderer, build mode, warm/cold state, seed/version tuple, fixture hash, run count, raw outputs and commit SHA. A result from a different engine or hardware configuration must not be mixed into the same comparison.

## 7. Current disposition and limitations

- DB-04 selects 40×40 world units as the initial source baseline; runtime navigation/performance calibration remains pending.
- The initial blockout screening is static and engine-independent only.
- Godot 4.8 is unavailable in the current execution environment. Runtime generation, Navigation, scene instantiation, memory, frame-time and save/load measurements are NOT RUN.
- The macro reference prototype is abstract and does not yet implement geometric clipping or seam ownership. Its existing MAC-012/013 tests do not substitute for those checks.
- The representative fixture now distinguishes rectangular trade-offs; its results support an initial compromise but cannot certify runtime behavior.
- Final recommendation must be based on correctness first, then measured runtime/memory/streaming behavior, with product-scale consequences explained for approval.


## 8. First representative geometry sweep — 2026-12-23

A deterministic engine-independent fixture and runner were added:
- `tools/validation/p2_chunk_benchmark.py`
- `tools/validation/test_p2_chunk_benchmark.py`

The fixture contains residential west, commercial east and industrial north districts, a southern expansion connector, arterial/collector/local road polylines, parcel/building footprints and low/typical/stress object-density profiles. Its coordinates are deliberately abstract world units. The macro road layout is fixed across density profiles; only local detail counts change.

### Fixture identity

| Density | Canonical fixture SHA-256 | Rectangular objects |
|---|---|---:|
| Low | `8f8a9bbcb0774b3a8711d8850ce71569c1ada5c3f26d155b11a0a215044bac14` | 105 |
| Typical | `c438e64876718f316115277b7784b6ac11be582ec3a3f8fe195fd0302c4c6e63` | 168 |
| Stress | `727fd4328c5363d85ba68f3af2d837ede9b58ef15d5748d7753470cdbc6a944b` | 294 |

### Typical-density candidate comparison

| Chunk X×Z | Occupied chunks | Object→chunk refs | Objects spanning chunks | Road seam crossings | Max object refs in one chunk |
|---:|---:|---:|---:|---:|---:|
| 20×20 | 128 | 573 | 125 | 81 | 9 |
| 40×20 | 88 | 481 | 125 | 61 | 13 |
| 20×40 | 84 | 473 | 117 | 64 | 12 |
| 40×40 | 54 | 421 | 89 | 35 | 19 |
| 80×40 | 34 | 333 | 81 | 27 | 30 |
| 80×80 | 18 | 271 | 63 | 21 | 35 |

### Stress-density pressure indicator

Maximum object references concentrated in a single chunk were 15, 22, 20, 32, 51 and 60 respectively in the same candidate order. This is a locality/concentration proxy only; it is not bytes, memory, CPU time, Navigation cost or an activation budget.

### Interpretation

- Smaller chunks increase occupied-chunk count, object references and road seam work.
- Larger chunks reduce those partition/connector counts but concentrate more objects into each chunk; the stress fixture makes that concentration visible.
- Rectangular candidates 40×20 and 20×40 differ, so width/depth should not be collapsed to a single square-size assumption.
- The current sweep now distinguishes geometric trade-offs, but it does not identify a winner. There is no validated conversion from fixture units to intended city scale, and no Godot 4.8 runtime, Navigation, scene-instantiation, memory, frame-time, streaming or save/load benchmark was possible.

### Automated verification

The 12 committed-fixture unit tests were run in a local Python environment and passed. Coverage includes negative-coordinate floor mapping, exact half-open rectangle ownership, cross-boundary rectangles, segment interval coverage, grid-line ownership, deterministic fixture identity, density-profile isolation, signed-world coverage, candidate sweep stability, road-network connectivity and invalid-dimension rejection.

This is engine-independent Python evidence only. It does not certify GDScript parity, actual road-graph topology in Godot, geometric mesh clipping, Navigation seam behavior, threaded execution or runtime performance. DB-04 remains OPEN and no candidate is approved.


## 9. Seam clipping and ownership hardening — 2026-12-23

The geometry runner now exposes clipped segment pieces with source road ID, source segment index, deterministic piece order, chunk owner, source parameter interval, exact reconstructed endpoints and stable seam connector identifiers. Ownership remains single-valued per positive-length interval; adjacent pieces share an endpoint and connector identity rather than duplicating segment length. A corner crossing may carry both X- and Z-grid seam identifiers.

Additional committed fixtures cover diagonal corner crossings, tangent/grid-corner contact, zero-length input, endpoint reconstruction, adjacent interval continuity, seam identity agreement and repeatability. These tests are geometry-policy checks only; they do not prove Godot mesh clipping, Navigation linking, road graph semantics or runtime behavior.

The ownership policy is explicit: positive-length segment intervals are assigned by their midpoint using mathematical floor; a segment lying exactly on a grid line is assigned to the positive-side cell on that axis. Rectangle ownership remains half-open. This asymmetry is intentional and must be preserved consistently by any future GDScript implementation. Zero-length segments produce no owned road piece and must be handled as invalid/degenerate source geometry by the producer.

DB-04 remains OPEN. The new clipping representation improves correctness evidence but supplies no physical-scale or performance winner.


## Seam identity continuity correction — 2026-12-23

Static review found that connector IDs included the source polyline segment index. That made two adjacent segments of the same road produce different connector IDs at a shared grid-boundary vertex, even though their geometry touched. The implementation now keys seam identity by road ID, seam axis/grid index and the coordinate along the seam, independent of source segment index. A regression fixture covers adjacent source segments meeting on a chunk-grid vertex. This correction is committed, but the exact committed suite has not been executed in this environment; it is not reported as passing. DB-04 remains OPEN and Godot Navigation/Mesh behavior remains unverified.


## Current verification reconciliation — 2026-12-23

A source inventory of the current committed `test_p2_chunk_benchmark.py` identifies **17 test methods**. The previously recorded 12/12 PASS refers to an earlier suite revision and must not be interpreted as verification of the current 17-test revision. The exact current committed suite has not been executed from a checkout in this environment.

An independent deterministic Python screening run exercised 100,000 generated non-degenerate line segments for interval coverage, monotonic partitioning and positive-length ownership; a separate 5,000-case adjacent-polyline endpoint experiment found matching seam connector sets at shared grid vertices. These are independently reconstructed checks, not execution of the committed module or its unittest suite.

Static source review of `scenes/neighborhood_blockout.tscn` confirms dimensions are authored as Godot spatial units (for example, a 40-unit road and 7×6-unit buildings), but the project contracts do not establish a validated conversion from those units to intended real-world scale. The existing blockout therefore cannot calibrate chunk dimensions for the full city. The macro fixture also remains explicitly abstract.

**Disposition unchanged:** DB-04 OPEN; no physical chunk dimensions approved. Godot 4.8 runtime, Navigation, scene-instantiation, memory, frame-time, streaming and save/load measurements remain NOT RUN.


## Source-scale audit extension — 2026-12-23

A broader source inventory checked the main gameplay scene, player controller, neighborhood blockout, P2 architecture and product/decision contracts. It found a useful **gameplay-relative scale anchor**, but not a physical-world calibration:
- The player collision capsule is 1.8 Godot spatial units high; the authored player mesh is approximately human-proportioned but is stylized and has no documented real-world calibration.
- Player movement speed is 4.5 spatial units per simulation second; interaction/attack ranges are authored as 2.0–3.5 units.
- The main camera is orthogonal with size 18.0; this is a presentation/framing parameter, not a city-scale definition.
- The current neighborhood scene still contains a single 40×5 road, 40×1.1 sidewalks, and three 7×6 building footprints. The main ground is 40×40 units.
- The repository contains no P2 macro generator, production city scene, chunk streamer, or world-scale calibration record. P2 architecture explicitly leaves physical chunk dimensions open pending building/Navigation seam prototypes and benchmark evidence.

These values establish internal relative proportions and can support a later traversal/readability fixture, but they do **not** prove that one spatial unit equals one metre or any other real-world distance. Treating the 1.8-unit player capsule as a real human height would be an unapproved assumption. Keep all current DB-04 candidate comparisons in abstract/world units and do not convert them to metres.

### Calibration evidence required before physical-scale approval
1. Product owner confirms a reference traversal experience (e.g. intended travel duration between the initial districts), without choosing chunk dimensions by implication.
2. A representative authored 3D sample establishes consistent player, door, vehicle, sidewalk, road-lane and building proportions in the same coordinate convention.
3. A deterministic macro fixture maps those proportions into connected districts and multiple chunk boundaries, with both positive and negative coordinates.
4. Candidate chunk widths/depths are compared for geometry/seam correctness and per-chunk object concentration; Godot 4.8 runtime then measures instantiation, Navigation, memory, frame-time, streaming and save/load on the same fixture.

**DB-04 disposition unchanged:** no metre conversion, physical city scale or chunk dimensions are approved. Relative gameplay anchors are source-observed only; runtime calibration and engine measurements remain NOT RUN.


## Reference-scale compatibility audit — 2026-12-23

The existing authored MVP scenes were cross-checked for dimensions that could serve as a provisional human-scale reference. Findings:
- Main player collision capsule: 1.8 units high, radius 0.35; movement speed 4.5 units/s; interaction ranges 2.0–3.5 units.
- The player visual mesh is not a reliable calibration object: its torso capsule is only 1.05 units high and the assembled stylized mesh hierarchy does not align cleanly with the 1.8-unit collision capsule. Do not infer human height from this mesh.
- Independent authored humanoid references are closer to human scale: doctor body capsule 1.75 units with head centered at 1.85; zombie collision capsule 1.8 units.
- Built environment references are broadly compatible with metre-like units: door visual 1.0×1.9 units, road 5.0 units wide, sidewalk 1.1 units wide, streetlamp 3.8 units high, abandoned car body 2.0×4.0 units, safehouse footprint about 5.0×4.0 units, neighborhood buildings 7.0×4.0×6.0 units.
- These are authored proxy/blockout dimensions, not measured real-world objects or approved production dimensions. The small 5-unit road and 7×6-unit buildings may be stylized/prototype proportions and need an art/design pass before they are treated as final scale truth.
- Godot does not force a universal real-world metre mapping; 1 unit = 1 metre is a project convention. The source dimensions are compatible with that convention, but they do not prove that the original author intended it.

### Technical recommendation (not yet approved)
Adopt **1 Godot world unit = 1 metre** as the project coordinate convention, because the independent door, humanoid, vehicle, road and lamp proxies are mutually plausible under that mapping and it gives the team a clear, interoperable reference. Treat current blockout dimensions as provisional content, not immutable scale authority. Before promoting this convention to an approved product/architecture decision, run a focused authored-scene calibration pass: align player visual/collision proportions, check door/vehicle/building clearances and road cross-section, then verify camera framing and traversal feel in Godot 4.8. No chunk dimension should be selected from this recommendation alone.

**Disposition:** the 1 unit = 1 metre convention is APPROVED. DB-04 remains OPEN for physical Chunk-dimension selection; all benchmark candidate dimensions remain experimental world-unit inputs. Godot 4.8 visual/runtime calibration remains NOT RUN.


### Complete authored-geometry inventory — 2026-12-23
A recursive source-tree inventory found exactly 9 `.tscn` scenes and **no imported 3D model assets** (`.glb`, `.gltf`, `.fbx`, `.obj`, `.blend`, `.dae`), and no `.tres` resources. All current 3D scale evidence is therefore hand-authored primitive proxy geometry, not production art or externally calibrated models. Additional props are consistent with a metre-like convention (crate ≈0.95×0.72×0.8; hazard visual 1.6×0.35×1.6; pickup visual 0.65 cube; water source diameter 0.84 and height 0.55). This strengthens internal consistency but does not independently establish intended real-world scale. The main player visual/collision mismatch remains a calibration issue. No door collision/interactive doorway clearance, stair geometry, multi-floor building, or production vehicle asset exists in the current scene inventory. **Approved convention:** 1 Godot world unit = 1 metre. Keep proxy dimensions provisional and calibrate in Godot 4.8. DB-04 remains OPEN for Chunk-dimension benchmarking; no chunk size selected.


### DB-04 scale convention approval — 2026-12-23
**APPROVED by product owner:** 1 Godot world-space unit = 1 metre. This is the project's coordinate-scale convention. Existing authored primitive dimensions remain provisional proxy content and are not certified production measurements. Godot 4.8 runtime calibration has NOT RUN; player visual/collision alignment and physical clearances still require calibration. This approval does not select a Chunk dimension: candidate Chunk sizes remain experimental and must be benchmarked before selection. DB-04 remains OPEN only for the physical Chunk-dimension decision/benchmark; the reference-scale convention itself is APPROVED.


## 8. Metric interpretation correction — 2026-12-23
The reference evaluator previously combined instantiable local content with district-boundary and parcel-hierarchy rectangles in the aggregate object-to-chunk reference count. That aggregate is retained for compatibility but is **not** a runtime object-count estimate. The evaluator now also reports building/prop references and cross-chunk counts separately from district/parcel metadata, with per-kind breakdowns. Compare these separated values when interpreting geometric workload. Road-piece and seam counts remain geometry-only proxies. This does not measure Navigation, scene instantiation, memory, frame time, streaming churn or persistence cost.

The representative fixture now exists in code and spans three authored-intent district families plus southern expansion, negative/positive coordinates and three density profiles. The candidate sweep is still only a deterministic geometric screen. The exact committed unittest suite has not been executed in this environment; changes require local test execution when repository checkout/runtime access is available. Godot 4.8 runtime measurements remain NOT RUN.


## 9. DB-04 initial baseline selection — 2026-12-24

The first playable P2 source baseline selects 40×40 world units through P2ChunkScalePolicy v1. It is the balanced middle candidate in the representative geometric sweep: typical density records 54 occupied chunks, 421 object-to-chunk references, 89 cross-chunk objects and 35 road seam crossings; stress density reaches 32 maximum references in one chunk. The 80×40 alternative reduces total partition work but concentrates up to 51 references in one stress chunk, while 20×40 increases seam and reference work. The 40×40 choice is therefore a documented engineering compromise, not a runtime performance claim. Godot 4.8 Navigation, instantiation, memory, frame-time, streaming and save-locality measurements remain NOT RUN and may justify a future versioned change.


## Current DB-04 disposition reconciliation — 2026-12-24

The latest decision register selects 40×40 world units as P2ChunkScalePolicy v1 for the first playable source baseline. This supersedes earlier sections in this plan that state no candidate has been selected. Selection is an engineering baseline informed by the representative fixture's seam/reference versus per-chunk concentration trade-off; it is not a measured performance winner or final product-scale approval. Godot Navigation, scene-instantiation, memory, frame-time, streaming-churn and save/load calibration remain NOT RUN and are release acceptance gates.


## Latest source-baseline note — 2026-12-24

The selected 40×40 world-unit baseline is wired into the P2 chunk scale policy and the streaming/materialization limits are documented in the P2-D contract. It is an initial engineering baseline, not a measured performance winner. Earlier statements in this plan that DB-04 remains open for choosing a source baseline are historical; runtime calibration remains open.
