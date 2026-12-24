# AFTER ZERO — P2-A Exit Review and Execution Gates

**Review date:** 2026-12-24  
**Active work branch:** `work/p2-b-catalog-integration` (review observations from the production base remain historical unless re-read on this branch)  
**Disposition:** **P2-A source implementation is integrated; runtime/evidence acceptance remains pending.**  
**Scope:** This review consolidates the latest source inspection and prevents documentation progress from being mistaken for runtime acceptance.

## 1. Historical P1 baseline (superseded by the current source reconciliation below)

The following findings describe the pre-integration baseline observed on 2026-12-23. They are retained as history and must not be read as the current branch state.

The following files were fetched from the active P2 branch:

- `scripts/save_manager.gd` — blob `bdd0e7972c0cefd9f4f0bc810085355d381a097e`
- `scripts/session_controller.gd` — blob `b1d2a6492d287d7cac7affa286940ee1bc3ea275`
- `scripts/simulation_clock.gd` — blob `9ab38b466cbaacbbe64402c2a121c8b581592d1a`
- `project.godot` — blob `f75dc5c626c66c57bd661660280808329a9ba28e`

Findings:

1. SaveManager remains schema v5 and migrates v1-v4 to v5. It has temp-file replacement and backup fallback, but no world identity, macro model, chunk manifest/delta, or durable world-event state.
2. Load validates the payload before mutation, but then mutates SimulationClock and several domain authorities sequentially. A later restore failure can leave earlier authorities changed. World/inventory/entity restoration is deferred through `call_deferred`, while `load_game` returns success immediately. This is not an all-or-nothing staged restore or activation barrier.
3. SessionController currently owns only the MVP objective/reset behavior. It is not the exclusive world/run lifecycle coordinator required by the proposed architecture.
4. SimulationClock exposes direct restore/reset/progression controls. Exclusive mutation authority is not currently enforced by a coordinator.
5. The project targets Godot 4.8 and GL Compatibility.

## 2. Validation status

The committed unified runners are the authoritative validation entry points. A previous Python pre-Godot runner execution returned exit code 0 and the P2 RNG golden-vector verifier passed; this is historical evidence only and predates the latest source/test additions. The current inventory is 200 Python unittest methods across 10 files plus the RNG verifier, and the latest-head suite is NOT RUN. This does not certify Godot parsing, GDScript parity, SceneTree/runtime behavior, storage durability, Windows export or performance.


## 3. P2-A architecture baseline and source implementation

The linked P2 documents define the following architectural constraints:

- one authoritative SimulationClock; P2 derives day/time and does not add another clock;
- explicit world identity and independent version axes;
- deterministic, canonical generation inputs and isolated named random streams;
- global macro topology with chunk-local detail and explicit seams;
- pure data generation separated from main-thread scene instantiation;
- immutable generated base plus sparse persistent mutations;
- one lifecycle/save coordination boundary and a staged restore/activation barrier;
- active/near/distant simulation tiers, with distant consequences represented by aggregates and scheduled events;
- at-least-once event transport with durable consumer receipts for idempotent effects;
- P2 owns generic infrastructure only; P3/P4 own their domain event types and rules;
- fail-closed compatibility and preservation of the last valid save.

The current branch now integrates the coordinator, staged SaveManager restore and rollback checkpoint, world persistence snapshot/manifest, entity and event records, and readiness/activation barriers at source level. Execution and platform durability remain unverified.

## 4. Mandatory evidence gates

| Gate | Decision IDs | Required evidence | Blocks |
|---|---|---|---|
| Deterministic identity and RNG | DB-01, DB-02, DB-05 | GDScript implementation and execution of SRNG-001..SRNG-014; logical contracts are specified | P2-B |
| Macro graph and authoring split | DB-16, DB-17 | connected three-district fixtures, alternate routes, sample footprint/readability review | P2-B scale approval |
| Chunk geometry and lifecycle | DB-04, DB-06, DB-07, DB-11 | Godot 4.8 seam/navigation prototype, cancellation/thread-safety, frame-time and memory measurements | P2-D / P2-G |
| Persistent entity ownership and storage | DB-03, DB-08, DB-09, DB-10 | registry/index consistency fixtures, save/load latency, write amplification, corruption isolation and recovery | P2-D |
| Snapshot and compatibility | DB-18, DB-19, DB-20 | coordinator barrier design, failure-injection tests, migration matrix, recovery UX decision | P2-D |
| Distant simulation and event durability | DB-12, DB-13, DB-14 | parity/catch-up fixtures, overdue-event bounds, crash-point and duplicate-delivery tests; DB-14 logical transaction boundary is specified | P2-E / P2-F |
| Day/night presentation | DB-15 | visual/readability review and renderer measurements, with gameplay clock unchanged | P2-F |

The P3/P4 event payload catalogs remain explicitly out of P2 scope until their domain contracts exist.

## 5. P2-A exit criteria

P2-A may exit only when:

