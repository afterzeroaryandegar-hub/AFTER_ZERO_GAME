# AFTER ZERO — Full Product Roadmap

> **Current status authority (2026-12-26):** package progress and acceptance evidence are maintained in [docs/PROJECT_STATUS.md](PROJECT_STATUS.md). The roadmap below defines intended product scope and exit criteria; dated status notes later in this file are historical snapshots unless revalidated against the current branch HEAD. Source integration must not be confused with runtime acceptance or final delivery.


**Status:** Production roadmap baseline — delivery target clarified by user on 2026-12-23  
**Product authority:** `docs/PRODUCT_SCOPE.md`, `STUDIO_MEMORY/GAME_DESIGN_BASELINE.md`, and the approved decision register  
**Engine:** Godot 4.8  
**Platform:** Windows PC, single-player, fully offline  
**Cost constraint:** Real-cost-zero tools, assets, and services

## 1. Delivery policy

The user has explicitly chosen to perform their first personal playtest only after the **final complete game** is ready. The current MVP/first-playable foundation is therefore an internal production and engineering milestone, not the user's handoff target.

- Godot validation remains mandatory, but passing it does not mean the game is finished or ready for user acceptance.
- Any MVP build produced during development is for internal validation and must not be presented as the final delivery.
- Continue production after the current technical foundation is validated.
- Do not request manual user testing, feedback, or acceptance on intermediate builds.
- The first user test is scheduled only after all approved final-product scope, release QA, and packaging criteria are complete.
- This policy changes the delivery milestone, not the approved product pillars or platform constraints.

## 2. Final-product outcome

The final game must deliver the approved AFTER ZERO identity: a stylized 3D isometric, single-player offline zombie-survival experience in which a lone survivor can build and sustain a community, explore a large continuous city, face persistent world threats, and leave a legacy through generational succession.

The approved experience target describes a meaningful long-horizon play experience (approximately 50–100 hours as a design aspiration, not a measured or guaranteed duration).

## 3. Production workstreams

### P0 — Technical foundation validation and hardening
- Validate Godot 4.8 import/parser, main-scene launch, automated smoke suite, persistence/migrations, Windows export, clean launch, and performance/stability.
- Resolve all blockers and replace unverified source-only assumptions with runtime evidence.
- Keep the current compact MVP loop as the technical foundation.
- Exit: repeatable automated/runtime evidence and a stable internal build. This is not user handoff.

### P1 — Complete survival and injury simulation
- Expand beyond the MVP's reduced hunger/thirst loop to all six approved needs: hunger, thirst, sleep/fatigue, health, body temperature, and illness/infection.
- Implement approved injury families/severity, treatment, zombie-bite infection progression, medicine availability, and medical-support decisions.
- Preserve the approved low-micromanagement UX.
- Exit: integrated, persisted, readable survival and treatment systems with regression coverage.

### P2 — Persistent city and dynamic world
- Expand the compact authored neighborhood toward the approved large, continuous, seed-based city.
- Build residential, commercial, industrial, medical, military, and outskirts districts as approved by the design baseline.
- Implement world seed reproducibility, controlled procedural detail, chunk loading/saving, distant-world state, day/night effects, and world events.
- Exit: connected, explorable city with reliable persistence and controlled performance.

### P3 — Zombie ecology and encounter depth
- Expand beyond the single MVP archetype into the approved zombie-centered threat experience.
- Develop perception, pursuit, sound/visibility response, migration, group behavior, and threat distribution as supported by approved design decisions.
- Keep zombies central without reducing the game to combat alone.
- Exit: threats meaningfully affect exploration, resources, travel, shelter security, and community decisions.

### P4 — Survivor community and settlement management
- Implement recruitment and survivor identity, skills, needs, roles/tasks, resource consumption, shelter operations, relationships, and defense.
- Keep background simulation understandable and avoid repetitive micromanagement.
- Expand safehouse progression into a functioning settlement.
- Exit: the community can sustain itself, respond to threats, and develop through player decisions.

### P5 — Legacy and generational succession
- Implement persistent community history and the approved continuation of play through a successor when the player character dies and succession is possible.
- Define and implement successor eligibility/selection, continuity of assets/relationships/history, and lasting death consequences, respecting unresolved design decisions and approval boundaries.
- Exit: a validated death-to-succession loop that preserves meaningful consequences and long-term continuity.

