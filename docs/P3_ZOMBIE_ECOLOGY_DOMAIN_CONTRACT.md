# AFTER ZERO — P3 Zombie Ecology Domain Contract

**Status:** DESIGN BASELINE APPROVED — CONTRACT DETAIL IN PROGRESS; IMPLEMENTATION NOT AUTHORIZED BY THIS DOCUMENT
**Approval date:** 2026-12-24
**Authority:** Product-owner approval of Option B, S2, and the P3-A through P3-E sequence; existing approved product decisions and P2 contracts remain authoritative.
**Scope:** Zombie ecology domain behavior and its boundaries with P1/P2. This contract does not claim implementation or runtime acceptance.

## 1. Approved decisions and invariants

The approved P3 architecture is **Option B — hierarchical near/far ecology**:

1. **Near / interaction-relevant:** canonical individual zombie entities with individual perception, memory, movement and encounter state.
2. **Local group context:** deterministic coordination over canonical member entities. Group coordination is an overlay/aggregate of member state, not a second owner of those entities.
3. **Distant regions:** P3-owned regional population aggregates and durable P3 events. No individual scene node or per-zombie per-frame processing is required for distant populations.

The approved sensory model is **S2 — vision plus hearing stimuli**. Vision and hearing are distinct evidence channels. Hearing is represented as discrete typed gameplay stimuli, not a continuous acoustic simulation.

The approved work-package order is P3-A perception and threat memory; P3-B pursuit and encounter behavior; P3-C group coordination; P3-D near/far transition and migration; P3-E regional threat distribution and world response.

Non-negotiable invariants:

- P1 `SimulationClock` is the only authoritative gameplay clock. All P3 timestamps are integer simulation microseconds from that clock; wall-clock time, frame count and OS elapsed time never advance P3 state.
- P2 owns generic event envelopes, queue lifecycle, persistence boundaries, entity registry, aggregate storage and bounded dispatch/catch-up orchestration. P3 owns zombie event type IDs, payload schemas, validation, reducers, aggregate semantics and gameplay consequences.
- P3 uses P2 namespace `p3.zombie_ecology`; it must not create a second scheduler, event queue, world clock, entity registry or save authority.
- Every zombie that retains individually persistent or gameplay-significant state has one stable world-scoped canonical entity identity in the P2 registry. Chunk/scene nodes and spatial indexes are not authorities. Bulk anonymous population represented only by a regional aggregate is not silently treated as a set of individually persistent entities.
- A zombie may be authoritative as an individual entity OR as a member of a distant aggregate at a given committed world snapshot boundary, never both.
- Event delivery is at-least-once. P3 effects must be idempotent through the P2-compatible inbox/domain transaction boundary; exactly-once transport must not be claimed.
- P3 pure domain reducers, event ordering, memory ranking, state transitions, group decisions and aggregate reducers must produce identical canonical results for identical canonical input records, recorded sensor observations, seed streams, simulation timestamps and ordered events. Godot physics sensor-query outputs are external runtime observations and are not assumed bitwise-identical across engine versions or CPU architectures unless separately proven.
- Existing approved encounter, bite, infection, injury, Health and safe-close semantics remain unchanged, including DEC-029, DEC-037, DEC-040 and DEC-041. P3 may call those systems through their approved interfaces but may not redefine them. The 10-second encounter safe-close behavior is preserved from the current `EncounterCoordinator.SAFE_EXIT_USEC` source pending recovery of the standalone DEC-075 record.
- No final perception radius, hearing threshold, memory lifetime, decay coefficient, group capacity, migration rate, population cap, spawn rate or performance budget is selected here. Such values remain `[PLACEHOLDER]` until separately justified, approved where required, and measured.
- Multiplayer remains outside current scope. No online dependency, paid middleware or paid service may be introduced.

## 2. P3 bounded-context ownership