1. The architecture and data/event/version contracts have no contradictory ownership or lifecycle rules.
2. The P1 save/restore integration plan defines an exclusive coordinator, staged candidate restore, commit/rollback behavior, and activation barrier.
3. Every DB item required before P2-B has a recorded decision and evidence, or is explicitly classified as a non-blocking implementation parameter with an agreed later gate. DB-08 and DB-14 logical contracts are now specified; their implementation/physical-storage acceptance remains open.
4. A free local Godot 4.8 validation path is available and can actually run; otherwise runtime-dependent gates stay blocked.
5. All documents and cross-references are read back from GitHub after updates.

## 6. Current status — authoritative source reconciliation (2026-12-24)

- **P2-A:** source integration complete: staged SaveManager restore, coordinator lifecycle/snapshot barrier, schema-v5 world snapshot and record manifest, exact compatibility registry, entity/event/aggregate records, rollback checkpoint and runtime-readiness gate. Runtime fault-injection, migration, disk durability and Godot acceptance remain pending.
- **P2-B:** source integration complete: versioned six-family authored macro catalog v2, exact-version catalog registry, landmark archetype validation, v1-to-v2 migration, startup/restore handshake and replaceable primitive placeholder archetypes. Runtime catalog/SceneTree/navigation acceptance remains pending.
- **P2-C:** source integration complete: geometry-derived frontage sites, bounded parcel generation, connected local-street spurs, six-family deterministic composition and canonical content envelope. Python/GDScript execution and geometry acceptance remain pending.
- **P2-D:** source integration complete: chunk provenance/semantic validation, half-open projections, persistent-delta handoff, SceneTree runtime bridge, typed-key streaming planner and lifecycle/readiness barriers. Godot SceneTree/navigation/seam acceptance remains pending.
- **P2-E:** source integration complete: versioned aggregates, outbox/inbox transaction hooks, bounded event dispatch/reconciliation, retry-safe adapter validation and fixture reducer parity. P3/P4 domain handlers are outside P2 scope. Execution remains pending.
- **P2-F:** source integration complete: read-only authoritative-clock adapter, cached presentation curve, renderer controller and startup integration. Visual/readability and runtime acceptance remain pending.
- **P2-G:** initial engineering scale baselines and comparative fixtures are integrated; no runtime performance benchmark is claimed. Target-device frame-time, memory, Navigation, streaming and persistence measurements remain pending.
- The previously recorded unified Python pre-Godot runner **PASS** is historical (all discovered tests plus RNG vectors; exit code 0) and predates the current 200-method inventory. Latest-head Python execution is **NOT RUN**. The Godot unified runner remains **NOT RUN**. No P2 section is runtime-accepted.
- P0/P1 runtime acceptance remains separate and open; user manual testing remains reserved for the first deliverable build.



## Restore coordinator design update — 2026-12-23

Created `docs/P2_RESTORE_COORDINATOR_CONTRACT.md` with the concrete lifecycle state machine, validate/prepare/commit participant API, restore generation cancellation rules, clock/event activation barrier, snapshot protocol, typed failures and RC-001..RC-014 fixtures. This closes the logical restore/snapshot barrier design for DB-18. It does not resolve physical persistence layout (DB-09/DB-14), implement the coordinator, or close P2-A. Current P1 SaveManager still violates the contract and requires refactoring.


## Entity ownership and event durability design update — 2026-12-23

Created `docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md` (blob `21613642fd02ae9f34cdce1c55384ee8531d7069`). DB-08 is CLOSED at logical-contract level: world-level canonical entity registry, chunk-derived spatial indexes. DB-14 is CLOSED at logical-contract level: producer mutation+outbox commit together and consumer domain effect+inbox receipt commit atomically; delivery remains at-least-once. Physical registry/event storage layout, compaction, batching and performance remain OPEN under DB-09/DB-11/DB-14 implementation gates. EO-001..EO-016 are required fixtures, not executed tests. P2-A remains IN PROGRESS.


## Seed/RNG/coordinate design update — 2026-12-23

Created `docs/P2_SEED_RNG_AND_COORDINATE_CONTRACT.md` (blob `56c6ee04fdd3ca53d5eaf1a904ba736db080b581`). DB-01 is logically set to a 128-bit seed encoded as 16 bytes/32 lowercase hex characters; DB-02 to SHA-256 domain-separated subsystem streams with xoshiro128**; DB-05 to a world-global X/Z origin with signed chunk coordinates and mathematical floor. The normative golden vector and SRNG-001..SRNG-014 are defined. These decisions are not implemented or runtime-tested. DB-04 chunk dimensions remain open. P2-A remains IN PROGRESS.


## Local reference conformance check — 2026-12-23

Added `tools/validation/verify_p2_rng_vectors.py` (blob `b8e50a4120426b8764120edf07e54086c8708ec5`). The equivalent standard-library reference calculation was executed locally and matched the canonical SHA-256 digest, initial xoshiro128** state, first eight outputs and negative-coordinate floor fixtures. This is independent reference validation only; the Godot/GDScript implementation and Godot 4.8 runtime remain untested. P2-A remains IN PROGRESS.


## Macro snapshot and threading policy update — 2026-12-23