### P6 — Content, presentation, and player experience
- Replace temporary blockout content with coherent production-quality environments, characters, animation, audio, effects, and readable UI.
- Complete building/interior/roof readability, visual scalability, graphics profiles, settings, and accessibility/localization work within approved scope.
- Evaluate destructibility and other desired presentation features against feasibility and approved decisions; do not silently promise unrestricted destruction.
- Exit: consistent final visual/audio/UX quality across the supported Windows hardware range.

### P7 — Full-game integration, balance, and quality assurance
- Integrate all systems into a coherent long-form progression and 50–100-hour design target.
- Validate saves, migrations, world simulation, NPC autonomy, edge cases, recovery, performance, memory, stability, and offline behavior.
- Run automated tests and source/runtime QA continuously; user manual testing remains deferred.
- Exit: no release-blocking defects, documented known limitations, and repeatable release-candidate evidence.

### P8 — Final release candidate and delivery
- Produce reproducible Windows x86_64 release builds and verify them on representative hardware.
- Complete packaging, versioning, settings defaults, save location/recovery guidance, controls, and user documentation.
- Confirm all bundled assets/tools meet zero-cost and licensing requirements.
- Exit: final release candidate passes the approved release checklist; only then invite the user's first personal playtest.

## 4. Scope and decision integrity

- Confirmed design requirements remain authoritative; this roadmap does not silently convert open proposals into approved features.
- Where exact mechanics, scale, balance, successor rules, procedural-generation parameters, or content volume remain open, complete design work and obtain user approval where required before implementation.
- No feature is considered complete based only on source edits. Runtime evidence is required where behavior is executable.
- Keep one active workstream and prioritize dependencies, risk, and quality.
- No paid tool, service, asset, or compute dependency without explicit approval.
- Do not merge or publish protected project work without the user's explicit approval.

## 5. Status at roadmap creation

- The current MVP source implementation is complete within its intentionally bounded scope.
- The current Godot 4.8 technical validation gate is still **NOT RUN / NOT VERIFIED**; the assistant environment does not currently have the Godot executable, and the repository records GitHub Actions quota/runner limitations.
- No Windows executable, runtime pass, or performance benchmark is claimed.
- P1–P8 are not represented as implemented. Their detailed work packages and acceptance criteria must be elaborated from the approved design baseline as production proceeds.


## P1 initiation update — 2026-12-23

- P1 survival and injury workstream is initiated.
- Added `docs/P1_SURVIVAL_SYSTEM_SPEC.md`, consolidating approved decisions DEC-014, DEC-016–020 and DEC-022–055 into implementation boundaries, persistence requirements, QA gates, and explicit open items.
- P1 is **DESIGN BASELINE RECORDED / IMPLEMENTATION NOT YET STARTED**. The first implementation package is P1-A (state/simulation contracts), after reconciling the exact in-game clock and unresolved DEC-029 encounter-boundary wording.
- P0 Godot runtime validation remains **BLOCKED / NOT RUN** and is not waived by P1 work.


## P2 initiation update — 2026-12-23

- The user explicitly initiated P2 while P0 runtime validation and P1 runtime acceptance remain open. This is a deliberate parallel-priority change, not a declaration that either earlier gate has passed.
- P2 workstream status: **INITIATED**. A dedicated branch, `production/p2-persistent-city`, was created from the current production foundation.
- Added `docs/P2_CITY_WORLD_CONTRACT.md` defining confirmed requirements, constraints, work packages P2-A through P2-G, open decisions, and acceptance evidence.
- P2-A is **IN PROGRESS**. P2-B through P2-G are **NOT STARTED**.
- Confirmed requirements include a continuous seed-based city; residential, commercial, industrial, medical, military, and outskirts districts; an initial connected residential/commercial/industrial sample; controlled procedural detail; chunk streaming/persistence; distant-world state retention; day/night effects; and world events.
- City footprint, chunk dimensions, generation parameters, distant-simulation policy, day length, and event parameters remain open pending architecture and benchmark evidence. No unapproved numerical scale is introduced.
- Advanced zombie ecology remains P3 scope. P2 must provide interfaces without absorbing P3 behavior.
- The first personal user playtest remains deferred until the complete final game and release QA are ready.