| Concern | Owner | P3 obligation |
|---|---|---|
| Authoritative simulation time | P1 | Read only the current SimulationClock timestamp; no local clock |
| Entity identity and canonical registry | P2 | Use stable IDs and registry transactions; never make a scene/chunk the owner |
| Generic event transport and receipts | P2 | Register versioned P3 adapters and provide domain payloads/reducers |
| Region aggregate storage and catch-up scheduling | P2 framework / P3 semantics | Supply deterministic zombie aggregate reducers and explicit catch-up policy |
| Zombie individual state and AI | P3 | Own state schema, transitions, perception evidence and deterministic choices |
| Zombie groups | P3 | Own group identity, membership, shared threat memory and conflict resolution |
| Sound stimulus gameplay data | P3 producer/consumer contracts | Validate and consume typed stimuli; audio playback is a separate presentation adapter |
| Encounter/infection/Health outcomes | Existing approved domains | Invoke approved APIs/events; do not duplicate or reinterpret their rules |
| SceneTree lifecycle and presentation | Godot runtime layer | Materialize/unmaterialize presentation only after authoritative ownership changes commit |

P3 domain adapters must declare stable consumer IDs, supported event types and schema versions, payload validators, deterministic handlers, typed failure behavior, inbox receipt strategy and migration support before dispatch is enabled.

## 3. P3-A — Perception and threat-memory contract

### 3.1 Vision evidence

A vision observation is sampled at a defined physics synchronization boundary and is valid only when all required checks succeed:

- observer and candidate target are valid, alive/eligible entities in the same world;
- the target is within the configured vision envelope (range and any angle/cone policy remain placeholders);
- a line-of-sight query reports no blocking occluder under the versioned collision/visibility layer policy;
- the observation is evaluated as part of the P3 fixed-step pipeline, not from an arbitrary render-frame callback. Candidate targets are enumerated and sorted by stable entity ID before query/reduction.

A vision observation may identify the target entity. The result records target stable ID, observed position, simulation timestamp and the version of the perception rules that produced it. A failed line-of-sight check is not a new positive observation. Pure reducer replay consumes recorded canonical observations; runtime physics-query determinism is tested against a pinned Godot build and fixture geometry. Cross-platform bitwise-identical physics results are not assumed.

### 3.2 Hearing stimulus record

A sound stimulus is a data-only gameplay record. Its logical fields are:

| Field | Requirement |
|---|---|
| `stimulus_id` | Stable, world-scoped unique ID; duplicate identical submission is idempotent, conflicting reuse is rejected |
| `world_id` | Required world identity; must match the receiving world |
| `source_entity_id` | Optional stable source entity ID; absent for anonymous/environmental sources |
| `world_position` | Required canonical world-space origin; no Node reference or scene path |
| `stimulus_type_id` | Required stable typed identifier owned by the producer contract |
| `intensity_class` | Required versioned symbolic class; actual thresholds and tuning remain placeholders |
| `created_at_sim_usec` | Required authoritative SimulationClock timestamp |
| `expires_at_sim_usec` | Optional explicit expiry timestamp; if present it must not precede creation |
| `schema_version` | Required positive payload schema version |
| `causation_id` / `correlation_id` | Optional stable causal/tracing references |

The producer must create the stimulus only after the originating gameplay action is accepted. A presentation-only sound with no gameplay consequence need not create a stimulus. The audio adapter may play, spatialize or occlude the sound, but audio playback success/failure must never determine whether the gameplay stimulus exists.

Stimulus processing rules:

