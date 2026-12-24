# AFTER ZERO — P2 Persistent City & Dynamic World Contract

**Status:** P2-A through P2-G source implementation complete; automated/engine/visual/performance acceptance remains pending  
**Started:** 2026-12-23  
**Authority:** `docs/PRODUCT_SCOPE.md`, `docs/FINAL_PRODUCT_ROADMAP.md`, `STUDIO_MEMORY/GAME_DESIGN_BASELINE.md`, and approved decisions DEC-011, DEC-012, DEC-013.  
**Engine baseline:** Godot 4.8  
**Platform:** Windows PC, single-player, fully offline  
**Cost policy:** Real-cost-zero tools, assets, services, and workflows only.

## 1. Purpose and boundaries

P2 delivers the persistent, large, continuous, seed-based city and its world-level systems. The work begins with a connected playable sample and expands only after generation, navigation, persistence, and performance evidence support the next scale.

P2 does not close or waive the outstanding P0 Godot runtime gate or P1 runtime acceptance. Those remain independently open. P2 work may proceed in parallel by explicit user priority, but integrations that depend on unverified P1 behavior must be marked pending until validated.

P2 owns city structure, reproducible world construction, district composition, chunk lifecycle/persistence, distant-region state retention, day/night world presentation hooks, and world event scheduling/integration. Advanced zombie ecology, migration/group AI, and encounter behavior belong to P3; P2 must expose clean world/time/event interfaces without prematurely implementing P3 systems.

## 2. Confirmed design requirements

1. **Large, continuous city:** a single connected world with open access. Districts are not artificially locked.
2. **District families:** residential, commercial, industrial, medical, military, and outskirts.
3. **Controlled macro-structure:** major city structure and landmark placement are logical and authored/controlled; suitable local details and contents may be procedural.
4. **Per-world seed:** each world has an independent seed and can be reconstructed reproducibly.
5. **Connected six-family P2 sample:** residential, commercial, industrial, medical, military and outskirts regions share one deterministic macro graph; the original residential/commercial/industrial core remains connected.
6. **Conceptual sample orientation:** industrial north, residential west, commercial east, and southern routes reserved for exits/future expansion. This is a conceptual arrangement, not a final map or scale.
7. **Alternative routes:** the P2 core graph preserves an alternate commercial↔industrial path through the residential hub while intentionally forbidding a direct bypass. Additional loops and street hierarchy beyond the connected sample remain later scaling work.
8. **Chunk streaming:** load and save incrementally. Chunk boundaries do not need to align with district boundaries.
9. **Distant-world persistence:** important remote-region state must survive unloading. Distant simulation may be cheaper than active-region simulation without losing consequential state.
10. **Dynamic time/world:** day/night affects lighting and visibility, threat conditions, zombie behavior, community activity, and events. Night increases risk but never categorically forbids travel.
11. **World events:** events may depend on world time and world state.
12. **Resource/risk distribution:** regional tendencies may exist, but actual outcomes can change with seed, sound, migration, and world events. P3 owns advanced threat ecology.

## 3. Design and technical constraints

- Keep world generation deterministic and versioned. A saved world must identify at least its world seed and the generator/content versions needed to interpret it.
- Separate macro-layout generation, district/detail generation, runtime simulation, rendering, and persistence. Rendering order or frame rate must not alter generated world identity.
- Use stable persistent identities for generated chunks and entities. IDs must be deterministic within a world and collision-checked.
- Treat chunk load/unload as lifecycle transitions, not as destruction/recreation of world truth.
- Persist changed/consumed/important state before or during unload through an explicit persistence boundary; never rely on currently loaded scene nodes as the only source of truth.
- Distant simulation must preserve consequential outcomes while reducing update cost; exact abstraction/aggregation rules require profiling and design approval.
- Consume the authoritative P1 simulation clock when integrating gameplay time. Do not introduce a second independent gameplay clock or wall-clock/offline progression.
- Keep generated content compatible with the approved 3D stylized, elevated oblique/isometric direction. No 2D pixel-art, 2.5D, or voxel/cubic pipeline.
- Do not port old 2D generator/streamer code as-is. Reuse only independently reviewed design logic/data where relevant; re-author the implementation for the current 3D Godot project.
- No paid asset, plugin, service, API credit, hosted runtime, or cloud dependency.