## P2 architecture design — 2026-12-23

- Added `docs/P2_ARCHITECTURE_DESIGN.md` on branch `production/p2-persistent-city` (architecture proposal; not implementation).
- Proposed a deterministic data-first world pipeline: global macro model -> chunk data descriptors -> validation -> scene instantiation -> persistent mutation overlay.
- Proposed stable world identity metadata (world ID, seed, generator version, content catalog version, world-data schema), named deterministic random streams, stable entity IDs, and order-independent chunk generation.
- Proposed explicit chunk lifecycle, main-thread scene instantiation, worker threads only for proven thread-safe pure data work, and save-before-unload guarantees.
- Proposed generated immutable base + sparse per-chunk deltas, versioned world persistence separate from P1 domain schema, and compatibility/migration strategy.
- Proposed active/near/distant simulation tiers; distant outcomes use idempotent scheduled events/aggregate state. P3 retains advanced zombie ecology; P4 retains community simulation rules.
- Day/night derives from the existing P1 SimulationClock and must not introduce another gameplay clock. Numerical day/night and streaming parameters remain open.
- P2-A remains IN PROGRESS pending architecture review and approvals. Godot 4.8 runtime and performance validation remain NOT RUN.


## P2 world data contract progress — 2026-12-23

- Added `docs/P2_WORLD_DATA_CONTRACT.md` as a logical data-model proposal companion to `docs/P2_ARCHITECTURE_DESIGN.md`.
- It specifies world identity/version separation, manifest, macro model invariants, chunk descriptor and deterministic stream contracts, persistent deltas, stable entity ownership, event records, snapshot/load ordering and required validation fixtures.
- P2-A remains IN PROGRESS; no implementation/runtime acceptance is claimed. Seed encoding/RNG, chunk dimensions, storage layout, moving-entity ownership and old-world compatibility remain OPEN.


## P2 interface and validation matrix — 2026-12-23

- Added `docs/P2_INTERFACE_VALIDATION_MATRIX.md`, mapping world identity, macro/chunk data, lifecycle, persistence, clock, event, presentation, and P3/P4 adapter interfaces to source status and 20 mandatory automated fixtures.
- Corrected the architecture integration statement against source: current SessionController is MVP objective/reset logic, not a complete lifecycle coordinator; SaveManager v5 does not yet implement whole-world snapshot/restore.
- P2-A remains IN PROGRESS. The new matrix is design/test planning only; no P2 implementation or Godot runtime validation is claimed.


## P2-A event transport and evidence register — 2026-12-23

- Added `docs/P2_WORLD_EVENT_ENVELOPE.md` for generic versioned world-event transport and P3/P4 adapter boundaries.
- Added `docs/P2_DECISION_BENCHMARK_REGISTER.md` with 20 open technical/product decisions and the evidence required before closure.
- Updated P2 interface matrix and architecture references. P2-A remains IN PROGRESS; DB-01..DB-20 remain OPEN. No P2 implementation, Godot runtime test or performance benchmark is claimed.


## Save/restore source-audit reference — 2026-12-23

See `docs/P2_SAVE_RESTORE_BOUNDARY_AUDIT.md` for the source-verified P1 save/restore sequence, the non-atomic in-memory restore limitation, coordinator-owned activation barrier, clock ownership constraints, and SR-001..SR-010 required fixtures. This evidence note is static review only; it does not represent implementation, runtime validation, or closure of P2-A.


## Version compatibility policy reference — 2026-12-23

See `docs/P2_VERSION_COMPATIBILITY_POLICY.md` for the proposed fail-closed compatibility matrix, independent version axes, staged migration ordering, generator/catalog compatibility rules, downgrade/backup safeguards and VC-001..VC-012 required fixtures. This is a technical proposal; version retention, old-generator support, quarantine UX and destructive recovery behavior remain open. No runtime validation is claimed.


## Deterministic generation conformance reference — 2026-12-23

See `docs/P2_DETERMINISTIC_GENERATION_CONFORMANCE.md` for the cross-platform determinism contract: canonical input/seed encoding requirements, isolated named RNG streams, stable ordering and IDs, numeric/hash constraints, chunk-order and thread-schedule independence, versioning triggers, and fixtures DG-001..DG-014. This narrows the semantic requirements for DB-01/DB-02 without selecting the seed width, PRNG, digest, numeric precision, or platform guarantee. It is a proposal; no generator implementation or runtime/cross-platform test is claimed.