DB-03 now specifies an authoritative persisted macro snapshot with provenance/hash; restore must not silently regenerate an existing world under changed generator code. DB-06 specifies budgeted main-thread lifecycle orchestration first, with workers restricted to pure data after equivalence/thread-safety/cancellation proof. Required MS-001..MS-005 and TH-001..TH-005 fixtures were added to the interface validation matrix. These decisions are logical policy only; implementation and benchmarks remain open. P2-A remains IN PROGRESS.


## Persistence and integrity design update — 2026-12-23

Created `docs/P2_PERSISTENCE_LAYOUT_AND_INTEGRITY_CONTRACT.md` (blob `5251d2f549fa7bbc0376ae73eb7ce7c0c8bbeaae`). DB-10 is logically selected as SHA-256 per canonical record plus a canonical sorted manifest inventory root. DB-09 logical record decomposition is selected; physical alternatives A/B/C (monolithic, partitioned manifest, hybrid snapshot+journal) remain benchmark-open. PS-001..PS-014 are required but not executed. This design does not close P2-A or imply runtime/power-loss acceptance.


## Distant simulation and recovery safety update — 2026-12-23

Created `docs/P2_DISTANT_SIMULATION_CONTRACT.md` (blob `69895da40159408cfe98bb7175410682b2619c77`). DB-12 framework policy is hybrid events + domain aggregates + canonical unique entities; DB-13 is event-driven bounded catch-up. P3/P4 domain behavior and numeric budgets remain open. DB-20 safety behavior is preserve source, attempt verified backup, otherwise block activation; no silent reset/regeneration/overwrite. DS-001..DS-010 are required but not executed. P2-A remains IN PROGRESS.


## Consolidated logical decision disposition — 2026-12-23

Logical/framework decisions specified: DB-01, DB-02, DB-03, DB-05, DB-06, DB-08, DB-10, DB-12, DB-13, DB-14 and DB-18. DB-20 safety behavior is also specified (preserve source, try verified backup, then block activation). DB-09 logical record decomposition is PARTIAL; physical layout remains benchmark-open. Product/design decisions DB-16/DB-17, compatibility policy DB-19 and recovery UX remain open; DB-04, DB-07, DB-11, DB-15 also require measurement or design approval. None of these logical contracts imply implementation acceptance. P2-A remains IN PROGRESS; P2-B..P2-G remain NOT STARTED.


## DB-16 product approval packet — 2026-12-23

Created `docs/P2_MACRO_AUTHORING_DECISION_PROPOSAL.md` (blob `fda34703bc2c47d9ca7c8d65ec122bb576e2fc0e`). Three macro authoring splits are compared; Option B (authored anchors/constraints plus procedural graph/detail) is recommended but remains unapproved pending product-owner decision. DB-17 final city footprint/density is deferred until comparable P2-B/G measurements.


## P2-B start authorization and reference prototype — 2026-12-23

DB-16 Option B is approved. P2-B is no longer NOT STARTED: its first engine-independent reference implementation has been added in `tools/validation/p2_macro_world.py`, with 16 reference-level unittest cases in `tools/validation/test_p2_macro_world.py` mapped to MAC-001..MAC-016. The prototype covers canonical model records, named RNG initialization, deterministic abstract road connectivity, seed-dependent route geometry, hard-constraint failure and model hashing.

This does not satisfy P2-A exit gates and does not constitute the production Godot generator. Chunk clipping/seam ownership, actual parallel equivalence, scene/navigation integration, secondary streets/parcels and runtime/performance acceptance remain unimplemented or unverified. P2-B: IN PROGRESS (reference prototype stage). P2-A: IN PROGRESS.


## Implementation checkpoint — 2026-12-23

Added and registered `WorldSessionCoordinator`; restore now passes through an explicit generation-scoped lifecycle barrier, player physics/input is gated during restore, and P1 world restoration is synchronous rather than deferred. Startup waits for sibling scene nodes to finish readiness before applying world-group state. The normalized save candidate is validated before live mutation.

This is **not** P2-A exit evidence. The current commit phase does not yet retain and reinstate prior participant state on an unexpected mid-commit failure; true prepare/commit rollback, event-dispatch gating, coherent save snapshots, participant fault injection, and Godot 4.8 runtime validation remain open. No runtime tests are claimed. 


## Transactional restore checkpoint — 2026-12-23

The P1 restore path now captures a prior-state checkpoint before the first live mutation. The checkpoint includes the complete HealthAuthority deduplication/periodic timestamps, the expanded SurvivalState (needs, environment sample/protection inputs, illness/exposure state and remainders), InjurySystem records and source-event IDs, zombie-infection case and bite/treatment receipts, TreatmentSystem state, InventoryManager state, SimulationClock time/remainder/sleep/pause flags, player transform/needs, objective state, and the currently loaded searchable-container, pickup, zombie and safehouse values.

