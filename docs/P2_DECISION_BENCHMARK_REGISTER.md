# AFTER ZERO — P2 Decision and Benchmark Evidence Register

**Status:** DB-01–DB-20 source/design decisions and P2-A–P2-G connected-sample implementation are recorded; Godot runtime and performance measurements remain pending.  
**Date:** 2026-12-23  
**Authority:** P2 City World Contract, P2 Architecture Design, P2 World Data Contract, P1 State/Clock Contract, Technical Architecture Plan and approved product decisions.

## 1. Decision policy

This register prevents provisional prototype settings from becoming accidental production decisions.

- Separate product choices (user-visible scale/behavior) from engineering choices (data structures/algorithms) and measured implementation budgets.
- Use deterministic synthetic fixtures and representative authored 3D sample content; do not use paid tools, services, assets, APIs or hosted compute.
- Record engine version, hardware, OS, renderer, build configuration, scene/fixture hash, seed, generator/content version, warm/cold cache state, run count, raw results and commit SHA for every benchmark.
- Compare alternatives under identical fixtures. Report median, p95/p99 where meaningful, peak memory, worst-case behavior and correctness failures; do not select from a single best run.
- A performance result never overrides determinism, persistence integrity, no-data-loss, stable-ID, or P1 clock invariants.
- If the required Godot 4.8 runtime or minimum target hardware is unavailable, mark the benchmark NOT RUN / ENVIRONMENT-BLOCKED. Static estimates are not benchmark evidence.
- Existing approved platform target remains 40 FPS floor / 50 FPS preferred on the known minimum target; this is an acceptance target, not a measured result. Do not lower it silently.

## 2. Decision register

| ID | Open decision | Candidate alternatives (not approvals) | Evidence / benchmark required | Decision owner / gate |
|---|---|---|---|---|
| DB-01 | Seed width, signedness and canonical encoding | CLOSED (logical contract): 128-bit seed as 16 bytes / 32 lowercase hex chars; canonical length-prefixed encoding | `P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`; GDScript serialization and golden-vector fixtures remain required | P2 technical; before P2-B generator |
| DB-02 | PRNG algorithm and stream derivation | CLOSED (logical contract): xoshiro128** with SHA-256 domain-separated named streams | `P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`; GDScript implementation, golden vectors and cross-platform fixtures remain required | P2 technical; before P2-B |
| DB-03 | Macro graph persistence | CLOSED (logical contract): store canonical immutable macro snapshot per world, with generator provenance and integrity hash | Snapshot size and serialization/recovery benchmarks remain required; load never silently regenerates an existing macro world | P2 technical; before P2-D save contract |
| DB-04 | Chunk physical dimensions | CLOSED (initial geometry baseline): 40×40 world units; runtime calibration remains pending | balanced seam/reference counts versus stress-case per-chunk concentration; Godot navigation/performance remains unmeasured | P2-D baseline; runtime acceptance before release |
| DB-05 | Chunk coordinate/origin policy | CLOSED (logical contract): world-global X/Z grid anchored at (0,0), signed integer chunk coordinates and mathematical floor | `P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`; precision/navigation integration remains required; chunk size stays DB-04 | P2 technical; before P2-B |
| DB-06 | Chunk lifecycle scheduling | CLOSED (initial policy): budgeted main-thread lifecycle first; workers only for pure data after thread-safety and byte-equivalence proof | Frame-time/memory benchmark decides when safe worker execution is justified; SceneTree mutation stays on main thread | P2 technical; before P2-D |
| DB-07 | Scene instantiation budget | CLOSED (initial source policy): at most 128 materialized scene nodes per chunk, at most 24 active chunks, and at most 2 chunk activations per streaming pass | frame-time p95/p99, first-visible latency and navigation registration remain unmeasured; cap is fail-closed, not a frame-time claim | P2-D/P2-G source baseline |
| DB-08 | Persistent entity ownership | CLOSED (logical contract): world-level authoritative entity registry; chunks hold derived spatial indexes only | `P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md`; implementation/performance acceptance remains required | P2 technical; before P2-D |
| DB-09 | Persistence layout | CLOSED (v1 physical layout): one canonical P2 world snapshot embedded in the atomic SaveManager save artifact, with temp verification and last-known-good backup rotation; no journal | write amplification and save/load latency remain runtime measurements; split/journal migration only if evidence justifies it | P2-A v1 persistence contract |
| DB-10 | Integrity protection | CLOSED (logical algorithm): SHA-256 per canonical record plus canonical sorted manifest inventory root | `P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md`; runtime cost, incremental verification and platform recovery tests remain required | P2 technical; before P2-D |
| DB-11 | Streaming load/unload hysteresis | CLOSED (initial source policy): 40×40 chunks, 60-unit enter / 80-unit release, 24 active-chunk cap, max 2 loads / 2 unloads per pass, deterministic priority and dirty/ownership/save/capture gates | churn/stutter and frame-time remain unmeasured; values are explicit engineering caps, not measured optima | P2-D source baseline |
| DB-12 | Distant simulation representation | CLOSED (framework contract): hybrid durable discrete events + domain-owned region aggregates + canonical unique entities | `P2_DISTANT_SIMULATION_CONTRACT.md`; P3/P4 semantics and parity/performance acceptance remain required | P2 with P3/P4 owners; before P2-E |
| DB-13 | Distant update cadence | CLOSED (initial source policy): event-driven wakeups, max 8 due events per pass and max 4 domain-owned catch-up steps per region pass | step duration remains domain-owned; runtime frame-time and P3/P4 production parity remain later-stage acceptance | P2-E source baseline |
| DB-14 | World event durable transport | CLOSED (source contract): producer mutation+outbox and consumer effect+inbox receipt commit atomically; at-least-once transport; queue/receipts persist in the canonical world snapshot embedded in SaveManager v8 | `P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md`; compaction, write amplification and runtime cost remain later measurements | P2 with P3/P4 |
| DB-15 | Day/night presentation curve | CLOSED (v1 source policy): 86,400,000,000 simulation microseconds per in-game day; normalized Curve 0.15 night / 0.50 dawn-dusk / 1.0 noon; renderer-only scalar adapter | readability, lighting art and renderer cost remain unmeasured; gameplay timing unchanged | P2-F source baseline |
| DB-16 | Macro layout authoring/procedural split | APPROVED: Option B — authored macro anchors/constraints + deterministic procedural connective road graph and local detail | P2-B macro fixtures: readability, route alternatives, seed variation, constraint satisfaction; approval recorded 2026-12-23 | Product owner approved; P2-B implementation authorized |
| DB-17 | District/landmark density and city scale | CLOSED for the P2 connected sample: six district families, 120-unit nominal core anchor spacing, 112×112 district regions, explicit 10×8 parcels and 36/24/3.5 local-street policy; full-city expansion remains later content scaling | route traversal, final art scale and full-city performance remain unmeasured; 1×/2×/3× profiles stay test-only | P2-B/P2-C source baseline |