## P2-A evidence review update — 2026-12-23

Added `docs/P2_A_EXIT_REVIEW.md` as the consolidated exit-gate record. Source inspection reconfirmed that SaveManager v5 restore is not atomic/staged, SessionController is not yet a lifecycle coordinator, and Godot 4.8 execution is unavailable in the current environment. P2-A remains IN PROGRESS; P2-B..P2-G remain NOT STARTED. P0 runtime and P1 runtime acceptance remain open.


## P2-A logical architecture decisions update — 2026-12-23

The P2-A decision register now records logical contracts for DB-01 (128-bit world seed), DB-02 (SHA-256 domain-separated streams + xoshiro128**), DB-03 (persisted canonical macro snapshot), DB-05 (world-global X/Z coordinate grid), DB-06 (budgeted main-thread-first lifecycle), DB-08 (world-level canonical entity registry), DB-14 (atomic producer outbox/consumer inbox boundaries) and DB-18 (coordinator-quiesced snapshot boundary). These decisions do not imply implementation or runtime acceptance. GDScript conformance, engine integration, fault-injection and physical-storage/performance gates remain open. DB-04, DB-07, DB-09 (physical layout only), DB-11, DB-15..DB-17 and DB-19 remain open; DB-12/DB-13 framework contracts and DB-20 safety behavior are logically specified. P2-A is IN PROGRESS; P2-B..P2-G remain NOT STARTED.

New supporting artifacts: `docs/P2_SEED_RNG_AND_COORDINATE_CONTRACT.md`, `docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md`, and `tools/validation/verify_p2_rng_vectors.py`. The independent Python reference vector passed; Godot 4.8/GDScript runtime validation was not run.


## P2 persistence architecture update — 2026-12-23

DB-10 is logically specified as SHA-256 per canonical record plus a canonical manifest inventory root. DB-09 logical record classes are specified; physical layout candidates A/B/C remain benchmark-open. The persistence contract and PS-001..PS-014 are documented in `docs/P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md`. No physical format or runtime acceptance is implied. P2-A remains IN PROGRESS.


## P2 distant simulation and recovery safety update — 2026-12-23

DB-12/DB-13 framework contracts are documented in `docs/P2_DISTANT_SIMULATION_CONTRACT.md`: hybrid durable events, domain-owned aggregates and canonical entities; event-driven bounded catch-up. P3/P4 own domain semantics and parity acceptance. DB-20 safety behavior preserves source data, tries only verified backup, and blocks unsafe activation rather than silently resetting. Player-facing recovery UX remains a product decision. No runtime acceptance is implied; P2-A remains IN PROGRESS.


## DB-16 decision request prepared — 2026-12-23

`docs/P2_MACRO_AUTHORING_DECISION_PROPOSAL.md` compares fully procedural, hybrid authored-anchor/procedural-graph, and authored-macro/procedural-detail options. The hybrid option is recommended but not approved. DB-16 requires product-owner approval before P2-B implementation. DB-17 numeric scale/density will be decided after comparative macro samples and traversal/readability/performance evidence.


## DB-16 product approval — 2026-12-23

- Product owner approved Option B for the macro authoring/procedural split: authored district/landmark anchors, protected route constraints and macro composition rules, with deterministic seed-driven connecting road graph, secondary streets, parcel structure and local detail.
- DB-16 is APPROVED; P2-B macro-world implementation is authorized within this boundary.
- This approval does not set numeric city footprint, district density, chunk dimensions, road widths, block sizes, building counts or final art catalog. DB-17 remains deferred until comparable P2-B/G samples provide traversal, readability, generation and memory evidence.


## P2-B macro model design baseline — 2026-12-23

- Added `docs/P2_MACRO_WORLD_MODEL_CONTRACT.md` as the P2-B design baseline under approved DB-16 Option B.
- It defines authored district/landmark anchors and protected constraints; deterministic global road graph, secondary streets and parcel structure; canonical macro model fields; initial district connectivity/orientation invariants; fail-closed validation; and MAC-001..MAC-016 fixtures.
- This is a data/validation contract, not a claim that the Godot generator, scene integration or runtime fixtures have been implemented or executed. P2-A remains IN PROGRESS; DB-17 and DB-04 remain open.