The save schema is now v6. v1-v5 inputs are normalized through an explicit v5-to-v6 migration that initializes newly persisted HealthAuthority and SurvivalState fields; v1-v4 migration defaults are preserved. Restore failures after commit begins invoke rollback in reverse participant order, restoring the clock last. A successful rollback returns the coordinator to the previous active state; any rollback failure leaves `NO_ACTIVE_WORLD` with the clock disabled. The simulation clock also refuses to emit fixed-step updates unless the coordinator reports an active world.

**This is an implementation checkpoint, not P2-A exit evidence.** The current restore still lacks participant-specific pure prepare objects and deterministic failure-injection hooks. The event barrier currently gates fixed-step clock dispatch only; arbitrary domain/UI signals and all external event producers are not yet centrally buffered or suppressed. The save operation itself still does not quiesce at a single authoritative simulation-step boundary, and save file integrity/reopen verification remains incomplete. The new GDScript changes have only passed source-level structural checks and GitHub read-back verification; Godot 4.8 parser/import/runtime and migration/fault-injection suites have NOT RUN. P2-A remains IN PROGRESS / NOT EXITED.

## Notification barrier and save snapshot update — 2026-12-23
The restore coordinator now buffers signal notifications from the audited P1 domain systems and the SimulationClock while the lifecycle is quiesced. Candidate notifications flush after successful activation; rollback discards candidate notifications and flushes only notifications produced while restoring the prior state. Rollback failure discards pending notifications and leaves the world inactive with the clock disabled. EncounterCoordinator was included in the audited signal producers.

SaveManager now captures under a coordinator-owned synchronous quiescence boundary, rejects a save invoked from inside fixed-step signal dispatch, and reopens/validates the temporary serialized file before atomic replacement/backup rotation. The P1 foundation test script now contains coordinator checks for lifecycle transitions, buffered notifications, rollback success/failure, stale generation, and snapshot exclusion.

These are source changes and test authoring only. The new tests have NOT RUN. No Godot 4.8 binary was successfully obtained or executed in the current container during this checkpoint. The official Godot 4.8 stable Linux x86_64 release is available as a free portable download, but availability of an official artifact is not evidence that this environment can retrieve or execute it.

Still open: arbitrary external/direct signal producers are not mechanically intercepted; participant-specific prepare objects and per-participant deterministic failure injection are incomplete; snapshot canonicalization and persisted cryptographic integrity envelope are incomplete; migration and fault-injection tests have not executed. **P2-A remains IN PROGRESS / NOT EXITED.**

## Save v6 regression and failure-injection coverage — 2026-12-23
The existing smoke test was stale after the schema v6 change. It has now been updated from v5 labels and _migrate_to_v5 calls to v6 and _migrate_to_v6. A legacy v5 fixture explicitly removes the v6-only HealthAuthority and expanded SurvivalState fields and checks v5-to-v6 normalization. The suite includes debug-only failure injection after ten restore commit boundaries (clock, eight participant/world commits, and player state), checks successful rollback restoration, and checks fail-closed behavior when rollback is deliberately forced to fail.

SaveManager exposes these injection seams only in debug builds. Source review confirms all ten sites are placed after the corresponding successful commit, and forced rollback failure is passed to the coordinator before it can reactivate the world. The new smoke tests are authored and read back, not executed. A fresh structural source pass returned 16/16 checks; this is not a GDScript parser or runtime result.

Godot 4.8 stable is available as an official free Linux x86_64 portable build, but the current container cannot resolve github.com and did not retrieve the binary. P2-A remains IN PROGRESS / NOT EXITED.


## Prepared restore and deterministic RNG implementation update — 2026-12-24

The previous participant-prepare gap is partially closed in source. The P1 restore authorities now expose participant-scoped prepared snapshot APIs, including separate TreatmentSystem medical/treatment plans. SaveManager prepares and deep-copies all participant candidates, preflights world-node restore adapters and persistent IDs, and captures the prior checkpoint while still in PREPARING. It enters COMMITTING only after these steps succeed. Nine new P1 foundation assertions cover deep-copy isolation and participant ownership. These assertions are authored/read back, not executed.

The GDScript deterministic seed/RNG implementation now exists in scripts/p2_seed_rng.gd, with 20 golden-vector and coordinate assertions in tests/p2_seed_rng_test.gd. This implements the selected DB-01/02/05 logical algorithm at source level; execution and cross-platform conformance remain open. No P2-A exit is claimed. Remaining source-level work includes the complete signal-producer audit/guard, canonical snapshot representation and persisted integrity envelope, plus end-to-end migration/rollback evidence. P2-A remains IN PROGRESS.


## Signal producer audit and source guard — 2026-12-24

A complete source scan of all 23 GDScript files under scripts/ found zero direct signal emissions using .emit(...) or emit_signal(...); audited signal publication currently routes through the coordinator dispatch path. Added tools/validation/check_signal_dispatch.py plus four unittest cases to reject direct emissions in future source changes and allow the coordinator's Callable-based dispatch implementation. The source scan result is observed from GitHub-fetched files; the new Python guard/test has been authored and read back but has NOT been executed. This is a repeatable source-level guard, not an engine-enforced interception mechanism. P2-A remains IN PROGRESS; canonical snapshot serialization and persisted integrity envelope remain open.