### DB-17 comparative fixture note — 2026-12-24

`docs/P2_DB17_COMPARATIVE_FIXTURES.md` retains three normalized test-only profiles (1×, 2×, 3× abstract coordinate multipliers with matching provisional landmark-count multipliers). The selected P2 sample baseline is separately defined by the active v2 authored catalog. Comparative profiles are not production profiles or benchmark results. DB-17 is closed for the connected P2 sample; full-city scaling and performance remain later acceptance work.

| DB-18 | Save snapshot boundary | CLOSED (logical contract): coordinator-quiesced fixed-step boundary snapshot; mutation/event dispatch remain frozen through capture and durable commit | Defined in P2_RESTORE_COORDINATOR_CONTRACT.md; implementation fault-injection and latency measurements remain required | P1/P2 technical; implementation gate before P2-D |
| DB-19 | Generator/content compatibility policy | CLOSED (v1 policy): restore stored macro without regeneration; retain exact versioned content catalogs; never silently remap IDs; unavailable versions preserve the save and block activation | storage growth and long-term catalog maintenance remain operational review items | P2-B/P2-D compatibility contract |
| DB-20 | Recovery UX for incompatible/corrupt world | CLOSED (safety behavior): preserve source, try verified backup, otherwise block activation; never auto-reset/overwrite. Presentation and explicit user recovery flow remain product-open | no-overwrite tests, backup recovery, clarity of failure diagnostics | Product approval; before P2-D |

## 3. Benchmark protocol

### 3.1 Common fixture set

Create deterministic fixtures for:
- smallest connected residential/commercial/industrial sample with authored macro anchors;
- representative road intersections, district boundaries and cross-chunk seams;
- low/medium/high detail density variants using the same macro topology;
- persistent mutations, dynamic entities crossing chunk boundaries, and event queue load;
- distant regions with known consequential outcomes and a reference active-simulation result;
- save snapshots with small, typical and stress-case mutation/event counts.

Every fixture has a stable content hash and explicit world seed/generator/catalog versions.

### 3.2 Measurements

Capture as applicable:
- generation CPU time and allocations;
- scene instantiation and navigation registration time;
- frame-time distribution (median, p95, p99, worst observed) and dropped-frame count;
- peak resident memory and per-active/near/distant chunk memory;
- save capture, serialization, flush, verification, load, migration and recovery latency;
- bytes written per mutation and write amplification;
- number of active scene objects and navigation elements;
- event backlog size, dispatch latency in simulation time, replay/receipt storage;
- determinism hashes, seam/connectivity results, persistent-ID conflicts, state loss/duplication;
- distant simulation outcome parity against reference fixtures.

### 3.3 Execution discipline

1. Pin Godot 4.8 version, renderer and export/build mode.
2. Run on the declared minimum target and one representative mainstream configuration when available.
3. Separate cold-start/import from warm runtime measurements.
4. Use fixed seeds and at least enough repeated runs to characterize variance; record actual run count rather than inventing a universal count.
5. Include stress and failure injection: cancellation during generation, save interruption, corrupt chunk/event record, entity boundary transfer, and reload at event deadline.
6. Archive raw output and summarize median/tail latency; attach commit and fixture hashes.
7. Repeat after any architecture change that affects measured subsystem boundaries.