## 4. Remaining open decisions — do not silently assume

The connected P2 sample now has selected source-level engineering baselines. These are not final full-city scale decisions.

**Selected for the connected sample (not measured optima):**
- 40×40 world-space chunk dimensions with mathematical-floor coordinate ownership and half-open chunk bounds.
- 60-unit enter / 80-unit release hysteresis, 24 active chunks, 128 materialized nodes per chunk, and at most 2 loads / 2 unloads per streaming pass.
- Distant event dispatch capped at 8 events per pass and domain-owned catch-up capped at 4 steps per pass.
- One atomic SaveManager v7 artifact containing the P2 world snapshot schema v5; the record-manifest sub-schema is v2, with v1 compatibility restore.
- Macro schema v2, six-family authored macro catalog, district-region catalog v2, site generation v2 and local-street generation v2. The local-street corridor algorithm uses the main-road tangent for corridor width and rejects malformed/self-intersecting region polygons.
- P2 world time presentation baseline v1 derives a 24-hour simulation day and normalized intensity values; it does not itself certify final lighting or gameplay effects.

**Still OPEN for later product/runtime gates:**
- Total city footprint, final world scale, and expansion beyond the connected six-family sample.
- Detailed road hierarchy, final street-grid density, traversal distances, landmark density and full-city topology beyond the selected sample.
- Final building/interior/prop/resource density, production archetype catalog, final art and authored content quantities. Current primitive scenes are explicitly replaceable placeholders.
- Domain-specific distant simulation formulas/cadence and consequential state ownership for P3/P4.
- Event catalog, frequency, eligibility, conflict resolution and player notification; P2 supplies generic durable transport, not P3/P4 event semantics.
- Final day/night visuals, lighting tuning and gameplay effects beyond the versioned presentation adapter and approved P1 clock.
- Target-device frame time, memory, streaming stutter, storage latency/write amplification and stability. The 40 FPS floor / 50 FPS preferred target remains an acceptance criterion, not a measured result.

Do not reinterpret the selected connected-sample baselines as measured optima or final product scale. Any future algorithm change that alters deterministic output must advance its owning generator/catalog version and retain an explicit migration or fail-closed compatibility path.

## 5. Work packages

### P2-A — Requirements and architecture baseline
- Reconcile DEC-011/012/013 and current product/technical architecture.
- Define world identity, seed/version metadata, deterministic generation boundary, chunk lifecycle, persistence ownership, and interfaces to P1/P3/P4.
- Audit current 3D project assets/scenes and relevant prior design material. Do not assume legacy 2D systems are reusable.
- Produce a decision register of open parameters and a benchmark plan.

### P2-B — Three-district connected sample
- Construct a controlled, connected residential/commercial/industrial sample using the approved conceptual orientation.
- Establish street connectivity, alternate routes, district boundaries/metadata, and representative landmark placement.
- Validate reproducibility from the same seed and variation from different seeds without breaking macro-structure.

### P2-C — Seeded city and district composition
- Expand district families to medical, military, and outskirts.
- Add controlled procedural building/prop/resource detail within approved authored macro-structure.
- Ensure all districts remain reachable through the continuous road/path network.

### P2-D — Chunk lifecycle and persistence
- Implement chunk coordinate/identity, asynchronous or budgeted loading as supported by Godot evidence, safe unloading, and deterministic reconstruction.
- Persist world mutations and important entity state across unload/reload and application save/load.
- Add schema/version migration and recovery coverage for world/chunk data.

### P2-E — Distant-world simulation
- Define active, nearby, and distant simulation tiers from consequential state requirements.
- Preserve important changes while reducing distant update cost.
- Verify that unloading/reloading does not reset or duplicate events, resources, or entity state.

### P2-F — Day/night and world events
- Integrate world presentation and event scheduling with the authoritative simulation clock.
- Implement approved day/night lighting/visibility behavior and world-event foundations.
- Expose stable event/stimulus interfaces for P3/P4 without taking ownership of their simulation rules.