## Canonical P1 save integrity envelope — 2026-12-24

SaveManager now writes schema-v6 P1 session payloads as a canonical single-record integrity envelope. Recursive canonical JSON sorts dictionary keys, rejects non-finite/unsupported values and preserves array order. Each record stores exact UTF-8 byte length and SHA-256; a canonical manifest inventory header is separately hashed as the manifest root. Load verifies canonical outer framing, exact envelope field set, record length/hash, manifest root, record schema/revision and canonical inner payload before passing the decoded dictionary to the existing migration/compatibility validator. Legacy unwrapped v1-v6 saves remain readable; newly generated saves use the envelope.

This closes the missing source-level persisted integrity wrapper for the current P1 session save, but it is intentionally only a transitional one-record envelope. It does not implement the final P2 multi-record world manifest, macro/chunk/entity/event partitions, journal, outbox/inbox persistence, multi-record atomicity, or platform durability. SHA-256 detects accidental corruption but does not authenticate data. Added 14 engine-side assertions in tests/p2_save_integrity_test.gd; authored/read-back only, NOT RUN. P2-A remains IN PROGRESS / NOT EXITED.


## P2-B macro reference hardening — 2026-12-24

The Python macro reference now validates canonical authored-catalog hashes, required directional anchors, deterministic connected road topology, alternate routes, hard/soft constraint resolution, stable edge/constraint identities, symmetric node adjacency, endpoint geometry, provenance and canonical model hash. A canonical macro snapshot serializer/restorer rejects noncanonical, corrupt and unsupported-schema records. The test suite was expanded to 19 methods, including real polyline clipping/seam continuity against the existing abstract DB-04 geometry helper. Source and tests were written and read back; the Python suite was NOT RUN in this turn. This does not constitute a production GDScript generator, parallel equivalence, Godot Navigation, or runtime acceptance. P2-B remains IN PROGRESS.


## P2-B GDScript macro generator checkpoint — 2026-12-24

Added a pure-data GDScript macro graph generator and canonical snapshot codec in `scripts/p2_macro_world.gd`, consuming the shared `P2SeedRng` API. Added 16 GDScript assertions in `tests/p2_macro_world_test.gd`. The source-level implementation covers canonical authored-catalog hashing, required district anchors, deterministic road topology, stable edge/constraint identities, hard/soft route handling, adjacency/geometry/provenance validation and strict snapshot restore. The fixture coordinates are abstract only. The new GDScript tests have NOT RUN; GDScript/Python byte parity, secondary street/parcel authoring, landmark catalog, Godot scene/navigation integration and performance remain open. P2-B remains IN PROGRESS.


### Extended direct-signal source scan — 2026-12-24

After adding the P2 macro/chunk/persistence GDScript modules, the full scripts/ directory was fetched from the project branch and scanned in two batches: 27 GDScript files, zero direct .emit(...) or emit_signal(...) call sites. The Python guard/test remains authored but not executed.


## Generic event transport and world snapshot v2 — 2026-12-24

Added the generic P2 event queue in GDScript and Python, with deterministic due ordering, idempotent scheduling, conflicting identity rejection, dispatch/redelivery, inbox receipt replay protection, resolution gating, cancellation and quarantine. The queue is included in P2 world snapshot schema v2. Schema-v1 snapshots migrate to an empty event queue after integrity verification. Python and GDScript regression fixtures are authored and read back, NOT RUN.

This closes a source-level generic transport gap only. It does not complete the P2-A exit criteria: durable physical storage/atomic commit, full event crash-point acceptance, catalog compatibility policy and other architecture gates remain open. P2-A remains IN PROGRESS.


## P2-E generic region aggregate storage checkpoint — 2026-12-24

Added an opaque P3/P4 region aggregate envelope with canonical integrity, stable domain/region identity, schema version, monotonic revision and authoritative simulation timestamp. The Python and GDScript stores enforce compare-and-swap and persist aggregates in world snapshot schema v3. Schema-v1 and schema-v2 world snapshots have explicit integrity-first migrations to v3.

This does not implement domain aggregate semantics, deterministic catch-up, active/distant conversion or P3/P4 adapter parity. P2-E remains IN PROGRESS; tests are authored/read back but NOT RUN.


## P2-B chunk scene materializer checkpoint — 2026-12-24

Added `P2ChunkMaterializer`: validated road descriptors become simple box-mesh scene nodes using explicit caller-supplied road dimensions, and landmarks instantiate only from an explicit archetype-to-PackedScene map. The materialized root remains unparented until the caller publishes it on the main thread. No resource path, road width, art asset, collision, navigation or production startup default is inferred.

The GDScript fixture is authored/read back but NOT RUN. This is a source implementation, not engine-tested scene/navigation proof. Production catalog and startup integration remain open; P2-B remains IN PROGRESS.


## P2-E aggregate/event transaction hooks — 2026-12-24

Added staged aggregate-plus-outbox and aggregate-plus-inbox transaction APIs. Each operation validates on isolated copies, then publishes aggregate/event state under one world snapshot revision; failures leave the original in-memory store unchanged. This establishes a reusable P2 boundary for P3/P4 region adapters, but no domain formulas, active/distant handoff, bounded catch-up scheduler or disk durability is implemented. P2-E remains IN PROGRESS.