## 4. Decision evidence record template

For every closed DB item, record:
- decision ID and exact question;
- chosen alternative and rejected alternatives;
- product impact and compatibility consequences;
- fixture/content hash and seed/version tuple;
- Godot/renderer/hardware/build configuration;
- raw result location and summary statistics;
- correctness and failure-injection results;
- commit SHA and reviewer/approval;
- rollback/compatibility policy.

A decision is not closed by a prototype screenshot, a single timing, static reasoning alone, or a convenient default. User approval is required where the decision changes visible city scale, travel distances, district experience, recovery behavior or cost.

## 5. Current disposition

- DB-18 is implemented at source level: coordinator-quiesced snapshot boundary, staged restore, participant preparation, rollback checkpoint and runtime readiness are integrated. Fault-injection acceptance remains pending Godot execution.
- DB-01 through DB-20 decisions required for the P2 connected sample are selected and documented. P2-A through P2-G source implementations are integrated; latest-head Python execution and engine/visual/performance acceptance remain pending.
- DB-09 is CLOSED for the connected sample: one canonical P2 world snapshot is embedded in the atomic SaveManager v8 artifact; no separate journal or chunk-file store is implemented. Latency, write amplification and platform durability remain measurement gates.
- DB-04/07/09/10/11/13/15/16/17/19 source baselines are CLOSED for the P2 connected sample. Their runtime measurements or later full-city/product boundaries are explicitly identified in the table.
- DB-20 safety behavior is CLOSED at logical level: preserve source, try verified backup, then block activation; user-facing recovery wording and any explicitly confirmed destructive-reset UX remain open.
- Selected connected-sample engineering baselines are 40×40 chunk dimensions, 60/80-unit enter/release radii, 24 active chunks, 2 loads and 2 unloads per pass, 128 materialized nodes per chunk, 8 due events per pass, 4 region catch-up steps per pass, and the documented v2 six-district sample. These are approved source policies, not measured optima or final full-city/product scale.
- Godot 4.8 runtime benchmarking and minimum-target profiling have not been executed in this environment.
- P2-A through P2-G are SOURCE COMPLETE for the connected sample. This register remains the decision/measurement record; it does not certify latest-head Python execution, Godot runtime, navigation, visual quality, export or target-device performance.


## Version compatibility policy reference — 2026-12-23

See `docs/P2_VERSION_COMPATIBILITY_POLICY.md` for the proposed fail-closed compatibility matrix, independent version axes, staged migration ordering, generator/catalog compatibility rules, downgrade/backup safeguards and VC-001..VC-012 required fixtures. This is a technical proposal; version retention, old-generator support, quarantine UX and destructive recovery behavior remain open. No runtime validation is claimed.


## Deterministic generation conformance reference — 2026-12-23

See `docs/P2_DETERMINISTIC_GENERATION_CONFORMANCE.md` for the cross-platform determinism contract: canonical input/seed encoding requirements, isolated named RNG streams, stable ordering and IDs, numeric/hash constraints, chunk-order and thread-schedule independence, versioning triggers, and fixtures DG-001..DG-014. This narrows the semantic requirements for DB-01/DB-02 without selecting the seed width, PRNG, digest, numeric precision, or platform guarantee. It is a proposal; no generator implementation or runtime/cross-platform test is claimed.


## Source and environment evidence update — 2026-12-23

See `docs/P2_A_EXIT_REVIEW.md` for the consolidated source-backed exit review. Direct inspection confirms the current SaveManager v5 restore path is sequential and defers world restoration after returning success; SessionController is not yet a lifecycle coordinator; SimulationClock mutation authority is not exclusive. Godot 4.8 is not installed in the current execution container. DB-08, DB-14 and DB-18 are closed at the logical-contract level only; implementation and benchmark-dependent choices remain open as recorded below. No numeric tuning or benchmark-dependent choice is approved by this evidence update.


## Restore coordinator decision reference — 2026-12-23

`docs/P2_RESTORE_COORDINATOR_CONTRACT.md` defines the logical all-or-nothing activation guarantee, coordinator ownership, participant preparation/commit semantics and fault-injection fixtures RC-001..RC-014. This closes the logical design question in DB-18, but does not choose the physical storage/journal layout in DB-09/DB-14 or claim implementation.


## Decision closure — DB-18 logical snapshot boundary — 2026-12-23

**Chosen contract:** coordinator-quiesced fixed-step boundary snapshot. The coordinator stops new mutations and event dispatch at a defined authoritative SimulationClock step boundary, captures every participant at one shared simulation timestamp and manifest revision, verifies the candidate save, and only then resumes the session. A save failure leaves the live world unchanged. This is the logical boundary, not a physical storage-layout choice.

**Rationale:** this preserves one authoritative clock, avoids snapshots assembled from different simulation instants, and gives save/restore a symmetric coordinator barrier. The choice is a correctness/consistency invariant, not a benchmark-derived performance claim.