- Validate world identity, schema, timestamp, stable ID and canonical position before use.
- Order simultaneously eligible stimuli by `created_at_sim_usec`, then `stimulus_id`; no container insertion order may decide behavior.
- Re-delivery of an identical stimulus has no additional effect. Conflicting content under the same ID is a hard validation failure. Immediate local stimuli may use an in-memory deterministic dispatch path; stimuli whose effects must survive delay, region dormancy or restore must be represented through the P2 durable event boundary.
- Every stimulus type descriptor must define an expiry policy. The producer supplies `expires_at_sim_usec` or the versioned type policy derives expiry deterministically from `created_at_sim_usec`; an omitted field must not imply infinite lifetime by accident. An expired stimulus cannot create a new investigation. A stimulus already consumed is not consumed again.
- Hearing provides a source position and typed evidence; it does not automatically reveal the source entity's identity or exact current position.
- Distance/occlusion attenuation, intensity-to-perception mapping, eligibility, priority and lifetime are domain policy variables. They remain placeholders until a tuning decision is separately approved.
- If multiple stimuli compete, the reducer uses an explicit versioned deterministic ranking policy. Stable ID is the final tie-break, not an implicit gameplay priority. P2 dispatch is bounded and may deliver due events over multiple coordinator passes; therefore arrival order or the first event in a batch must never become an irreversible winner. P3 retains valid pending evidence, recomputes the selected investigation target from the canonical evidence set, and permits a later higher-ranked stimulus to supersede an earlier investigation. Expiry is evaluated against authoritative simulation time and the original creation/expiry timestamps, not delivery time.
- Unknown required stimulus types or schemas fail closed and remain diagnosable; they must not be converted to a generic noise.

### 3.3 Threat memory

Individual threat memory stores only authoritative, serializable facts, at minimum:

- stable memory record ID and target ID when known;
- evidence kind (vision, hearing, or explicitly supported later evidence);
- last known position;
- evidence timestamp and source stimulus/observation ID;
- confidence/strength as a versioned domain value;
- memory schema version.

Derived values such as current distance, current line of sight and presentation markers are recomputed. Memory decay is deterministic and based only on elapsed SimulationClock time. No decay curve or duration is selected in this contract. Memory expiry removes eligibility for target pursuit but must not silently delete a persistent entity or unresolved durable event.

Hearing-only memory must remain position-based unless a separate valid observation identifies the source. A zombie must not gain omniscient tracking from a stimulus.

### 3.4 Canonical sampling, evidence identity and arbitration

The observation schedule is a versioned P3 policy. This contract does not choose its cadence, range, field of view, collision layers, grace interval or other player-facing tuning values. It does require the schedule to be explicit and simulation-time-based:

- Every scheduled sensor sample is associated with the authoritative SimulationClock step timestamp/token and the sensor-policy version that scheduled it.
- A sample has a stable identity derived from the world, observer ID, candidate target ID, sensor kind, simulation-step identity and policy version. Reprocessing the same sample is idempotent; it must not create a second observation or refresh memory twice.
- Candidate target IDs are canonicalized and sorted before evaluation. The same candidate set and policy version must produce the same query order.
- Vision/LOS is sampled only at the declared physics synchronization boundary. Render-frame callbacks must not add extra authoritative samples.
- A recorded vision result distinguishes positive visibility from a scheduled negative result (for example, occluded). A negative result is not positive target evidence: it must not refresh last-known position, evidence timestamp or confidence. It may inform the versioned visibility-continuity/grace policy.
- If a sample was not scheduled or could not be completed, it must not be silently represented as an occlusion result. The adapter reports a typed unavailable/invalid outcome so the reducer can distinguish missing evidence from evidence of lost visibility.
- A positive observation records observer ID, target ID, observed canonical position, simulation timestamp, stable observation ID and perception-policy/schema version. Pure replay consumes these recorded outcomes; it does not rerun physics.

Threat memory is an evidence ledger, not a last-arriving-event cache:

- Each accepted evidence item retains a stable evidence ID, evidence kind, timestamp, source observation/stimulus ID, last-known position and source identity only when actually observed.
- Evidence for a known target may be grouped under that stable target ID. Hearing with an unknown source remains a position-based stimulus record and must not be merged into a falsely identified target.
- Duplicate identical evidence is idempotent. Conflicting reuse of an evidence ID is rejected and remains diagnosable.
- Reducers evaluate the complete eligible evidence set in canonical order. A versioned ranking policy selects the current investigation/pursuit candidate; delivery order, dictionary order, batch boundaries and “first event received” are never tie-breakers. Stable IDs are the final deterministic tie-break only after policy-defined ranking dimensions.
- A later-delivered item may supersede the current candidate if the canonical ranking policy ranks it higher. Previously accepted, unexpired evidence remains available until the policy says it is expired or superseded; it is not discarded merely because an earlier batch already selected a candidate.