### P2-G — Scale, persistence, and performance validation
- Benchmark representative connected districts, dense blocks, chunk transitions, save/load, and distant simulation.
- Set final city/chunk scale only from measured evidence and approved decisions.
- Run automated reproducibility, connectivity, persistence, migration, lifecycle, and regression tests.

## 6. P2 acceptance criteria

P2 is not complete until evidence demonstrates all of the following:

- A generated world is connected and freely explorable across the required district families.
- Identical seed + identical generator/content versions reproduce the same macro-layout and deterministic placements.
- Different seeds produce meaningful variation without violating structural constraints.
- The initial residential/commercial/industrial sample has alternate routes and the approved conceptual orientation.
- Chunks load and unload without visible/logic-breaking gaps, duplicate entities, lost changes, or persistent-ID collisions.
- Important remote-region state survives unload/reload and save/load.
- Distant simulation preserves approved consequential outcomes while meeting measured resource budgets.
- Day/night and world events use the authoritative simulation clock and persist/resolve consistently.
- Automated tests cover generation invariants, seed reproducibility, connectivity, chunk lifecycle, persistence, migration, event idempotency, and regression.
- Representative Godot 4.8 runtime/export evidence demonstrates stability and controlled performance on the declared target configurations.
- All adopted content has provenance and license records; no paid dependency is required.

Source edits or static inspection alone do not satisfy runtime acceptance.

## 7. Immediate execution order

1. Complete P2-A using current approved decisions and architecture.
2. Audit the current 3D scene/world representation and determine the smallest representative benchmark sample.
3. Produce the proposed P2 architecture and unresolved-decision list; request user approval only for decisions that materially change product behavior, scale, or cost.
4. Implement the smallest deterministic three-district vertical slice only after its interfaces and test strategy are documented.
5. Expand scale only after reproducibility, persistence, and performance evidence passes.

## 8. Current status

- P2 workstream: **SOURCE IMPLEMENTATION COMPLETE; EXECUTABLE ACCEPTANCE PENDING**.
- P2-A: **SOURCE COMPLETE** — DB-09 single atomic artifact, DB-10 schema-v5 record manifest, per-record hashes/revisions/lengths, optional-record preservation and v1–v4 migrations are implemented; fault-injection fixtures are authored, not run.
- P2-B: **SOURCE COMPLETE** — active v2 six-family authored macro/region catalog, canonical hashes, startup loader, archetype resolver, placeholder scene registry and exact restore catalog gating are implemented.
- P2-C: **SOURCE IMPLEMENTATION COMPLETE; EXECUTABLE VALIDATION PENDING** — six-family authored macro/region catalogs, persisted schema-v5 region provenance, geometry-derived frontage sites, deterministic local-street spurs, non-overlapping parcel polygons, seeded compositions and exact candidate-to-chunk projection are implemented.
- P2-D: **SOURCE IMPLEMENTATION COMPLETE; EXECUTABLE VALIDATION PENDING** — descriptors, sparse deltas, world entity registry, lifecycle, snapshot v5, SceneTree bridge, 40×40 chunks, 60/80-unit hysteresis, planner-to-runtime orchestration, 24-active-chunk cap, 128-node-per-chunk cap, two loads/unloads per pass, district placement instantiation, clipped local-street meshes and triangulated district-family surface meshes are implemented. Domain navigation adapters remain a P3 integration boundary.
- P2-E: **SOURCE IMPLEMENTATION COMPLETE; EXECUTABLE VALIDATION PENDING** — opaque aggregates, atomic aggregate/event transactions, durable receipts, bounded 8-event/4-step defaults, active/distant fixture parity and schema-v5 persistence are implemented. P3/P4 production handlers remain later-stage integrations.
- P2-F: **SOURCE IMPLEMENTATION COMPLETE; VISUAL ACCEPTANCE PENDING** — read-only SimulationClock adapter, versioned 24-hour day curve and renderer-only Environment/DirectionalLight adapter are implemented. Renderer readability/performance measurements remain unrun; gameplay consequences remain P3/P4-owned.
- P2-G: **SOURCE POLICY COMPLETE; MEASURED PERFORMANCE ACCEPTANCE PENDING** — DB-17 sample baseline, 40×40 chunks, 60/80 hysteresis, 24-active-chunk cap, 128-node-per-chunk cap and two-load/two-unload streaming limits are selected and enforced. Comparative fixtures remain test-only; no runtime frame-time claim is made.
- All newly authored Python/GDScript conformance fixtures referenced in the latest changes remain NOT RUN unless explicitly identified otherwise. The current Python inventory is 198 unittest methods across 10 files plus RNG vectors; latest-head execution is NOT RUN. No Godot parser/import/runtime or visual acceptance is claimed.
- Sections 10 onward preserve dated 2026-12-23 design/source checkpoints. Statements there that P2-A is in progress, P2-B..G have not started, DB-09 storage remains open, or the SaveManager restore integration is absent are historical and superseded by the current status in this section, the active BUILD_STATUS and P2_A_EXIT_REVIEW.