**Evidence:** P2_RESTORE_COORDINATOR_CONTRACT.md sections 6–7 and RC-009/RC-010; P2_SAVE_RESTORE_BOUNDARY_AUDIT.md; current scripts/simulation_clock.gd fixed-step clock.

**Remaining gate:** implement coordinator integration and pass RC-001..RC-014 plus SR-001..SR-010. Until then DB-18 implementation acceptance is OPEN and P2-A remains IN PROGRESS.


## Entity ownership and event durability decisions — 2026-12-23

**DB-08 logical decision:** the world-level entity registry is the sole canonical owner of persistent dynamic entity state. Chunks contain derived spatial indexes/references only. Crossing chunk boundaries updates canonical position/revision once; it does not transfer canonical ownership between chunk files. This is selected to prevent duplicate/lost entities and decouple entity persistence from chunk load/unload order. Physical registry placement and performance remain part of DB-09/DB-11.

**DB-14 logical decision:** producer domain mutation and its outbox event share one logical commit; consumer domain effect and durable inbox receipt share one logical commit. P2 transport remains at-least-once; consumer effects are idempotent by durable `(consumer_id, event_id)` receipt. Exactly-once delivery is not claimed. Physical snapshot/journal/hybrid layout, compaction and write-amplification measurements remain open.

**Evidence:** `docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md`, fixtures EO-001..EO-016; `docs/P2_WORLD_DATA_CONTRACT.md`; `docs/P2_WORLD_EVENT_ENVELOPE.md`; `docs/P2_RESTORE_COORDINATOR_CONTRACT.md`.

**Acceptance gate:** implement registry/index reconciliation and durable outbox/inbox integration; pass EO-001..EO-016, EVT-001..EVT-014, RC-001..RC-014 and crash-point fault injection. Logical decisions do not claim implementation or runtime acceptance.


## Seed, PRNG and coordinate decisions — 2026-12-23

**DB-01:** 128-bit world seed, stored as 16 bytes and rendered as exactly 32 lowercase hex characters. Save/load must preserve exact bytes.

**DB-02:** xoshiro128** with SHA-256 domain-separated stream derivation. Every subsystem receives an independent stream derived from canonical length-prefixed fields (world seed, RNG derivation version, generator version, content catalog version, subsystem key, stable region key). The normative digest/state/eight-output golden vector and SRNG-001..SRNG-014 are in `docs/P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`.

**DB-05:** world-global X/Z grid anchored at (0,0), signed integer chunk coordinates and mathematical floor for negative positions. Physical chunk dimensions remain DB-04 OPEN.

These are logical technical decisions; they do not claim a GDScript implementation or cross-platform execution. Golden-vector and engine integration fixtures are mandatory before generator use.


## Independent RNG reference verification — 2026-12-23

Added `tools/validation/verify_p2_rng_vectors.py` (blob `b8e50a4120426b8764120edf07e54086c8708ec5`) as a standard-library-only reference verifier. Executed its canonical SHA-256/xoshiro128** vector and negative-coordinate floor cases independently in the current Python environment: all expected digest/state/output values matched. This verifies the reference vector and Python contract only; it does not certify GDScript, Godot 4.8, or cross-platform runtime parity.


## Macro snapshot and initial threading policy — 2026-12-23

**DB-03:** persist the canonical macro-world model as authoritative per-world data, including stable district/region anchors, global road topology, landmark/portal references and expansion metadata. Record generator/content provenance and a canonical integrity hash. Load validates and restores this snapshot; it does not regenerate the macro graph merely because the current generator differs. A versioned migration or explicit incompatibility path is required. The model is expected to be much smaller than the full chunk detail set; physical serialization/size and recovery costs remain measured under DB-09/DB-10.

**DB-06:** initial chunk lifecycle uses budgeted main-thread orchestration and scene-tree mutation. Pure-data generation may move to workers only after cancellation safety, thread-safety, deterministic stream isolation and byte-equivalence against main-thread execution are demonstrated. This is a conservative safety baseline, not a claim that main-thread generation meets the final frame budget. Performance decides when/which pure-data tasks can be parallelized.

Both decisions close logical policy only; implementation and required benchmarks remain open.


## Persistence decomposition and integrity decision — 2026-12-23

**DB-09 partial decision:** define stable logical record classes: world manifest, macro snapshot, sparse chunk deltas, canonical world entity registry, event outbox/inbox/scheduler state, coordinator/session snapshot and recovery metadata. Retain three physical candidates for measured comparison: monolithic container (A), manifest + partitioned records (B), and hybrid snapshot + append journal (C). C is the initial benchmark reference, not a final selection; B is the simpler fallback and A the baseline. Physical packing, compaction and journal retention remain open until identical-fixture measurements exist.

**DB-10 logical decision:** SHA-256 each canonical serialized record and compute a root over the canonical sorted manifest inventory. Verify exact bytes, lengths, versions and revision consistency before activation. SHA-256 provides integrity/corruption detection, not authenticity or anti-cheat. Runtime cost and platform commit/recovery behavior remain acceptance gates.