Memory decay is evaluated as a pure function of authoritative simulation time and the versioned decay policy, rather than as an accumulated per-render-frame decrement. This makes equivalent elapsed simulation time independent of frame rate or reducer partitioning. The decay curve, representation, thresholds and forgetting duration remain placeholders. Expiry removes pursuit eligibility; it does not delete the target entity or acknowledge an unresolved durable stimulus by implication.

### 3.5 P3-A persistence boundary

Threat memory and any pending evidence needed to reproduce a future decision are part of the canonical zombie entity payload. A Node-local cache may accelerate reads but is never the only copy of authoritative memory. The P3 reducer validates the full versioned payload and submits a candidate record through the staged P2 entity mutation capability defined in the companion runtime/integration contract.

When a durable hearing stimulus is consumed, the memory/evidence mutation, P2 inbox receipt and event resolution must commit as one logical P2 transaction. When an accepted gameplay action produces a durable stimulus, the producer-side entity mutation and outbox event must likewise share one commit boundary. If the required staged P2 capability is unavailable, the adapter must retain the work durably or remain blocked; it must not publish memory first and acknowledge the event in a separate call.

### 3.6 P3-A fixture catalogue

The following fixture identities are required; they define expected behavior, not evidence that tests have run:

| Fixture | Canonical input / condition | Required result |
|---|---|---|
| PER-001 Sample identity | Same observer, target, step and policy sample submitted twice | One canonical sample/evidence effect; no double memory refresh |
| PER-002 Stable target order | Same candidate set supplied in different container orders | Identical canonical query order and reducer output |
| PER-003 Negative visibility | Scheduled LOS result is occluded | No refresh of last-known position, evidence timestamp or confidence |
| PER-004 Unavailable query | Physics query cannot be completed | Typed unavailable outcome; never silently converted to occlusion |
| PER-005 Positive observation | Valid visible target at the synchronization boundary | Versioned observation with stable IDs, canonical position and simulation timestamp |
| PER-006 Stimulus validation | Wrong world, unknown required schema/type, invalid position or invalid timestamp | Fail closed with typed diagnostic; no generic-noise fallback |
| PER-007 Duplicate stimulus | Same stimulus ID and identical immutable payload redelivered | Idempotent; no duplicate evidence or investigation |
| PER-008 Conflicting stimulus ID | Same stimulus ID reused with different immutable payload | Reject/quarantine as a content conflict |
| PER-009 Expiry boundary | Stimulus expiry is at or before authoritative current simulation time | Expired; cannot create or refresh investigation |
| PER-010 Late durable delivery | Valid durable stimulus arrives after expiry | No investigation; consumer receipt/resolution still follows the P2 transaction contract |
| PER-011 Hearing uncertainty | Hearing stimulus has no source entity ID | Position-based evidence only; no source identity or omniscient tracking |
| PER-012 Batch partition invariance | Same eligible stimuli delivered in different bounded batches/orders | Same selected candidate after canonical evidence-set reduction |
| PER-013 Candidate supersession | A later-delivered, unexpired stimulus ranks higher under the same versioned policy | Higher-ranked candidate replaces the current candidate deterministically |
| PER-014 Decay partition invariance | Same evidence and elapsed simulation time reduced in different step partitions | Same memory strength/eligibility result |
| PER-015 Memory restore | Save/restore with pending evidence and consumed-event receipts | Same canonical memory; no duplicate effect after redelivery |
| PER-016 Revision conflict | Candidate memory update uses stale entity/world revision | No overwrite; reducer reruns from latest canonical record |

Python reference tests must cover the pure validation, evidence-set, ranking, expiry and decay fixtures. GDScript tests must use the same canonical inputs and expected outputs. Godot SceneTree tests are additionally required for synchronization-boundary sampling, actual LOS occlusion against pinned fixture geometry, stable candidate enumeration and proof that render-frame callbacks cannot create extra authoritative samples. P2 transaction conformance tests are a separate prerequisite and must prove entity mutation plus outbox/inbox atomicity.

The exact expiry comparison above is normative: expires_at_sim_usec less than or equal to current_simulation_time_usec means expired. No real-time clock is consulted.