## 9. Authoritative references

- `docs/PRODUCT_SCOPE.md`
- `docs/FINAL_PRODUCT_ROADMAP.md`
- `docs/TECHNICAL_ARCHITECTURE_PLAN.md`
- `docs/P1_STATE_CLOCK_CONTRACT.md`
- `STUDIO_MEMORY/GAME_DESIGN_BASELINE.md`
- `تصمیم های نهایی.md`: DEC-011, DEC-012, DEC-013


## 10. P2-A source audit — 2026-12-23

This is a static repository inspection only. Godot 4.8 import, parser, scene launch, runtime, and performance tests have not been executed; no runtime pass is claimed.

### Existing world representation
- `scenes/main.tscn` instantiates `scenes/neighborhood_blockout.tscn` and also contains a fixed 40×40 ground plane. The current environment is a bounded authored 3D blockout, not a generated city.
- `scenes/neighborhood_blockout.tscn` contains static 3D road/sidewalk/building/prop geometry. It has no district data model, seed input, world generator, chunk coordinate system, or chunk lifecycle controller.
- The current project tree contains no P2 city generator, chunk streamer, world-region persistence registry, or P2-specific automated test suite.
- The existing blockout is a visual/scene reference for the current 3D project; it is not evidence that the approved three-district P2 sample is complete.

### Time and persistence integration
- `scripts/simulation_clock.gd` is the current authoritative fixed-step clock source (1-second simulation steps; normal/sleep-rest rates are already represented in source). P2 day/night and event scheduling must consume this clock rather than introduce a second gameplay clock. Runtime behavior remains unverified.
- `scripts/save_manager.gd` currently writes schema version 5 and captures P1/player/MVP entity state. It has no explicit world seed, generator/content version, chunk manifest, or chunk-state payload. P2 therefore requires a designed world-save extension and explicit migration/compatibility tests; do not assume or silently assign the next schema number before contract review.
- `scripts/world_climate_controller.gd` samples a fixed scene-exported ambient temperature for the player. It is not a day/night cycle or world weather/event simulation.

### P2-A findings and disposition
- Current foundation is suitable only as a bounded 3D scene baseline; it does not yet provide the data-driven or streaming architecture required by P2.
- Keep generated world data independent of scene-node lifetime. A world/chunk data model and stable deterministic identity layer must be designed before implementing streaming.
- First technical prototype should prove deterministic macro-layout and connectivity on the three-district sample before adding high-volume props, interiors, or large-scale population.
- Benchmark the minimum target and mainstream target using representative scenes before fixing city footprint, chunk dimensions, load radii, or procedural density.
- At this historical checkpoint, P2-A was **IN PROGRESS**. These findings are static source observations, not Godot validation results.


## 11. Architecture design update — 2026-12-23

- Added `docs/P2_ARCHITECTURE_DESIGN.md` as a detailed **proposal**, not an implementation or final approval of open numeric/product decisions.
- It defines ownership boundaries for world identity, macro generation, chunk generation/streaming, scene instantiation, persistent world state, world persistence, active/near/distant simulation, world time/events and presentation.
- Recommended direction: data-first deterministic world model; global macro road/district graph; per-subsystem deterministic random streams; integer chunk coordinates; immutable generated base plus sparse persistent deltas; explicit chunk lifecycle; aggregate distant simulation; read-only time adapter over the P1 SimulationClock.
- Chunk dimensions, final city scale, load/unload thresholds, threading strategy, persistence file layout, distant simulation cadence and day/night visual parameters remain OPEN pending prototypes/benchmarks and any required user approval.
- At this historical checkpoint, P2-A was IN PROGRESS. No P2 implementation or Godot runtime validation is claimed.