Required PS-001..PS-014 fixtures are in `docs/P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md`; none are claimed executed.


## Distant simulation and recovery safety decisions — 2026-12-23

**DB-12:** hybrid framework selected: durable events for discrete transitions, domain-owned region aggregates for large/distant continuous state, and canonical individual entity records for unique persistent entities. P3/P4 own all domain rules and parity semantics.

**DB-13:** event-driven wakeups with deterministic bounded catch-up/reconciliation; initial caps are 8 due events and 4 domain-owned catch-up steps per pass. Remaining work stays durable and is never silently skipped.

**DB-20 safety behavior:** preserve the source world, attempt only a fully verified backup, and otherwise block activation with data intact. Never auto-reset, silently regenerate or overwrite the only recoverable source. Player-facing recovery presentation and any explicitly confirmed destructive reset flow remain product decisions.

Contracts and fixtures: `docs/P2_DISTANT_SIMULATION_CONTRACT.md` (DS-001..DS-010) and `docs/P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md` (PS-001..PS-014). These fixtures are specified, not executed.


## DB-16 product decision packet — 2026-12-23

Created `docs/P2_MACRO_AUTHORING_DECISION_PROPOSAL.md` (blob `fda34703bc2c47d9ca7c8d65ec122bb576e2fc0e`). Option B (authored macro anchors/constraints + deterministic procedural road graph and detail) is APPROVED. DB-17 selects the explicit six-family P2 sample baseline in the v2 authored catalog; the 1×/2×/3× profiles remain test-only and full-city scale remains later content scaling.


## DB-04 initial geometry screening — 2026-12-23

See `docs/P2_CHUNK_DIMENSION_BENCHMARK_PLAN.md` for the first source-backed screening and the required representative benchmark fixture. The current neighborhood blockout is not sufficient to choose physical chunk dimensions: it contains one 40×5 road, two 40×1.1 sidewalks, three 7×6 building footprints and a small set of props, all within a compact approximately 40×30 horizontal envelope. The macro reference catalog uses normalized abstract coordinates and explicitly does not define world-unit scale. A simple half-open AABB-to-grid screen over selected blockout primitives yields 16 occupied chunk cells / 30 object-to-chunk references at 10×10, 11 / 26 at 15×15, and 4 / 13 at each of 20×20, 40×40 and 80×80. These are geometry bookkeeping counts only, not performance or navigation measurements; the larger candidates collapse to the same coarse occupancy because the sample is too small and centered on the world origin. No DB-04 candidate is selected or approved. A representative three-district road/block/building sample and Godot 4.8 runtime evidence are still required.


## DB-04 representative geometry sweep update — 2026-12-23

A first common three-district geometry fixture and engine-independent runner are now present in `tools/validation/p2_chunk_benchmark.py`, with 11 tests in `tools/validation/test_p2_chunk_benchmark.py`. The fixture covers residential west, commercial east, industrial north, a southern expansion connector, road polylines, parcels/buildings and low/typical/stress detail densities. The 20×20, 40×20, 20×40, 40×40, 80×40 and 80×80 candidate sweep now produces distinct geometric partition/locality trade-offs. Typical-density results and fixture hashes are recorded in `docs/P2_CHUNK_DIMENSION_BENCHMARK_PLAN.md`.

Local Python execution: 11/11 tests PASS against the fetched committed file contents. This verifies only the independent geometry model and fixtures. It does not validate GDScript parity, Godot road/mesh clipping, Navigation seams, SceneTree instantiation, memory, frame-time, streaming or persistence performance. Larger candidates reduce occupied chunk and seam counts but increase maximum per-chunk object concentration; no geometric-only winner is established. Godot 4.8 runtime is unavailable in this environment. DB-04 remains OPEN; no dimensions are selected or approved.


### DB-04 road connectivity fixture extension — 2026-12-23
The benchmark runner now checks pairwise road-segment intersections and reports connected road-network components; the fixture is asserted to be one connected component. The suite is now 12/12 PASS locally, including the connectivity assertion. This is a geometric intersection check, not Godot Navigation connectivity. Engine/runtime measurements remain NOT RUN and DB-04 remains OPEN.
 

### DB-04 seam clipping and ownership extension — 2026-12-23
The benchmark runner now provides deterministic geometric clipping records for each positive-length road segment interval: source road/segment identity, piece order, single chunk owner, source parameter interval, reconstructed endpoints and stable seam connector IDs. The ownership rule is midpoint-based with mathematical floor; a segment exactly on a grid line belongs to the positive-side cell on that axis. Rectangle ownership remains half-open. Degenerate zero-length segments produce no owned piece.

Added fixtures for diagonal corner crossings, tangent/grid-corner contact, zero-length segments, endpoint reconstruction, adjacent interval continuity, matching seam connector IDs and repeatability. The exact newly committed suite has NOT yet been executed from a checkout in this turn; these tests are added but are not reported as passing. This geometry contract does not certify Godot mesh clipping, Navigation linking, road topology semantics or runtime behavior. Godot 4.8 runtime, Navigation, memory, frame-time, streaming and save/load measurements remain NOT RUN. DB-04 remains OPEN; no dimensions are selected or approved. 