## 4. P3-B — Individual behavior state machine

The minimum state vocabulary is:

- `WANDERING`: no actionable threat memory; follows its domain-owned ambient behavior.
- `INVESTIGATING`: moves toward a last-known stimulus/evidence position without claiming current target visibility.
- `PURSUING`: has a valid current visual observation of an eligible target and is attempting to close distance.
- `ATTACKING`: an approved encounter/attack precondition is satisfied; damage and bite outcomes are delegated to existing approved systems.
- `SEARCHING`: a previously pursued target was lost; searches around the last-known position using bounded deterministic search behavior.
- `DISENGAGING`: threat memory is no longer actionable or the target is invalid/unreachable under the domain policy; returns to ambient behavior.

Required transition semantics:

| Current state | Trigger / guard | Next state | Required effect |
|---|---|---|---|
| WANDERING | eligible unexpired hearing stimulus | INVESTIGATING | Record position-based evidence; do not identify source without proof |
| WANDERING / INVESTIGATING / SEARCHING | valid visual observation | PURSUING | Store target ID and latest observed position |
| INVESTIGATING | valid visual observation during approach | PURSUING | Upgrade evidence from location-only to identified target |
| INVESTIGATING | investigation objective reached or evidence expires | SEARCHING or DISENGAGING | Search only while memory remains actionable |
| PURSUING | no valid visual observation persists beyond the versioned visibility-grace policy `[PLACEHOLDER]` | SEARCHING | Freeze last-known position/time; do not track hidden target |
| PURSUING | approved attack preconditions become true | ATTACKING | Request attack through approved encounter boundary |
| ATTACKING | attack window resolves, target leaves eligibility, or encounter closes | PURSUING / SEARCHING / DISENGAGING | Re-evaluate current evidence; never invent a second attack result |
| SEARCHING | valid new vision evidence | PURSUING | Replace last-known evidence |
| SEARCHING | new eligible sound evidence | INVESTIGATING | Add evidence through deterministic ranking |
| SEARCHING | memory expires or search policy completes | DISENGAGING | Clear actionable threat memory according to schema |
| DISENGAGING | no actionable threat remains | WANDERING | Resume ambient behavior |
| Any | entity is dead, despawned, invalid, or ownership transfer begins | terminal/transfer path | Stop AI mutation; handoff is coordinated by P3-D |

All transitions must be explicit, versioned and testable as pure domain decisions where possible. Simultaneous triggers are resolved by a documented priority table and stable IDs. Invalid/missing navigation data produces a typed nonfatal outcome (e.g. remain in a safe state or enter SEARCHING/DISENGAGING); it must not teleport, damage through walls or corrupt memory. An ATTACKING transition emits a versioned attack intent with stable attacker/target IDs, attacker revision, evidence ID, authoritative simulation timestamp, monotonically increasing per-attacker attack sequence and stable request ID. The AI does not apply damage or register bites directly; it waits for a typed encounter/combat result and duplicate requests must return the prior result.

The state machine must preserve the current 10-second continuous no-threat safe-close behavior observed in `EncounterCoordinator.SAFE_EXIT_USEC`, plus DEC-029 and DEC-037 bite/infection boundaries. The current decision-log snapshot contains a reference to DEC-075 in DEC-095 but no standalone DEC-075 section; see the runtime/integration contract for this source discrepancy. P3 does not redefine attack cadence, damage values, infection timing or encounter closure.

## 5. P3-C — Deterministic group coordination contract

A group is a P3 domain object with a stable `group_id`, schema version, world/region scope, monotonically increasing revision, canonical member-ID set and shared threat-memory records. Group state is not a second canonical owner of member zombies.