## 12. Detailed world data contract — 2026-12-23

Added companion proposal `docs/P2_WORLD_DATA_CONTRACT.md` defining world identity/version separation, world manifest, macro model invariants, chunk keys/descriptors, deterministic RNG stream inputs, sparse chunk deltas, persistent entity ownership, idempotent event records, snapshot consistency/load ordering and automated fixture requirements. It deliberately leaves seed encoding/RNG algorithm, chunk dimensions, serialization layout, moving-entity ownership policy and old-world compatibility policy open pending evidence.


## 11. Interface and validation matrix update — 2026-12-23

- Added `docs/P2_INTERFACE_VALIDATION_MATRIX.md` as the P2-A companion contract. It maps subsystem producers/consumers, payloads, failure semantics, current source status, and 20 required automated fixtures across P2-B through P2-G.
- Source reconciliation corrected the lifecycle assumption: current `SessionController` owns the MVP objective/reset only; it is not a full lifecycle coordinator. P2 requires one exclusive coordinator boundary for world transitions and clock authorization.
- Source reconciliation confirmed SaveManager schema v5 and identified that current save/restore does not yet provide a complete staged, atomic world snapshot/restore. P2 must preserve P1 v1-v5 migrations and design the combined envelope/world schema explicitly before implementation.
- P2-A remains IN PROGRESS; the matrix is a proposal/test plan, not implementation or executed test evidence.


## 12. Event envelope and benchmark register — 2026-12-23

- Added `docs/P2_WORLD_EVENT_ENVELOPE.md` defining a generic versioned, data-only persistent event envelope; authoritative SimulationClock timestamps; stable ordering; at-least-once delivery with durable idempotent consumer receipts; quarantine and recovery semantics; staged save/restore; and explicit P3/P4 adapter ownership.
- Added `docs/P2_DECISION_BENCHMARK_REGISTER.md` with 20 open decision records covering seed/RNG, macro persistence, chunk geometry/origin, threading, instantiation budgets, entity ownership, persistence/integrity layout, streaming policy, distant simulation/cadence, event transport, day/night presentation, city scale, snapshot boundaries, compatibility and recovery UX.
- No P3/P4 gameplay event rules were invented. Their type catalogs, payload schemas and consequences remain owned by P3/P4.
- At this historical checkpoint, DB-01 through DB-20 were open; subsequent 2026-12-24 decisions select DB-09/10/15/17 baselines.
- P2-A remains IN PROGRESS; no implementation or benchmark run is claimed.


## Save/restore source-audit reference — 2026-12-23

See `docs/P2_SAVE_RESTORE_BOUNDARY_AUDIT.md` for the source-verified P1 save/restore sequence, the non-atomic in-memory restore limitation, coordinator-owned activation barrier, clock ownership constraints, and SR-001..SR-010 required fixtures. This evidence note is static review only; it does not represent implementation, runtime validation, or closure of P2-A.


## Version compatibility policy reference — 2026-12-23

See `docs/P2_VERSION_COMPATIBILITY_POLICY.md` for the proposed fail-closed compatibility matrix, independent version axes, staged migration ordering, generator/catalog compatibility rules, downgrade/backup safeguards and VC-001..VC-012 required fixtures. This is a technical proposal; version retention, old-generator support, quarantine UX and destructive recovery behavior remain open. No runtime validation is claimed.


## Deterministic generation conformance reference — 2026-12-23

See `docs/P2_DETERMINISTIC_GENERATION_CONFORMANCE.md` for the cross-platform determinism contract: canonical input/seed encoding requirements, isolated named RNG streams, stable ordering and IDs, numeric/hash constraints, chunk-order and thread-schedule independence, versioning triggers, and fixtures DG-001..DG-014. This defines the semantic determinism requirements. The selected seed representation, PRNG and coordinate mapping are now specified separately in `docs/P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`; no generator implementation or cross-platform runtime test is claimed.