## P2-E bounded event dispatcher checkpoint — 2026-12-24

Added a generic coordinator that processes due and unreceipted events under an explicit caller-supplied budget, orders by simulation time and stable ID, defers remaining work, quarantines unknown required adapters, and retries transient failures through the existing at-least-once queue. Successful handlers commit aggregate + inbox receipt + resolution atomically. No P3/P4 handler or continuous catch-up formula is supplied. P2-E remains IN PROGRESS; tests are authored/read back but NOT RUN.


## P2-E session barrier integration — 2026-12-24

Bounded distant event processing is now owned by each P2WorldSession and routed through WorldSessionCoordinator, which rejects dispatch unless the session lifecycle is ACTIVE. The existing snapshot quiescence barrier therefore freezes dispatch during world capture. Tests cover active processing and rejection while quiesced; fixtures are authored/read back but NOT RUN. No P3/P4 adapters are connected to the main scene.


## P2-F world time adapter checkpoint — 2026-12-24

Added `P2WorldTimeAdapter` and `docs/P2_WORLD_TIME_PRESENTATION_CONTRACT.md`: a read-only adapter that derives normalized day phase from the authoritative SimulationClock timestamp and explicit caller-supplied day duration, then samples an explicit Curve. It does not select DB-15's presentation curve or day length, and does not implement world-event behavior. The regression fixture is authored/read back but NOT RUN. P2-F is source-started, not accepted.


## P2-C seeded local composition checkpoint — 2026-12-24

Added `P2DistrictComposer` and an independent Python reference. The composer consumes caller-authored site candidates (stable site ID, district/family, explicit X/Z position and weighted content options), derives an isolated deterministic `district_detail` RNG stream per site, selects a stable archetype ID, and emits canonical placement records with an integrity hash. It supports the six approved district families and rejects invalid scope, duplicate sites, invalid weights, non-finite positions and tampered output. Regression fixtures are authored/read back but NOT RUN.

This is a local content-selection primitive, not a production district generator: it does not create parcels, candidate-site geometry, secondary streets, content assets or density targets. DB-17 remains OPEN; P2-C remains IN PROGRESS.


P2-C source files: `scripts/p2_district_composer.gd`, `tools/validation/p2_district_composer.py`; regression fixtures: `tests/p2_macro_world_test.gd`, `tools/validation/test_p2_district_composer.py`. Python AST parsing was performed on the new reference module in this checkpoint; its unit suite and GDScript fixtures have NOT RUN.


## P2-D SceneTree runtime bridge checkpoint — 2026-12-24

Added `P2ChunkSceneRuntime` to orchestrate persisted chunk load, descriptor validation, explicit scene materialization, lifecycle token transitions, SceneTree publication under a caller-supplied in-tree Node3D parent, and clean unload. Dirty chunks cannot be released before their delta is committed. The fixture covers activation, clean unload and dirty-unload rejection; it is authored/read back but NOT RUN. This is source integration, not Godot-tested SceneTree/Navigation behavior. Main-scene startup and numeric budgets remain open.


## P2-B/DB-19 restore-time catalog gate — 2026-12-24

World-session restore now requires exact catalog version and explicit archetype IDs whenever the stored macro contains landmarks. The staged world restore coordinator forwards the catalog inputs; the current SaveManager restore call supplies none, so landmark-bearing production saves correctly fail closed until production catalog injection is wired. A GDScript fixture covers missing catalog, wrong version and successful exact resolution; it is authored/read back but NOT RUN. This closes an unsafe permissive restore path, not the production catalog/SaveManager integration gate.


## Consolidated source-status reconciliation — 2026-12-24

This section supersedes earlier checkpoint statements in this document where later entries below or in the named contracts completed the described source integration. It does not convert authored fixtures into executed tests or source integration into engine acceptance.