- Membership is canonicalized by stable ascending entity ID. Duplicate members are rejected.
- Group coordination is performed by a stateless P3 service, not by electing a zombie leader. No member gains canonical authority or gameplay privileges by coordinating. The service processes canonical sorted member IDs; no scene-tree order or unseeded random choice is allowed.
- Shared threat memory stores evidence provenance and last-known information; it must not upgrade hearing-only evidence into visual identification.
- Alert propagation is bounded by an explicit domain policy. A member may reject or fail to receive an alert for typed reasons; group membership alone does not grant omniscience.
- Target selection and conflicting-alert resolution use a versioned deterministic ranking function, with stable IDs as final tie-breaks.
- Group roles are optional and data-driven. The first implementation must not require a fixed leader/follower archetype or introduce balance values not approved.
- Group merge/split and membership changes are explicit state transitions with stable causation IDs and one atomic revision. They may not silently duplicate members or discard memory.
- A group overlay in near simulation coordinates canonical individual entities; a distant regional aggregate may summarize population and group-level pressure. The same zombie cannot be counted in both.
- Group coordination must not cause every member to run a full independent copy of the same stimulus-ranking and path-planning work when a shared group result is sufficient.

Required fixtures include deterministic membership ordering, stable service output, competing stimuli delivered in different bounded batches, partial alert propagation, merge/split idempotency, stale group revision rejection and Save/Load round-trip.

## 6. P3-D — Individual / group / regional handoff and migration

P3-D defines explicit representation transitions. Each transition is a transaction across the P2 canonical entity registry, P3 domain state and P2 region aggregate/event boundary.

Permitted representation modes:

- `INDIVIDUAL_ACTIVE`: canonical entity record plus active runtime presentation/AI.
- `GROUP_COORDINATED`: canonical individual member records with a P3 group coordination overlay.
- `REGIONAL_AGGREGATE`: P3 aggregate for anonymous bulk cohorts only. Individually persistent zombies retain their canonical P2 entity records while distant; the first P3 implementation must not collapse individual IDs into anonymous counts.

Handoff invariants:

1. Determine the full candidate handoff set from a stable snapshot and deterministic eligibility rule.
2. Validate every member ID, current owner/revision, group reference, memory record and target aggregate schema.
3. Construct the candidate destination representation without mutating the committed source.
4. The required logical result is one recoverable ownership transition with no committed state in which source and destination both own the same population. For anonymous bulk population, this is an explicit P3 domain transition with count conservation and a stable cohort/aggregate identity; it must not pretend that per-zombie identity was preserved. For individually persistent zombies, retain the canonical P2 entity record and change only active/distant simulation responsibility.
5. Only after successful commit may the SceneTree materialize or remove individual runtime nodes.
6. On failure, retain the previous authoritative representation; do not partially convert, respawn, delete or silently approximate.
7. Repeating the same migration request returns the prior receipt/result. Reusing an operation/event ID with different immutable content is rejected. Any conversion that retires individual identity or folds anonymous population into an aggregate requires an explicit versioned eligibility rule and auditable count/identity reconciliation; no implicit identity loss is allowed.
8. Save/Load restores the committed representation and rebuilds derived spatial indexes/presentation without changing identity.
9. Chunk unload never despawns canonical entities. Migration is a domain transition, not a side effect of unloading a chunk.
10. A region activation materializes only the required individual detail and uses the authoritative SimulationClock plus bounded P2 catch-up; active and distant simulation never advance the same population concurrently.

P3 migration event type IDs and payload schemas are P3-owned, versioned and namespaced `p3.zombie_ecology`. P2's 8-event/4-catch-up-step limits (where configured by its coordinator contract) are work-count caps, not P3 balance or elapsed-time settings. P3 must retain deferred work durably and never skip it.

**Current P2 transaction limitation:** the existing P2 aggregate/outbox/inbox hooks commit an aggregate with its event or receipt inside the P2 world snapshot, but they do not prove atomic inclusion of the canonical entity registry plus arbitrary P3 domain state, nor physical disk durability. Therefore the logical handoff above is a required invariant, not a claim that current hooks already satisfy it. Before P3-D implementation, the architecture must choose and validate a compatible expanded coordinator transaction or an explicit recoverable multi-record protocol with crash-point fixtures. P3-D is blocked from implementation until that gap is closed.

The exact population thresholds, region dimensions, migration radius, group capacity and catch-up integration policy remain open pending evidence. The first implementation uses stable anonymous cohort records for bulk regional populations and preserves canonical individual records permanently; converting individual records back into anonymous cohorts is out of scope until a separate retention/product decision.