### DB-04 seam connector identity correction — 2026-12-23
A static code review found that source segment index was part of seam connector identity, preventing adjacent polyline segments of the same road from sharing a connector at a common chunk-boundary vertex. Connector identity is now independent of source segment index and a regression fixture covers the shared-vertex case. Commit: `eb83ecaef0099eaf9276f4aaf77887894a1e975f` (script), followed by `fdf45272201e23486dbde7b15e019019b30ae437` (test). Both files were fetched again and exact content verified. The committed suite has not been executed; no new PASS claim. DB-04 remains OPEN; no dimensions selected.


### DB-04 current verification reconciliation — 2026-12-23

The current committed chunk benchmark test file contains 18 test methods. Earlier 12/12 PASS records refer to a previous suite revision and do not verify the current 18-test revision. The exact current committed suite has not been run from a checkout in this environment. Independent reconstructed Python checks covered 100,000 segment partition cases and 5,000 adjacent-polyline shared-vertex seam cases; these are not a committed-suite PASS.

Source inspection confirms the current blockout uses Godot spatial-unit dimensions, but no validated real-world scale calibration exists in the project contracts. The abstract macro/geometry fixture cannot resolve that calibration. Runtime/navigation/performance evidence is still NOT RUN. DB-04 remains OPEN; no candidate is approved.


### DB-04 scale-calibration evidence update — 2026-12-23
A wider source audit found player collision height 1.8 spatial units, movement speed 4.5 units/s, interaction ranges 2.0–3.5 units, orthogonal camera size 18.0, a 40×40 ground plane, and the same small neighborhood blockout geometry. These provide gameplay-relative proportions, not a validated physical-world conversion. No contract states 1 unit = 1 metre; inferring that from a stylized player capsule is prohibited. P2 architecture explicitly defers physical chunk dimensions until representative building/Navigation seam prototypes and benchmarks exist. DB-04 evidence must therefore distinguish (a) relative gameplay scale, (b) physical/product-scale approval, and (c) measured runtime capacity. All candidate sweeps remain in abstract/world units until the first two are grounded; Godot 4.8 runtime measurements remain NOT RUN. No chunk candidate is selected.


### DB-04 reference-scale compatibility audit — 2026-12-23
The source cross-check found several independently authored metre-plausible proxies: doctor body 1.75 units with head at 1.85; zombie collision capsule 1.8; door 1.0×1.9; road width 5.0; sidewalk width 1.1; streetlamp height 3.8; vehicle body 2.0×4.0; neighborhood buildings 7.0×4.0×6.0. The main player visual mesh is internally inconsistent with its 1.8-unit collision capsule (torso mesh 1.05 units), so it must not be used as the sole scale authority. These are prototype/blockout dimensions, not real-world measurements. **Recommendation, pending approval:** establish 1 Godot world unit = 1 metre as a project convention; retain existing blockout dimensions as provisional and calibrate humanoid visual/collision, doors, vehicle/building clearance, road section and camera/traversal in Godot 4.8 before treating them as production scale. This is compatible, not proven authorial intent. The 1 unit = 1 metre reference-scale convention is now APPROVED; DB-04 remains OPEN for physical Chunk-dimension selection; runtime calibration NOT RUN.


### Complete authored-geometry inventory — 2026-12-23
A recursive source-tree inventory found exactly 9 `.tscn` scenes and **no imported 3D model assets** (`.glb`, `.gltf`, `.fbx`, `.obj`, `.blend`, `.dae`), and no `.tres` resources. All current 3D scale evidence is therefore hand-authored primitive proxy geometry, not production art or externally calibrated models. Additional props are consistent with a metre-like convention (crate ≈0.95×0.72×0.8; hazard visual 1.6×0.35×1.6; pickup visual 0.65 cube; water source diameter 0.84 and height 0.55). This strengthens internal consistency but does not independently establish intended real-world scale. The main player visual/collision mismatch remains a calibration issue. No door collision/interactive doorway clearance, stair geometry, multi-floor building, or production vehicle asset exists in the current scene inventory. **Approved convention:** 1 Godot world unit = 1 metre. Keep proxy dimensions provisional and calibrate in Godot 4.8. DB-04 remains OPEN for Chunk-dimension benchmarking; no chunk size selected.


### DB-04 scale convention approval — 2026-12-23
**APPROVED by product owner:** 1 Godot world-space unit = 1 metre. This is the project's coordinate-scale convention. Existing authored primitive dimensions remain provisional proxy content and are not certified production measurements. Godot 4.8 runtime calibration has NOT RUN; player visual/collision alignment and physical clearances still require calibration. This approval does not select a Chunk dimension: candidate Chunk sizes remain experimental and must be benchmarked before selection. DB-04 remains OPEN only for the physical Chunk-dimension decision/benchmark; the reference-scale convention itself is APPROVED.


## Decision closure — DB-04, DB-09 benchmark policy and DB-11 logical streaming policy — 2026-12-24