## P2-A exit review reference — 2026-12-23

The current architecture/evidence disposition is consolidated in `docs/P2_A_EXIT_REVIEW.md`. P2-A remains IN PROGRESS; no P2 implementation or runtime acceptance is implied. P0/P1 runtime gates remain unchanged. The SaveManager staged-restore/coordinator gap and the unavailable Godot 4.8 runtime are explicit blockers, not accepted exceptions.


## Restore lifecycle contract reference — 2026-12-23

See `docs/P2_RESTORE_COORDINATOR_CONTRACT.md` for the detailed coordinator lifecycle, staged candidate restore, activation barrier, save snapshot protocol and failure semantics. The contract is designed; integration into current P1 authorities remains outstanding.


## P2 logical decision contracts — 2026-12-23

- `docs/P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`: DB-01 128-bit seed, DB-02 SHA-256 named streams + xoshiro128**, DB-05 world-global coordinate origin and negative floor mapping; logical contracts closed, GDScript conformance open.
- `docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md`: DB-08 canonical world entity registry and DB-14 atomic producer outbox/consumer inbox boundaries; logical contracts closed, physical storage/implementation open.
- `docs/P2_RESTORE_COORDINATOR_CONTRACT.md`: DB-18 coordinator-quiesced snapshot/restore barrier; logical contract closed, implementation/fault injection open.
- DB-03 macro snapshot persistence and DB-06 conservative main-thread-first scheduling policies are also logically specified in the decision register. P2-A remains IN PROGRESS; P2-B had not started at this historical checkpoint.


## Persistence and distant simulation framework references — 2026-12-23

- `docs/P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md` defines logical persistence record classes, DB-10 SHA-256 integrity and benchmark candidates for physical DB-09 layout. Physical packing/journal choice remains open.
- `docs/P2_DISTANT_SIMULATION_CONTRACT.md`
- `docs/P2_WORLD_TIME_PRESENTATION_CONTRACT.md` defines DB-12 hybrid event/aggregate/entity representation and DB-13 event-driven bounded catch-up. P3/P4 own domain semantics and parity acceptance.
- DB-20 safety behavior is preserve source, try a verified backup, then block activation; player-facing recovery flow remains a product decision.


## P2-C source implementation boundary — 2026-12-24

`P2DistrictComposer` and `tools/validation/p2_district_composer.py` implement deterministic content selection over explicit caller-authored candidate sites. Per-site RNG streams are isolated and stable; output placement IDs/order/hash are canonical. This is a reusable local-composition primitive only. It does not generate the candidate sites/parcels/secondary street geometry, author district catalogs or create production scene assets. No city footprint, district count, density or placement spacing is inferred. At this historical checkpoint, P2-C was IN PROGRESS; subsequent source work added parcels and local streets.


## 2026-12-24 completion-gate reconciliation

The source progress above does not satisfy P2 acceptance. The remaining gates are explicitly:

| Gate | Required completion evidence | Current disposition |
|---|---|---|
| P2-A / DB-09 | Complete save/session integration, choose physical persistence layout from measured write/read/recovery evidence | Logical record contract and embedded world snapshot exist; physical layout remains OPEN |
| P2-B | Production authored macro/content catalogs, new-world seed/catalog source, main-scene bootstrap, representative district scenes, Navigation proof | Generator/resolver/startup API/materializer exist; production assets and bootstrap remain OPEN |
| P2-C | Deterministic secondary-street and parcel generation, authored candidate-site source, connected medical/military/outskirts districts, production local content | Explicit-site seeded content selection exists; geometry, district expansion and production catalog remain OPEN |
| P2-D / DB-04/07/11 | Runtime chunk publication/unload, seam and Navigation correctness, selected physical chunk size, measured instantiation/streaming budgets | Source bridge exists; engine evidence and numeric tuning remain OPEN |
| P2-E / DB-12/13/14 | P3/P4-owned handlers, bounded catch-up/reconciliation, active-vs-distant outcome parity, persistence/replay fault injection | Generic aggregate/event transport exists; domain adapters and parity remain OPEN |
| P2-F / DB-15 | Approved day length/Curve or formula, presentation integration and readability/renderer measurements, event integration | Explicit read-only adapter exists; presentation decisions and validation remain OPEN |
| P2-G / DB-17 | Approved representative city footprints/density profiles and measured generation, memory, frame-time, streaming and save/load evidence | Test-only normalized profiles exist; production scale and performance acceptance remain OPEN |
| DB-19 | Explicit old-generator retention/snapshot completeness policy, content remap governance and recovery behavior | Fail-closed current compatibility edges and preservation fixture exist; policy remains OPEN |