## 7. P3-E — Regional threat distribution and world response

P3-E may derive regional threat pressure from approved seed streams, canonical world state, authoritative time, durable causal events and P3 aggregate state. It must not create a parallel city simulation or invent survivor/community consequences owned by P4.

- Each regional aggregate has stable region identity, schema version, revision, last-processed SimulationClock timestamp and canonical integrity representation compatible with P2 aggregate storage.
- Reducers are deterministic, domain-owned and explicit about elapsed-time integration, catch-up partitioning and event ordering.
- Discrete causal transitions use durable P2 events. Continuous regional evolution uses a P3-owned aggregate reducer. A single effect must not be represented and applied twice.
- Seed-derived randomness uses named/versioned P3 streams or event-derived deterministic seeds; it must not depend on frame rate, iteration order, chunk load order or retry count.
- World responses are exposed through typed domain events/interfaces. P3 does not directly mutate community/faction state, inventory, shelter ownership or player Health.
- Regional pressure should support meaningful route, resource-access and shelter-risk decisions, consistent with the approved product pillars. Exact formulas, rates and content values remain open.
- Active-vs-distant parity is mandatory for every rule that claims equivalence. If a distant approximation intentionally differs, the difference must be explicit, approved and tested as a product rule.

## 8. Persistence, migration and compatibility

- Every authoritative individual, group, stimulus receipt and regional aggregate uses an explicit schema version and stable ID.
- Unknown required P3 schema/type blocks unsafe activation and preserves source data; no silent defaults, deletion or regeneration.
- Migrations are pure/deterministic, version-to-version, fixture-covered and preserve original source data until the new snapshot is committed.
- Derived navigation, spatial indexes, perception caches, debug visualizations and SceneTree nodes are rebuilt; they are not authoritative save records.
- Save snapshots include all state needed to prevent duplicate event effects and to resume deterministic catch-up.
- Any P3 state outside P2 aggregate transaction hooks must declare how domain mutation and inbox receipt become atomic. If it cannot meet that requirement, the adapter is not production-ready.

## 9. Cross-package acceptance matrix

Each package requires all applicable layers; authored tests are not evidence of execution.

| Layer | Minimum evidence |
|---|---|
| Python reference | Pure reducers, canonical ordering, schema validation, deterministic replay, idempotency, migration and negative cases |
| GDScript source | Typed domain model and reducer parity with Python reference; no hidden Node-order or frame-time dependencies |
| Godot SceneTree | Lifecycle, signal, node materialization, navigation integration and main-thread ownership fixtures |
| Persistence | Save/Load, duplicate delivery, interrupted handoff, unknown schema and restore-before-activation fixtures |
| Active/distant parity | Same canonical result for equivalent time/event histories wherever equivalence is claimed |
| Performance | Measured active AI time, perception/LOS query cost, navigation cost, group reducer cost, aggregate catch-up time, event backlog and memory on representative fixtures |
| Evidence | Exact command, engine/tool version, commit SHA, fixture IDs, raw result and explicit PASS/FAIL/NOT RUN/BLOCKED status |

### Required cross-cutting fixture families

- **PER-***: vision range/angle boundaries, occlusion, stable observation ordering, hearing validation, duplicate/conflicting stimulus IDs, expiry, hearing-only uncertainty, competing stimuli delivered under different P2 dispatch budgets, late delivery and memory decay/expiry.
- **FSM-***: every declared transition, simultaneous trigger priority, target lost/reacquired, unreachable path, invalid target, attack boundary delegation and no unseen direct damage.
- **GRP-***: stable membership, stateless coordinator service output, shared memory provenance, bounded alert propagation, conflict resolution, merge/split, stale revision and duplicate events.
- **MIG-***: individual-to-aggregate and aggregate-to-individual round-trip, stable IDs, interrupted pre/post commit, duplicate request, chunk unload, Save/Load, no double ownership/counting and no lost/deferred work.
- **REG-***: deterministic regional reducers, time partition equivalence, event/catch-up ordering, seed-stream stability, active/distant parity and world-response boundaries.
- **INT-***: DEC-029/037/040/041 regressions plus the source-backed 10-second safe-close behavior, P1 clock pause/stall behavior, P2 envelope/receipt behavior, P2 aggregate revision/CAS behavior and unknown adapter/schema fail-closed behavior.