The product owner delegated selection of the safest technically justified course ("best you know") without supplying additional product-scale or numeric performance preferences. The following logical/experimental policies are therefore selected; benchmark-dependent physical/numeric decisions remain explicitly open.

### DB-04 — physical Chunk dimensions
**Disposition: OPEN — benchmark gate retained; no dimensions selected.**
Keep width and depth as explicit world-unit inputs throughout descriptors, generators, lifecycle and fixtures. Do not introduce a production default or infer dimensions from abstract geometry counts. The approved project scale convention remains 1 Godot world-space unit = 1 metre; current proxy content remains provisional. Select dimensions only after a representative authored fixture demonstrates seam/Navigation correctness and Godot 4.8 measurements compare generation, instantiation, memory, streaming churn and save locality on target hardware. This is the lowest-risk decision because chunk size changes city partitioning and user-visible streaming behavior, while current evidence cannot establish a winner.

### DB-09 — physical persistence layout
**Disposition: PARTIAL — candidate C selected as the benchmark reference, not as the production format.**
Use hybrid snapshot plus append journal (C) as the primary experiment because sparse mutations and event durability are expected to benefit from append-oriented writes. Retain partitioned manifest/records (B) as the simpler fallback and monolithic container (A) as the baseline. Compare all three against identical fixtures for write amplification, save/load latency, file count, corruption isolation, compaction, interrupted commit and recovery. No production backend, atomic primitive, compaction threshold or file layout is approved by this selection. The logical record decomposition, canonical hashes and coordinator transaction boundary remain mandatory for every candidate.

### DB-11 — streaming load/unload policy
**Disposition: CLOSED at logical policy level; numeric tuning remains OPEN.**
Adopt asymmetric hysteresis: a chunk enters the desired/retained set at an inner demand boundary and leaves only after it is outside a strictly larger release boundary. The release decision must also pass safety gates: no dirty/uncommitted delta, no active authoritative ownership requiring residency, no in-flight save/capture, and no stale lifecycle token. Prioritize requests deterministically by immediate player occupancy/safety, movement direction and predicted route relevance, then stable distance and ChunkKey tie-breakers. Cancellation may discard only work that has not crossed an irreversible commit/activation boundary. SceneTree mutation remains main-thread-only under the existing DB-06 policy. Radii, memory/frame budgets, concurrency and scheduling quotas remain unassigned until representative Godot 4.8 profiling; never derive them from arbitrary defaults.

### Approval scope and evidence boundary
This delegated decision closes only the logical policies stated above. It does not claim benchmark execution, runtime conformance, product approval of new city scale, or closure of numeric/physical choices. Required benchmark fixtures and existing acceptance targets remain in force.


## DB-15 delegated logical baseline — 2026-12-24

**Disposition: CLOSED at the versioned logical/presentation-contract level; renderer acceptance remains OPEN.** Use the authoritative P1 SimulationClock and a 24-in-game-hour day (86,400,000,000 simulation microseconds, derived from DEC-068). The authored presentation curve v1 defines normalized scalar intensity 0.15 at midnight, 0.50 at dawn/dusk (phase 0.25/0.75) and 1.0 at noon (phase 0.50), with the same value at the day wrap. The curve is read-only and presentation-only; gameplay threat, visibility consequences, travel restrictions and event semantics remain outside this adapter. Rationale: preserve the approved P1 time conversion, use one deterministic curve contract, and avoid a second clock. The selected scalar values are initial content parameters, not measured luminance or a renderer benchmark. Godot visual/readability/performance validation remains NOT RUN.


## DB-11 planner implementation reference — 2026-12-24

The selected logical hysteresis and safety policy is now implemented as a pure-data P2ChunkStreamingPlanner in GDScript and Python. It preserves the player-occupied chunk, uses explicit enter/release radii and per-pass quotas, and applies deterministic load priorities and fail-safe unload gates. This does not close numeric radius/budget tuning, Navigation or measured streaming acceptance; those remain Godot/runtime benchmark gates.


## DB-04 initial chunk baseline — 2026-12-24

**Disposition: CLOSED for the first playable source baseline; runtime calibration remains a release gate.** Select 40×40 world units (P2ChunkScalePolicy v1). In the same typical-density fixture, 40×40 yields 54 occupied chunks, 421 object-to-chunk references, 89 cross-chunk objects, 35 road seam crossings and 19 maximum object references in one chunk. In stress density, the corresponding maximum is 32. Smaller rectangular candidates increase seam/reference work (20×40: 84 occupied, 473 references, 64 seams); the larger 80×40 candidate reduces partition work but concentrates up to 51 references in one stress chunk. 40×40 is the balanced initial engineering baseline, not a measured performance winner. It also matches the scale of the existing 40-unit authored blockout road segment. Godot Navigation, memory, frame-time and save-locality validation remain NOT RUN.

## DB-09 v1 physical layout selection — 2026-12-24