No value, production asset, topology, storage layout, density, budget or compatibility policy is inferred from test fixtures. P2 must remain IN PROGRESS until these gates have evidence and any required product approvals. Source implementation, source review, automatic test execution, engine testing and user acceptance remain separate statuses.


### Macro-to-district authored-landmark composition bridge — 2026-12-24

Added `P2DistrictWorldComposer` and the Python reference `p2_district_world_composer.py`. The bridge validates the exact macro model and content-catalog version, groups explicitly authored macro landmarks by their owning district, derives one explicit candidate site per landmark, and delegates deterministic selection/identity/hash generation to `P2DistrictComposer`. The aggregate output binds to the macro canonical hash and exact content-catalog version; validation recomputes the entire result from those inputs, so a caller cannot make a forged placement acceptable merely by recalculating the outer hash.

The bridge deliberately does not synthesize non-landmark candidate sites, parcels, secondary streets, district boundaries or density. It is a source-level integration step, not completion of P2-C. GDScript conformance fixtures and Python unit tests have been authored; neither has been executed in this checkpoint.


### Geometry-derived district candidate-site pipeline — 2026-12-24

Added `P2DistrictSiteGenerator` and its Python reference. Given a validated macro road graph, an explicit content catalog, authored district polygons, explicit frontage spacing/road half-width/setback and a hard candidate-count budget, it deterministically samples both road frontages, clips candidate positions to the owning district polygon, assigns stable source-road/segment/side/slot IDs, and emits a canonical provenance envelope. The downstream `P2DistrictWorldComposer.compose_candidate_sites` revalidates the complete site-generation derivation against the same authored region inputs before seeded archetype selection.

All spatial parameters and the output budget are mandatory inputs; there are no hidden production defaults. This generates frontage candidate points, not parcel polygons or secondary street geometry. District polygon authoring, parcel topology, overlap/spacing conflict resolution, all-six-family production regions, content-to-scene materialization, and persistence/chunk integration remain open. Source and conformance fixtures are authored but NOT RUN.


### Six-family macro topology support — 2026-12-24

Extended the macro model to retain all six district families. The original three core anchors retain their required west/east/north orientation and alternate-route graph; additional medical, military and outskirts anchors are accepted only as explicit authored records and are deterministically connected to the existing network by a nearest-anchor connector. Their IDs and coordinates are part of canonical macro provenance. This is a generator capability, not a supplied production layout or a decision about how many secondary districts a final city contains.

P2-C now has source-level geometry-derived frontage candidate generation, bounded by explicit spacing, offsets, region polygons and maximum candidate count, plus a seeded composition bridge that revalidates the site derivation before selecting catalog archetypes. These algorithms still require production district-region data, parcel/secondary-street policy, chunk projection/materialization and executed conformance tests.


### DB-11 streaming planner source implementation — 2026-12-24

The pure-data chunk streaming planner now applies asymmetric hysteresis, deterministic load priority and the complete unload safety gate without hidden radii or per-frame quotas. It is a scheduling decision layer only; P2ChunkSceneRuntime activation/release remains a separate caller-controlled operation, and runtime frame/memory measurements remain outstanding.


### P2-C to P2-D content materialization bridge — 2026-12-24

Seeded district compositions now project through half-open chunk ownership and can be materialized by P2ChunkMaterializer using exact catalog PackedScenes. P2ChunkSceneRuntime.activate_chunk accepts the canonical composition input and passes it through preflight before publishing the chunk root. This closes the source-level candidate-site → seeded placement → owning chunk → placeholder scene bridge. This earlier bridge checkpoint predates local-street/parcel generation and materialization; those source paths are now implemented, while executed tests remain pending.