No test is claimed executed by this contract. Every fixture starts as **NOT RUN** until a recorded run proves otherwise.

## 10. Work-package exit gates

- **P3-A exit:** stimulus schema and lifecycle; vision/occlusion policy; threat-memory schema; deterministic evidence ranking; complete PER fixtures; Python/GDScript parity.
- **P3-B exit:** complete state transition table and failure semantics; navigation/attack boundary integration; FSM fixtures; encounter/infection regressions.
- **P3-C exit:** group identity/membership/coordinator/alert/conflict contracts; GRP fixtures; deterministic group reducer parity.
- **P3-D exit:** atomic handoff protocol; migration event schemas; MIG fixtures; persistence and no-double-ownership evidence.
- **P3-E exit:** regional aggregate formulas and versioned RNG policy approved; REG fixtures; active/distant parity and measured catch-up/performance evidence.

A package is not complete because its document or code exists. It exits only when its required artifacts are reviewed and all mandatory evidence is recorded. Any unresolved runtime-only acceptance remains explicitly NOT VERIFIED.

## 11. Open decisions deliberately not made

The following require separate evidence and, where they change player-facing rules, separate product-owner approval:

- Vision range, cone/FOV, target eligibility, occlusion-layer policy and transient-occlusion grace behavior.
- Hearing intensity classes, attenuation, occlusion, stimulus lifetime and priority policy.
- Memory strength representation, decay function and forgetting duration.
- State-specific movement/search/pathfinding policy and attack cadence.
- Group capacity, alert propagation cadence and group merge/split policy details.
- Region dimensions, population caps, migration eligibility/rates and catch-up integration step.
- Regional threat formulas, spawn/migration rates and world-response thresholds.
- Performance budgets and target hardware class for P3 workload.

## 12. Review record

Profiles reviewed as task-specific role guides from the live `msitarzewski/agency-agents` catalogue:

- Game Designer — player-facing purpose, mechanic clarity and balance placeholders.
- Level Designer — sightline/occlusion readability, encounter fairness, spatial fallback opportunities and navigation affordances.
- Software Architect — bounded contexts, ownership, transaction boundaries and versioned contracts.
- Database Reliability Engineer — save migration, backup/restore and crash-recovery requirements.
- Code Reviewer — duplicate authority, validation, failure handling and regression coverage.
- Godot Gameplay Scripter — typed GDScript, composition, SceneTree lifecycle and main-thread boundaries.
- Game Audio Engineer — separation of gameplay stimulus data from playback/middleware; FMOD/Wwise assumptions are not adopted because the project's zero-cost/offline constraint remains authoritative.
- Performance Benchmarker — measurement-first workload and no invented budgets.
- Test Automation Engineer and Test Results Analyzer — layered fixtures, reproducible execution and result analysis.
- Reality Checker — no pass/production-readiness claim without execution evidence.

These are review lenses, not autonomous workers or persistent agents. Profiles do not override the project's approved decisions, source contracts, zero-cost rule or product-owner authority.

## 13. Companion contracts

- `docs/P3_RUNTIME_PERSISTENCE_AND_INTEGRATION_CONTRACT.md` — source-grounded canonical zombie persistence, Save v7 migration, simulation-step/physics boundary, attack integration, group semantics and P2 transaction capability gates.
- `docs/P3_PACKAGE_CONTRACT_COMPLETION_REGISTER.md` — package-by-package status, dependencies, blockers, open values and required evidence.

## 14. Change history

- 2026-12-24: Product owner approved Option B, S2 and P3-A through P3-E sequence. Initial contract baseline recorded. Follow-up integration contract now defines canonical entity/save migration, fixed-step/physics boundaries, cohort identity policy and transaction gates. Implementation and numerical balance remain unapproved.