| P2 area | Current source disposition | Remaining acceptance boundary |
|---|---|---|
| P2-A architecture/persistence | Staged SaveManager restore, coordinator snapshot barrier, schema-v5 world snapshot/record manifest, exact compatibility registry, entity/event/aggregate records and rollback paths are integrated at source level. | Execute migration, crash-point, rollback, corruption/recovery and platform durability fixtures; verify Godot parser/runtime. |
| P2-B macro/catalog/startup | Six-family authored macro catalog v2, replaceable primitive archetype catalog, exact-version restore, district-region provenance, startup creation/restore handshake and runtime bootstrap are source-integrated. | Execute catalog/hash/restore/startup fixtures; verify scene resources and runtime activation. Placeholder assets remain explicitly non-final. |
| P2-C district generation | Geometry-derived frontage sites, bounded parcel generation, connected local-street spurs, six-family deterministic composition and canonical world-content envelope are source-integrated. | Execute Python/GDScript conformance fixtures and validate generated geometry in Godot. |
| P2-D chunk/runtime | Descriptor provenance and semantic geometry validation, half-open projection, persistent-delta handoff, scene materialization/runtime bridge and deterministic streaming planner are source-integrated. | Execute Python/GDScript fixtures; Godot SceneTree, collision/navigation, seam continuity and restore/unload behavior remain unverified. |
| P2-E distant simulation | Versioned region aggregates, durable event queue/inbox/outbox semantics, atomic transaction hooks, bounded dispatch/reconciliation and fixture reducer parity are source-integrated. Production event dispatch is now connected to the authoritative SimulationClock step signal. | Execute transaction/replay/reconciliation fixtures and Godot integration. P3/P4 gameplay handlers remain domain-owned and are not claimed as P2 deliverables. |
| P2-F time/presentation | Read-only authoritative-clock adapter, DB-15 v1 curve, renderer controller and main-scene directional-light application are source-integrated. | Execute GDScript fixture and review visual readability/lighting/performance in Godot. |
| P2-G scale/performance | Initial source baselines, deterministic geometry comparison fixtures, node/active-chunk caps and streaming budgets are implemented and documented. | Run the full committed Python suite; Godot 4.8 target-hardware measurements for frame time, memory, Navigation, streaming churn and save/load remain unverified. |

### Additional integration corrections — 2026-12-24

- Streaming planner Python/GDScript key contracts are now aligned and reject malformed candidate/route/safety keys; movement-direction and route-priority tie-break behavior is aligned and covered by new fixtures.
- Main-scene distant event dispatch no longer uses the wall-frame streaming timer; it is invoked only from the authoritative fixed-step signal.
- Startup runtime initialization now waits for the player restore completion callback and is idempotent, preventing the main-scene startup/restore ordering race.

All changed source and contract files were fetched again from the branch after writes. The Python/GDScript/Godot test suites had not run at the time of this historical reconciliation. Subsequent Python pre-Godot validation is recorded in the execution addendum below. No P2 section is marked runtime-accepted by this reconciliation.

- Renderer presentation sampling is now independent of chunk-runtime initialization, so a chunk activation failure does not suppress the DB-15 presentation adapter.
- Main-scene chunk activation/unload now pauses whenever WorldSessionCoordinator is outside ACTIVE, preserving the snapshot/restore quiescence barrier while renderer-only time presentation continues.
- Player physics is now gated by P2 world-runtime readiness: initial chunk materialization must succeed, and a later streaming failure revokes readiness until recovery.

- Added a single standard-library entry point at tools/validation/run_p2_validation.py to discover and run the committed P2 Python unittest suite. Its test coverage is included in the full project Python runner; the full runner has since passed.
- Added tools/validation/run_p2_godot_validation.py as the single Godot 4.8 headless runner for the six P2 SceneTree fixtures; it validates the engine version, runs a clean project import/parser pass, executes each fixture, and returns a nonzero result on any failure. It has NOT been executed.

### Unified validation entry points

- Full P0/P1/Persistence/P2 Python pre-Godot gate: `python tools/validation/run_project_python_validation.py` (executed successfully; includes all discovered `test_*.py` modules and RNG verification).
- Godot 4.8 SceneTree suite: `python tools/validation/run_p2_godot_validation.py` (or set `GODOT_BIN` to the Godot 4.8 executable).

Both runners are committed. Neither runner has been executed in this source-review checkpoint.
- Distant event dispatch now also requires successful P2 world-runtime readiness; due events remain durable while chunk activation is unavailable and resume under the fixed-step budget after recovery.
- WorldSessionCoordinator now owns the P2 runtime-readiness flag; SimulationClock refuses to advance while the P2 runtime is not ready, and the readiness flag is included in restore rollback checkpoints.
- Added a GDScript regression fixture proving the authoritative SimulationClock does not advance while the coordinator runtime-readiness gate is closed, and that restore rollback reinstates the prior readiness state.
- Final startup ordering is now deterministic: P2StartupBootstrap only creates a new authored session in _ready; chunk runtime initialization is exclusively invoked by PlayerController after SaveManager.load_game returns.
- First-world bootstrap now treats primary, backup and temporary SaveManager files as existing save artifacts; it cannot create a replacement world when only a recovery backup or interrupted temp artifact survives.

## Combined P1/P2 Godot acceptance runner — 2026-12-24

The single Godot 4.8 acceptance entry point is `tools/validation/run_p2_godot_validation.py`. Its fixture list now covers both prior P1 acceptance and P2:
- `tests/smoke_test.gd` — P1 gameplay, persistence, save migration and survival-loop smoke coverage.
- `tests/p1_foundation_test.gd` — P1 clock, needs, injury, infection, treatment, coordinator and restore-barrier fixtures.
- Six P2 fixtures: seed/RNG, macro world, chunk world, event queue, time presentation and save integrity.

Each fixture runs in a separate Godot process. The smoke fixture preserves/restores existing primary and backup save artifacts. The runner first performs the Godot 4.8 project import/parser stage.