## P2-B implementation start — 2026-12-23

Following explicit approval of DB-16 Option B, added the engine-independent macro reference model at `tools/validation/p2_macro_world.py` and 16 reference-level unittest cases at `tools/validation/test_p2_macro_world.py`. The prototype establishes deterministic authored-anchor records, named-stream initialization, abstract global road connectivity, seed-dependent route geometry, fail-closed hard constraints and canonical model hashing. The fixture catalog uses abstract layout units only and does not set production city scale/density.

P2-B is IN PROGRESS (reference prototype stage). The fixture suite has not yet been executed from the committed target checkout. Actual chunk clipping/seam tests, parallel equivalence, full secondary-street/parcel generation, Godot scene/navigation integration and runtime/performance validation remain open. P2-A remains IN PROGRESS.


## P2-B / DB-04 representative chunk geometry fixture — 2026-12-23

- Added `tools/validation/p2_chunk_benchmark.py` and `tools/validation/test_p2_chunk_benchmark.py`: a deterministic three-district abstract-world fixture with road polylines, parcel/building footprints, southern expansion connector and low/typical/stress detail densities.
- Candidate sweep (experiment inputs only): 20×20, 40×20, 20×40, 40×40, 80×40, 80×80. Typical-density results and fixture hashes are in `docs/P2_CHUNK_DIMENSION_BENCHMARK_PLAN.md`.
- 11 Python unit tests pass locally; Python bytecode compilation also passes. The committed test was strengthened with a golden fixture hash. This is engine-independent geometric evidence only.
- Geometry shows the expected trade-off: smaller chunks create more occupied cells/object references/road seam splits; larger chunks reduce those counts but concentrate more objects per chunk. No candidate wins on these proxies alone.
- Godot 4.8 scene instantiation, Navigation, memory, frame-time, streaming and save/load measurements remain NOT RUN. The fixture uses abstract world units and does not approve physical city scale.
- DB-04 remains OPEN; no chunk dimensions are approved. P2-B remains IN PROGRESS; P2-A remains IN PROGRESS.


### DB-04 fixture connectivity check — 2026-12-23
The three-district benchmark fixture now includes an explicit geometric road-network connectivity check. The expanded suite passes 12/12 locally; Python compile checks pass. This does not certify Navigation connectivity or Godot runtime behavior. DB-04 remains OPEN with no selected chunk dimensions.


## DB-04 seam clipping and ownership hardening — 2026-12-23

- Extended the engine-independent chunk geometry runner with deterministic segment-piece records: one chunk owner per positive-length interval, source parameter bounds, reconstructed endpoints, stable seam connector identifiers and deterministic piece ordering.
- Made the rule explicit: midpoint ownership with mathematical floor; exact grid-line segments belong to the positive-side cell; rectangle ownership remains half-open; zero-length road segments produce no owned piece.
- Added tests for diagonal corner crossings, tangent/grid-corner contact, zero-length input, endpoint reconstruction, interval continuity, connector agreement and repeatability. These newly committed tests have not yet been executed from the exact committed checkout; no pass count is claimed.
- This is geometric policy evidence only. Godot mesh clipping, Navigation seams, SceneTree instantiation, memory, frame-time, streaming and save/load behavior remain unverified. DB-04 remains OPEN and no chunk dimensions are approved. 

## P2 execution acceleration update — 2026-12-23
The product owner requested faster end-to-end P2 completion through the Godot 4.8 test gate, with fewer unnecessary handoffs while retaining evidence and approval boundaries. Execution remains dependency-ordered and zero-cost; open product decisions still require confirmation, and unverified behavior is not marked complete. During DB-04 review, seam connector identity was corrected so adjacent source segments of the same road share a boundary-vertex connector; a regression fixture was added. Exact committed test execution remains pending because the current container cannot resolve GitHub for checkout. No Godot runtime validation is claimed.


## DB-04 verification reconciliation — 2026-12-23

The current committed `test_p2_chunk_benchmark.py` contains 17 test methods. Earlier 12/12 PASS references describe a prior revision only; the current exact committed suite has not been executed from a checkout. Independent reconstructed Python screening covered 100,000 segment partition cases and 5,000 adjacent-polyline seam-continuity cases, without claiming the committed unittest suite passed.