**Disposition: CLOSED for P2 v1.** Select candidate A: one canonical P2 world snapshot embedded as the P2 field in the existing SaveManager atomic save artifact. This preserves the already implemented coordinator-quiesced snapshot boundary, temporary write, flush, exact read-back, schema/integrity verification, last-known-good backup rotation and final rename. The P2 world snapshot itself contains versioned logical collections (macro model, sparse chunk deltas, world entity registry, event queue, region aggregates and revisions); static chunk descriptors remain derived rather than persisted as full geometry. A separate journal is not selected: it would add replay/compaction and multi-file commit failure modes before measured write amplification demonstrates a need. If target-hardware save latency or file size later exceeds acceptance, a versioned migration to partitioned records/journal may be proposed. This selection is a source-architecture choice, not a measured save-performance result.

## DB-11 logical streaming policy closure — 2026-12-24

**Disposition: CLOSED at logical policy level.** Use asymmetric enter/release radii, never unload the player-occupied chunk, rank loads by safety, movement direction, route relevance, distance and signed ChunkKey, and block unload for dirty chunks, authoritative entity ownership, in-flight save/capture or invalid lifecycle tokens. All radii and per-pass quotas remain explicit configuration inputs; no unmeasured numeric defaults are embedded. Godot churn, visible-gap and frame-time acceptance remain open.


## DB-19 exact-version retention policy — 2026-12-24

**Disposition: CLOSED.** A saved world always restores its stored macro snapshot and generator provenance; it is never regenerated with the current generator. Content compatibility is exact-version only: each released content-catalog version must remain addressable in P2ContentCatalogRegistry while any supported save references it. Stable archetype IDs are not implicitly renamed or substituted. If a required catalog version or archetype set is unavailable, restore fails closed, leaves the original save untouched and blocks world activation. Any future remap must be a separately versioned, explicit migration with an auditable ID mapping and preservation fixtures; no implicit fallback or destructive cleanup is permitted. Save/catalog retention inventory and storage-growth review remain maintenance obligations.


## Authoritative decision reconciliation — 2026-12-24

For avoidance of conflicting historical checkpoints, the latest explicit v1 decisions in this register supersede earlier interim entries:

- DB-04: 40×40 world units is the initial P2 source baseline (P2ChunkScalePolicy v1). It is not a measured performance winner; runtime calibration remains a release acceptance gate.
- DB-09: candidate A, one canonical P2 snapshot embedded in the existing atomic SaveManager artifact, is the selected P2 v1 physical layout. The earlier candidate-C journal entry was only an experiment reference and is superseded; no journal is part of v1.
- DB-11: the source baseline uses 60-unit enter / 80-unit release radii, a 24-active-chunk cap and at most two loads/two unloads per pass. These are explicit engineering limits, not measured optimums.
- DB-15: the 24-hour day and v1 presentation curve are selected; renderer readability/performance remain acceptance gates.
- DB-17: the six-family, 120-unit anchor-spacing / 112×112 region connected sample is the selected source baseline; full-city scale remains outside this sample.

Earlier paragraphs describing these items as unselected, partial, or awaiting logical-policy choice are historical evidence only. No runtime benchmark or Godot acceptance is implied by these source-level decisions.


## Current source/benchmark reconciliation — 2026-12-24

- The 2026-12-23 entries below Section 5 that describe the SaveManager v5 deferred restore path, DB-09 physical storage as open, or DB-01/02/05 as proposal-only are historical snapshots. Current source uses SaveManager v8 with a P2WorldPersistence schema-v5 snapshot, exact catalog restore, staged coordinator restore/rollback, and the selected seed/RNG/coordinate contracts.
- The single atomic SaveManager artifact is the selected P2 connected-sample persistence layout. The world snapshot contains canonical records/manifest, macro provenance, chunk descriptors/deltas, entity registry, event queue/inbox receipts and region aggregates. Runtime durability/performance still requires Godot execution and target-device measurement.
- The 40×40 chunk and other numeric limits in this register are source-level engineering baselines for the connected sample. They are not measured winners and do not approve final physical scale, full-city footprint, art density or performance beyond the recorded target criteria.
- Earlier 2026-12-23 notes that say DB-04 has no selected chunk size are historical. The initial connected-sample geometry baseline is now 40×40 world units (with 1 unit = 1 metre approved); this closes the initial source-policy choice, not Godot seam/navigation calibration or target-device benchmark acceptance.
- P2 source implementation is complete for the connected sample; the current Python inventory is 200 test methods plus RNG vectors across 10 files, but latest-head execution is NOT RUN. Godot runtime and performance acceptance remain pending.




## Latest P2 snapshot identity parity addendum — 2026-12-24

GDScript `P2WorldPersistence.snapshot()` now rejects a store world ID that differs from the authoritative macro model ID, matching the Python reference constructor and restore-time identity check. GDScript and Python regression coverage was added. The current Python source inventory is 200 unittest methods across 10 modules plus the RNG verifier. Latest-head execution remains NOT RUN in the current source-review environment; the committed local runner remains the authoritative execution entry point. P2 source implementation remains complete for the approved connected sample; runtime and performance acceptance are separate pending gates.