**Status:** runner scope integrated and its Python syntax independently checked; the full Python pre-Godot suite and RNG verifier have since passed. No Godot executable run is claimed. All eight SceneTree fixtures, project import, P1/P2 runtime acceptance, export, storage durability and target-device performance remain pending Godot 4.8 execution. P1 and P2 must not be marked runtime-accepted before those results are recorded.

## Python pre-Godot validation execution record — 2026-12-24

- **Runner:** `python tools/validation/run_project_python_validation.py`
- **Observed result:** exit code 0; runner reported that all discovered Python validation tests and P2 RNG vectors passed.
- **RNG evidence:** SHA-256 `c98ab19b114a027cb7a4f265d85945b0a276c17b8a132a0a3a28a49ee0a2e983`; first eight xoshiro128** outputs and coordinate floor boundary fixtures matched the committed independent Python reference.
- **Scope limit:** this is Python/source-data validation only. It does not certify GDScript/Python parity, Godot 4.8 parsing/import, SceneTree/runtime behavior, save durability under engine execution, Windows export or target-device performance.
- The terminal excerpt supplied for this record omitted unittest's `Ran N tests` line; therefore this record intentionally does not state an exact test count.


## Restore catalog resolution clarification — 2026-12-24

A prior checkpoint above stated that SaveManager's empty expected-catalog arguments make landmark-bearing restores fail. That statement was incorrect and is superseded here: `P2ContentCatalogRegistry.resolve_for_macro_model()` treats an empty expected version as “use the stored macro's exact content_catalog_version”, resolves only that exact registered version, obtains its registered archetype ID set, and validates every stored landmark reference against it. The current placeholder catalog version is registered by `P2ContentCatalogRegistry.resolve()`; therefore the current SaveManager call with `"", []` can restore a save authored against that exact placeholder catalog. Unknown catalog versions, mismatched versions and unresolved archetype IDs still fail closed. No production code change is required for this path. The runtime restore path remains NOT RUN and must still be verified by the Godot 4.8 acceptance suite.


## Latest source follow-up after the historical Python PASS — 2026-12-24

The Python exit-code-0 record above is historical evidence from an earlier source snapshot. It must not be carried forward as a PASS for subsequent changes. After that run, the branch received additional production and test-source updates, including event/aggregate/chunk snapshot fail-closed checks, composite region-manifest identity and manifest-version negotiation, local-street projection generation-version alignment, concave polygon containment, and stricter polygon topology validation. The current source tree contains 10 Python test modules and exactly 200 test methods (counted from the committed `def test_` declarations); this latest tree has **not** been executed by the Python runner. The eight-fixture Godot 4.8 acceptance runner has also not been executed. The next fresh Python run must be against the current branch HEAD, followed later by Godot 4.8 parser/import and all eight SceneTree fixtures. No runtime acceptance is implied by source integration or by the earlier historical Python result.




## Latest P2 identity invariant addendum — 2026-12-24

A source review identified a snapshot/restore asymmetry for mismatched world identity. GDScript `P2WorldPersistence.snapshot()` now fails closed when the persistence-store ID differs from the authoritative macro model ID; regression fixtures were added in GDScript and Python. The current inventory is 200 Python unittest methods across 10 modules plus RNG vectors. Latest-head execution remains NOT RUN because GitHub Actions jobs fail before the first step. This source hardening does not change the separate Godot 4.8 runtime acceptance gate.


## Test inventory reconciliation — 2026-12-24

A fresh read-only count of the ten committed `tools/validation/test_*.py` modules at source/test baseline `76f6c8a2bad1d7fd753e5c820e3f00cbaca1d4b3` found **198 `unittest` test methods**. This reconciles older 197-method references above; those are superseded inventory snapshots. The count is static source inventory only, not test execution. Documentation-only reconciliation commits follow this source/test baseline; no Python or Godot suite execution is claimed.


## Smoke-test save-artifact preservation hardening — 2026-12-24

A source review found that `tests/smoke_test.gd` preserved the primary and backup saves but deleted `after_zero_save.tmp` during cleanup without preserving it. Its failure rollback could also delete an original primary/backup artifact when the initial rename had failed. The harness now records existence and successful preservation independently for all three artifacts (primary, temporary and backup), aborts on any failed move, removes only test-generated replacements, and restores every artifact that was successfully moved. A Python source-contract regression guards the three-path preservation and non-destructive rollback conditions. Latest related source fix: `085712c0f77384e63a0ba3beb0f5f60d40c0e3e4`; latest smoke-harness implementation update: `2b5d3392df23c9a615d8aab4244dc54036c06504`; latest Python source-contract update: `84fdd33c7d8d350d9828287f3d687c4aa97d2779`. The ten Python test modules now contain **200 test methods** by static declaration count. The Python runner and all eight Godot 4.8 SceneTree fixtures remain NOT RUN; this review does not claim runtime acceptance.


The smoke-harness restore helper now returns an explicit success result, checks all three generated-artifact removals and all three original-artifact renames, and propagates restoration failure to the fixture exit status. The source-contract test verifies those checks. Latest combined code/test source baseline: `84fdd33c7d8d350d9828287f3d687c4aa97d2779`; the 200-method inventory is unchanged. Execution remains NOT RUN.