The current blockout dimensions are Godot spatial units but are not calibrated to intended real-world city scale. The abstract benchmark fixture cannot approve physical chunk dimensions. Godot 4.8 runtime, Navigation, scene-instantiation, memory, frame-time, streaming and save/load validation remain NOT RUN. DB-04 remains OPEN; no chunk dimensions are approved.


## DB-04 source-scale calibration update — 2026-12-23

A broader static audit identified gameplay-relative anchors in the current MVP source (player collision height 1.8 units, movement speed 4.5 units/s, interaction ranges 2.0–3.5 units, orthogonal camera size 18.0, ground plane 40×40 units). These values do not establish a real-world metre conversion or final city scale. No P2 macro generator, production city scene, or chunk streamer exists in the source tree yet. Keep DB-04 candidates in abstract/world units; do not infer 1 unit = 1 metre. A representative authored 3D district sample, explicit traversal/readability calibration, seam correctness, and Godot 4.8 runtime measurements are still required before selecting chunk dimensions. DB-04 remains OPEN; no candidate approved.


## Reference-scale compatibility review — 2026-12-23

Static source review found authored proxies compatible with a metre-like convention (1.75–1.8-unit humanoid bodies, 1.0×1.9 door, 5-unit road, 1.1-unit sidewalk, 3.8-unit lamp, 2.0×4.0 vehicle body, and 7×4×6 buildings). The player visual mesh conflicts with its 1.8-unit collision capsule, and all geometry remains prototype/blockout content rather than measured production scale. Recommendation pending product-owner approval: define 1 Godot world unit = 1 metre as the coordinate convention, then calibrate humanoid visual/collision, clearances, road section, camera and traversal in Godot 4.8. The 1 unit = 1 metre reference-scale convention is APPROVED; do not use it alone to select chunk dimensions. DB-04 remains OPEN for candidate benchmarking; no chunk candidate approved; runtime calibration NOT RUN.


### Complete authored-geometry inventory — 2026-12-23
A recursive source-tree inventory found exactly 9 `.tscn` scenes and **no imported 3D model assets** (`.glb`, `.gltf`, `.fbx`, `.obj`, `.blend`, `.dae`), and no `.tres` resources. All current 3D scale evidence is therefore hand-authored primitive proxy geometry, not production art or externally calibrated models. Additional props are consistent with a metre-like convention (crate ≈0.95×0.72×0.8; hazard visual 1.6×0.35×1.6; pickup visual 0.65 cube; water source diameter 0.84 and height 0.55). This strengthens internal consistency but does not independently establish intended real-world scale. The main player visual/collision mismatch remains a calibration issue. No door collision/interactive doorway clearance, stair geometry, multi-floor building, or production vehicle asset exists in the current scene inventory. **Approved convention:** 1 Godot world unit = 1 metre. Keep proxy dimensions provisional and calibrate in Godot 4.8. DB-04 remains OPEN for Chunk-dimension benchmarking; no chunk size selected.


### DB-04 scale convention approval — 2026-12-23
**APPROVED by product owner:** 1 Godot world-space unit = 1 metre. This is the project's coordinate-scale convention. Existing authored primitive dimensions remain provisional proxy content and are not certified production measurements. Godot 4.8 runtime calibration has NOT RUN; player visual/collision alignment and physical clearances still require calibration. This approval does not select a Chunk dimension: candidate Chunk sizes remain experimental and must be benchmarked before selection. DB-04 remains OPEN only for the physical Chunk-dimension decision/benchmark; the reference-scale convention itself is APPROVED.


## P2-A prepared restore and RNG implementation update — 2026-12-24

- Added participant-scoped prepared restore plans for the P1 authorities, preflighted world restore nodes, and moved checkpoint capture before the COMMITTING transition. Preparation failure now aborts before any live mutation.
- Added source assertions for participant plan deep-copy isolation/ownership and a GDScript P2SeedRng implementation with normative SHA-256/xoshiro128** vector, bounded sampling, weighted selection and world-global floor-coordinate fixtures.
- Source writes were read back from GitHub. The new Godot test scripts have not been executed; no parser/runtime/conformance pass is claimed. P2-A remains IN PROGRESS; P2-B remains reference-prototype stage, and later P2 workstreams remain unimplemented.


## P2 implementation progress — 2026-12-24

- P2-A source progress: participant-specific prepared restore, pre-commit world-node preflight, canonical v6 single-record save integrity envelope and signal-emission source guard are implemented. P2-A remains IN PROGRESS pending remaining integration/compatibility work and final engine validation.
- P2-B now includes a hardened Python reference, canonical macro snapshot codec, actual geometric clipping/seam reference fixtures, a pure-data GDScript macro generator and a 16-assertion GDScript test script. Python reference suite now has 19 test methods. Neither updated Python suite nor new GDScript tests were executed in this turn.
- P2-B remains IN PROGRESS: exact GDScript/Python parity, full secondary-street/parcel templates, landmark catalog, parallel equivalence, Godot scene/navigation and performance remain open.
- P2-D is the next architecture-sequenced foundation before P2-C expansion. DB-17 city footprint/density and DB-04 physical chunk dimensions remain open; no numeric production choices are inferred from abstract fixture coordinates.


## P2-D chunk foundation progress — 2026-12-24

- Added P2_D_CHUNK_FOUNDATION_CONTRACT.md to reconcile chunk descriptors/deltas with world-level dynamic entity ownership and document lifecycle safety.
- Added Python reference module and 25 test methods for signed chunk keys, clipped deterministic descriptors, seam connectors, sparse deltas, integrity/revision CAS, entity registry/index movement and lifecycle tokens.
- Added GDScript counterparts scripts/p2_chunk_world.gd and scripts/p2_chunk_lifecycle.gd plus 30 assertion fixtures in tests/p2_chunk_world_test.gd.
- Source writes/read-backs verified. The new Python and GDScript suites were NOT RUN. Physical chunk dimensions, persistence layout, Navigation/SceneTree integration and performance budgets remain unselected/unverified.


## P2-D world persistence and unload barrier — 2026-12-24

- Added Python WorldPersistenceStore and GDScript P2WorldPersistence to aggregate macro snapshot, immutable chunk descriptors, chunk deltas and world-level dynamic entity registry into canonical integrity-checked world snapshots.
- Added strict expected world/macro identity restore, canonical chunk ordering, dimension-policy consistency, and derived spatial-index rebuild on demand.
- Dirty chunks block unload and application snapshots until the delta is committed with expected revision; runtime loaded state and spatial indexes are not persisted.
- Python chunk/world suite now has 33 test methods; GDScript chunk/world suite has 46 assertions. Neither suite was executed in this turn. DB-04/DB-09/DB-11 remain open; no production chunk size or physical storage format has been selected.


## Current production reconciliation — P2 source completion and P3 proposal (2026-12-24)

This addendum supersedes the older roadmap-creation status and earlier P2 progress notes where they conflict:

- **P0:** source foundation and source-level readiness are integrated; Godot import/runtime, Windows export and target-device performance remain separate unverified acceptance gates.
- **P1-A–P1-F:** source integration is complete for the current connected sample; runtime, migration, balance and gameplay acceptance remain pending. Unapproved balance values remain provisional.
- **P2-A–P2-G:** source integration is complete for the approved six-family connected sample. This includes versioned authored macro/catalog data, deterministic district content, chunk lifecycle/materialization/streaming, persistence and restore, durable generic event infrastructure, distant simulation and time presentation. It does not claim full-city scale, final art, measured performance, Godot runtime acceptance or completion of the final product.
- Current source/test baseline: `84fdd33c7d8d350d9828287f3d687c4aa97d2779`; the active branch head may be ahead by documentation-only reconciliation commits. Static Python inventory: 200 unittest methods across 10 modules plus RNG vectors; latest-head execution is NOT RUN. The eight Godot SceneTree fixtures and Godot parser/runtime remain NOT RUN.
- **P3 is the next production workstream, but implementation is not yet authorized.** `docs/P3_ZOMBIE_ECOLOGY_PROPOSAL.md` presents architecture options, a recommended near/far hybrid, sensory-model options and a staged work package. Product-owner approval is required before P3 implementation; all numeric P3 tuning remains unselected.
- The current project remains a production-in-progress. The user's first personal playtest is still deferred until the complete approved game and release QA are ready. Do not present an intermediate MVP/P2 build as final delivery.
