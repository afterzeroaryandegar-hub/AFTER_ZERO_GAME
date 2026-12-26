# AFTER ZERO — P3 Runtime, Persistence and Integration Contract

**Status:** DESIGN CLARIFICATION / PRE-IMPLEMENTATION GATE — NOT IMPLEMENTED; runtime tests NOT RUN  
**Baseline reviewed:** `work/p2-b-catalog-integration` at base commit `d5472ef9f6afb978a2cc7e7d79494c7402ef0174`; P3 design branch current at review time.  
**Authority:** P3 architecture and sequence approved by DEC-095. Existing P1/P2 contracts and source remain authoritative.  
**Purpose:** Resolve the runtime, persistence, transaction and compatibility boundaries that the first P3 domain contract identified but did not fully close.

## 1. Normative boundary

This document does not authorize P3 gameplay implementation. It defines integration requirements for P3-A through P3-E and records source-level gaps that must be closed before the affected package can pass its design exit gate.

- P1 `SimulationClock` remains the only authority for simulation time.
- P2 `P2WorldPersistence` remains the canonical world snapshot owner, including the world-level entity registry, event queue and region aggregate store.
- P3 owns zombie-domain records, AI state, threat evidence/memory, group semantics, cohort aggregates and P3 event payloads.
- SceneTree nodes, physics bodies, navigation agents, audio emitters and debug views are runtime projections/adapters, never independent persistence authorities.
- Player Health, bite registration, infection cases, encounter lifecycle and treatment remain in their existing approved domains. P3 must call their public boundaries and must not clone their rules.

## 2. Source facts observed at the reviewed baseline

These are observations of source, not runtime acceptance claims.

| Source | Observed behavior | P3 consequence |
|---|---|---|
| `scripts/simulation_clock.gd` | `STEP_USEC = 1_000_000`; simulation time advances in one-second steps; `step_advanced` is emitted after the timestamp advances; normal/rest rates control how many simulation steps accrue; clock pause and frame-stall guards exist. | P3 decisions, timers, memory decay and cooldowns must consume simulation-step time, never wall-clock or physics-frame delta. |
| `scripts/zombie_controller.gd` | Legacy prototype uses `_physics_process(delta)`, distance-only target detection, direct movement and attack, physics-delta cooldowns, and NodePath target lookup. | This is a prototype compatibility source, not the P3 architecture. P3 replaces its decision authority; no LOS/hearing or deterministic memory is present there. |
| `scripts/encounter_coordinator.gd` | `SAFE_EXIT_USEC = 10_000_000`; tracks active pursuit/attack contributors and closes after continuous no-threat time. | P3 must preserve the current 10-second code behavior unless a separate product decision changes it. Only actual player-directed pursuit/attack should feed this encounter boundary; investigating unrelated noise must not start an encounter. |
| `scripts/p2_world_persistence.gd` | Snapshot contains `entity_registry`, `event_queue` and `region_aggregates`; `register_entity` and `move_entity` publish registry/index changes separately; aggregate+event and aggregate+receipt APIs stage only those two participant families. | Current source does not expose one transaction covering entity registry + aggregate + event/outbox/inbox changes. P3-D must not pretend otherwise. |
| `scripts/p2_chunk_world.gd` | Canonical world-scoped entity records and derived spatial indexes are defined; record validation checks generic identity/type/schema/revision/position. | P3 must validate its own versioned zombie payload in addition to generic P2 validation. |
| `scripts/p2_world_event_queue.gd` | P2 supports the `p3.zombie_ecology` namespace, versioned envelopes, at-least-once delivery, duplicate checks, quarantine and inbox receipts. | P3 uses these envelopes and must make domain effects idempotent. |
| `scripts/save_manager.gd` | Save v7 embeds the P2 world snapshot and separately serializes a `zombies` map containing only `health` and `is_dead`; restore applies that map to scene nodes by `persistent_id`. | There are currently two persistence paths for zombie-related data. P3 must establish one canonical record and a versioned legacy migration; the old map cannot remain a second writable authority. |
| `scripts/save_manager.gd` | Writes a temporary save, flushes and reads it back, rotates a backup and renames the temp file; restore prepares participants behind a world-session barrier and supports rollback. | The single-artifact replacement path is useful, but it does not make the current in-memory entity/aggregate/event mutations one transaction. Power-loss durability is not proven by source inspection. |

## 3. Canonical zombie record and ownership

### 3.1 Canonical representation

Every individually persistent or gameplay-significant zombie is one record in the P2 world-level `entity_registry`. Its identity is stable within `world_id` and must equal the existing stable `persistent_id` when migrating an existing authored zombie.

Minimum generic P2 fields remain required:

- `world_id`
- `entity_id`
- `entity_type_id` (P3-owned stable type identifier)
- `entity_schema_version`
- `state_revision`
- `lifecycle_state`
- canonical `position`
- versioned `payload`

The P3 payload must contain all authoritative zombie-domain state required to resume without consulting a Node: zombie health/dead state where owned by the zombie domain; AI state; last committed transition time; threat-memory records; deterministic attack sequence; optional group membership; schema/migration metadata; and the exact `content_catalog_version` plus `archetype_id` needed to resolve its authored runtime representation. Temporary Primitive Scene placeholders must use explicit versioned catalog/archetype IDs and remain replaceable without changing the persistent entity ID. It must not contain NodePaths, Object/Node references, RID values, scene instance IDs or derived navigation/visibility caches.

P3 validates the complete payload. P2's generic entity validator is not evidence that a P3 zombie payload is valid. Restore resolves the exact saved catalog version and archetype ID; missing or incompatible content blocks activation without silently substituting a different scene or regenerating the entity.

### 3.2 Runtime projections

A zombie scene node is materialized from a validated canonical record. Runtime changes are staged as domain candidates and committed through the P2 world persistence boundary before they become authoritative. A node may cache values for presentation and physics, but after a commit it must be reconciled from the committed record.

- A Node leaving the SceneTree is not a despawn.
- Chunk unload is not a despawn.
- A dead zombie remains a canonical terminal record until a separately approved retention/compaction policy exists.
- Duplicate scene nodes for one entity ID are an activation error, not two zombies.
- A scene node must never resurrect a record whose canonical lifecycle state is dead/despawned/archived.

### 3.3 Group record persistence

A group is not a zombie entity and must not be inserted into the zombie entity registry as a fake member. Persist group membership/shared-alert state as a P3-owned versioned record inside the P2 world snapshot's supported `optional_records` collection (or a future explicitly approved P2 domain-record collection). The stable key must include the P3 namespace and group ID; the record must carry `schema_version` and monotonic `revision`. P2's current optional-record validator checks only generic schema/revision shape, so P3 must validate the full group payload. A P2 staged transaction/update API for optional records is required before P3-C implementation; do not write optional_records directly from an active runtime node.

### 3.4 Near/far does not change entity identity

For individually persistent zombies, near/far is a change in simulation detail/ownership of work, not a transfer of canonical entity ownership:

- Near: canonical entity record plus active perception/movement/encounter projection.
- Group-coordinated: same canonical individual records plus a non-owning group overlay.
- Far: same canonical individual record remains in P2 registry, but no per-frame Node/AI is required; domain-owned sparse events or a P3 aggregate may provide non-owning derived pressure summaries.

For the first P3 implementation, regional aggregates represent **anonymous bulk cohorts only**. A cohort has a stable `cohort_id`, schema version, region identity, revision and explicit population count/state. It is not a hidden set of individually persistent entity records.

A cohort-to-individual spawn is a count-decrement plus canonical entity registration in one P2 domain transaction. The first implementation must not collapse a canonical individual zombie back into an anonymous cohort. Dead individual entities do not silently re-enter cohort population. Any future identity compaction is a separate product/retention decision requiring auditable reconciliation.

This conservative rule protects identity and count integrity while leaving distant anonymous population scalable.

### 3.5 Required staged canonical entity mutation capability for P3-A / P3-B

The reviewed P2 source already stages a candidate entity registry and derived spatial index before publishing register_entity or move_entity; those operations advance the world snapshot revision on success. It does **not** expose a generic canonical entity-payload update operation, nor one transaction that combines an entity mutation with the event queue. The aggregate+event and aggregate+receipt methods stage only the aggregate store and event queue.

Before P3-A or P3-B can persist authoritative zombie-domain changes, P2 must expose a domain-agnostic staged entity mutation capability. The minimum transaction may include:

- one canonical entity insert, update or lifecycle transition, guarded by world_id, entity_id, expected state_revision and expected world snapshot_revision;
- the complete candidate entity record (not a caller-mutated reference to the live registry), validated against P2's generic entity contract;
- the derived spatial index update/rebuild when canonical position or lifecycle eligibility changes;
- optional outbox event creation for a producer-side mutation;
- optional inbox receipt creation and event resolution for a consumer-side mutation.

The transaction protocol is:

1. Validate the operation ID, world ID, expected world snapshot revision, entity identity and expected entity revision.
2. Build staged copies of the affected canonical entity record(s), event queue and derived index; do not mutate published state while preparing.
3. Validate immutable identity, generic record schema, lifecycle transition, canonical position, event envelope, receipt identity and index consistency. P3 validates its own payload schema before submitting the candidate; P2 remains unaware of P3 gameplay rules.
4. If any participant fails validation or revision comparison, publish none of the candidates and leave all participant revisions unchanged.
5. On success, publish the entity record, any event/receipt/resolution changes and the derived index together, then increment the world snapshot revision exactly once.
6. Repeating an identical operation ID with identical immutable content returns the prior result. Reusing that ID with different content is rejected.
7. Snapshot/restore must preserve the committed entity state, event state and idempotency receipts so a retried delivery cannot apply the same domain effect twice.

A payload-only update must not alter canonical position or rebuild the spatial index unnecessarily. A position/lifecycle change must update the record and derived index in the same publication boundary. External code must not mutate entity_registry or its nested payload dictionaries directly.

This minimum capability is intentionally smaller than the full P3-D transaction in Section 9. P3-A needs entity-payload update plus inbox receipt/event resolution when consuming a durable stimulus; P3-B additionally needs producer-side attack-intent outbox creation and consumer-side result handling. P3-D later requires the broader multi-entity, optional-record and regional-aggregate transaction. These are P2 infrastructure capabilities, not permission for P3 to create a parallel persistence layer.

### 3.6 Minimal request/result contract and failure semantics

The P2 API may use a different implementation shape, but it must expose equivalent typed request semantics. The minimum request envelope is:

| Field | Requirement |
|---|---|
| operation_id | Stable world-scoped idempotency key |
| operation_schema_version | Positive version for the generic transaction request |
| world_id | Must match the active P2 world |
| expected_snapshot_revision | Compare-and-swap guard for the world snapshot |
| entity_mutations | Zero or more typed insert/update/lifecycle candidates; each carries entity_id, expected_state_revision (null only for insert) and a complete candidate record |
| event_operations | Zero or more typed schedule, inbox-receipt and resolution operations |
| transaction_metadata | Optional causation/correlation IDs; never gameplay authority |

The request must be validated as a whole before publication. P2 must persist a generic transaction-receipt ledger in the same snapshot so retries of entity-only operations are idempotent even when no event inbox receipt exists. A receipt records operation_id, immutable request hash, committed snapshot revision and the canonical result summary. An identical retry returns that receipt; the same operation_id with a different request hash returns a typed conflict.

The result envelope distinguishes at least:

- committed: all participants published and one new world snapshot revision returned;
- duplicate: the prior committed result/receipt returned without a second mutation;
- stale_world_revision / stale_entity_revision: compare-and-swap rejected, no participant published;
- validation_failed: a named participant or invariant failed, no participant published;
- operation_id_conflict: operation_id was reused with different immutable content;
- world_mismatch / missing_entity / duplicate_entity: identity failure, no participant published.

A failure result must identify the failed participant and stable error code without leaking a partially published candidate. A caller must not respond to a stale revision by silently re-reading and applying an old decision: it must rebuild the candidate from the latest canonical record and re-run the domain reducer against current evidence.

Required P2 conformance fixtures for this API are: entity payload update; entity insert and lifecycle transition; position update plus derived-index rebuild; payload-only update with unchanged index; entity update plus outbox event; entity update plus inbox receipt and event resolution; stale world and entity revisions; duplicate identical operation; conflicting operation-ID reuse; failure injected at every participant-preparation point; snapshot/restore of transaction receipts; and proof that every rejected transaction leaves all participant hashes/revisions unchanged. These are P2 API conformance fixtures and remain NOT RUN until the capability exists.



## 4. Save v7 compatibility and canonical migration

### 4.1 Existing v7 shape

The reviewed SaveManager v7 stores:

- `p2_world_snapshot`, which already contains a P2 entity registry, event queue and region aggregates;
- a separate `zombies` map keyed by scene `persistent_id`, containing `health` and `is_dead`;
- P1 player/survival/infection/health records and other scene-object state.

The zombie map does not store a zombie transform. Do not claim that migration can recover a moved zombie's exact position from this map alone.

### 4.2 Required migration policy

The P3 save migration must be a pure prepare/validate operation before any live scene mutation:

1. Verify the outer SaveManager envelope and P2 world snapshot integrity/schema.
2. Enumerate legacy `zombies` entries and validate IDs and fields.
3. For each legacy ID, check whether a matching canonical P2 entity record already exists.
4. If one exists, validate its type/schema and compare overlapping state fields. Conflicting health/lifecycle values are a migration conflict; do not silently choose one source.
5. If none exists, construct a candidate canonical zombie record using the stable legacy ID and only position/provenance that can be proven from the authored world or another valid saved record. If position cannot be reconstructed, fail closed or apply an explicitly approved legacy fallback; do not invent a position.
6. Validate the complete candidate registry, unique IDs, world identity, payload schema, group references, exact catalog version/archetype IDs and derived spatial index inputs.
7. Commit the new canonical P2 snapshot and outer SaveManager version as one new save artifact. Preserve the prior v7 file as the backup until the new artifact has passed read-back validation.
8. After successful migration, the legacy `zombies` map is read-only compatibility input and must not be written as a second authoritative zombie state. New saves serialize zombie state only through canonical P2 records.
9. On restore, prepare canonical records first, then materialize/restore SceneTree projections from those records while the existing world-session barrier is active.

Required migration behavior:
- unknown required P3 schema or missing exact catalog/archetype reference: block activation and preserve original save/backup;
- duplicate legacy ID or conflicting canonical/legacy state: typed migration failure;
- missing legacy zombie in authored scene: do not silently discard its canonical record;
- authored scene zombie absent from save: do not silently spawn a duplicate if the canonical registry says otherwise;
- repeat migration: idempotent, producing the same canonical record set and hash.

Whether the outer SaveManager schema or P2 snapshot schema must increment is determined by the actual serialized shape and migration implementation. Any semantic shape change requires an explicit schema version and migration fixture; do not reuse v7 semantics for a different payload.

## 5. Simulation-step and physics boundary

### 5.1 Authoritative decision time

All P3 state transitions, threat-memory decay, stimulus expiry, group coordination, attack cooldowns, migration eligibility and regional catch-up advance from `SimulationClock` simulation timestamps.

- The authoritative input is the `step_usec`/current simulation timestamp emitted by the existing fixed-step clock.
- Normal and sleep/rest rates change how quickly simulation steps are produced in real time; they do not change the meaning of one simulation second.
- Pause, application focus loss and emergency frame-stall pause must stop P3 progression.
- No `Timer`, wall-clock, OS clock, `_process(delta)` or `_physics_process(delta)` elapsed-time accumulation may advance authoritative P3 state.

### 5.2 Required per-step pipeline

P3 runtime orchestration must define and test one stable pipeline:

1. Accept one authoritative SimulationClock step token and timestamp.
2. Build the candidate observer/target set from canonical entity IDs; sort IDs before evaluation.
3. Sample vision/occlusion and consume eligible hearing stimuli at a defined physics synchronization boundary.
4. Convert sensor results into canonical, typed observations with provenance and the current P3 rules/schema version.
5. Run pure P3 reducers for memory ranking/decay and state transitions.
6. Emit movement, search, group-alert and attack intents with stable operation IDs.
7. Resolve movement/navigation/attack requests through typed runtime/domain adapters.
8. Commit resulting canonical position/state and durable event/receipt changes through the P2 transaction boundary.
9. Mark the simulation step complete only when required authoritative work is committed or explicitly retained as durable deferred work.

The precise Godot callback wiring is an implementation detail, but the above order and commit boundary are normative. A Save/Load barrier must either drain outstanding step tokens/intents or include their recoverable state in the snapshot; it may not snapshot half-applied movement or an uncommitted stimulus.

### 5.3 Physics is an adapter, not a second clock

Godot physics may resolve collision, navigation and movement, but it must consume simulation-step-derived movement work. Physics-frame frequency or `delta` must not change authoritative distance travelled per simulation second.

The current `zombie_controller.gd` direct `_physics_process(delta)` movement/cooldown path is legacy prototype behavior. P3 must not preserve its wall-time cooldown or range-only detection as authoritative logic.

Acceptance must cover:
- normal simulation rate;
- sleep/rest simulation rate;
- simulation paused;
- application focus loss;
- emergency frame-stall pause;
- multiple simulation steps queued before one physics callback;
- save barrier with pending movement work;
- movement/navigation failure and recovery.

## 6. Determinism and sensor evidence

The determinism guarantee is scoped as follows:

- P3 domain reducers, event ordering, memory ranking, state transitions, group decisions and aggregate reducers must be deterministic for identical canonical input records, observation results, seed streams, simulation timestamps and ordered events.
- Do not claim that Godot physics ray/shape queries are bitwise deterministic across engine versions, CPU architectures or platforms unless separately proven.
- Vision observations are captured at a defined physics synchronization boundary, use a versioned collision/visibility layer policy, and process candidate targets in stable entity-ID order.
- A replay fixture feeds recorded canonical vision observations and hearing stimuli into pure reducers. This proves domain determinism without pretending to prove cross-platform physics determinism.
- Runtime LOS tests pin the Godot version, scene geometry, collision layers and fixture seed. If cross-platform replay of sensor outcomes is required, the accepted observations must be persisted/replayed or a separately validated deterministic geometry query must be used.
- Any random wandering, investigation point selection, group tie-break or regional evolution uses a named/versioned P3 stream or stable event-derived seed. Never use global unseeded randomness, Node order, dictionary iteration order or worker completion order.

## 7. Hearing stimuli and P2 event mapping

For a durable hearing stimulus, P3 maps its stimulus identity to the P2 event envelope:

- P2 `event_type_namespace`: `p3.zombie_ecology`
- P2 `event_type_id`: stable P3-owned stimulus type identifier
- P2 `event_schema_version`: the P3 payload schema version
- P2 `event_id`: the stable `stimulus_id` (or a stable envelope ID with an explicit one-to-one stimulus ID in the payload)
- P2 `consumer_id`: stable P3 perception consumer
- P2 `scope`: at minimum world identity and the applicable region/scope
- P2 `created_at_sim_usec` / `due_at_sim_usec`: authoritative simulation timestamps
- P2 `payload`: typed stimulus record and provenance

Immediate same-step local stimuli may be synchronously reduced without a scheduled event only if their effect is committed before the step/save barrier completes. Any stimulus deferred to a later step, destined for a dormant region, or required to survive save/restore must use the P2 durable event path. No unpersisted in-memory queue may be the only copy of an unconsumed gameplay stimulus.

A stimulus type descriptor must declare expiry, duplicate, priority, source-identification and schema-migration policy. Hearing-only evidence remains position-based and cannot identify or continuously track a source.

## 8. Attack and existing encounter/infection boundaries

P3 AI produces an **attack intent**, not direct player damage or infection mutation. The intent includes:

- stable attacker and target entity IDs;
- attacker state revision and target evidence/observation ID;
- authoritative simulation timestamp;
- monotonically increasing per-attacker attack sequence;
- stable attack request/event ID;
- the applicable P3 attack-policy version.

The approved combat/encounter boundary validates range/eligibility and resolves the attack once. P3 changes state only from the typed result. Duplicate delivery of the same attack request returns the prior result and cannot apply damage or a bite twice. The attack sequence must prevent same-timestamp ID collisions; the current prototype's `bite_<zombie_id>_<simulation_time_usec>` pattern is not sufficient if multiple attacks can occur at one timestamp.

P3 must preserve:
- DEC-029 continuous encounter grouping;
- DEC-037 unresolved infection-case bite accumulation;
- the current 10-second `EncounterCoordinator.SAFE_EXIT_USEC` implementation until separately changed;
- existing P1 HealthAuthority, infection and treatment ownership.

Only a zombie actively pursuing/attacking the player as a direct threat should report to the encounter coordinator. Investigating an environmental noise or another non-player source is not itself a player encounter.

### P1 decision/source reconciliation gates

One traceability issue remains:

- DEC-095 references DEC-075, but the currently fetched `تصمیم های نهایی.md` has no standalone `## DEC-075` section. The current code does contain `EncounterCoordinator.SAFE_EXIT_USEC = 10_000_000`. Until the authoritative DEC-075 record is located or restored, describe ten seconds as an observed source compatibility invariant, not as a verified standalone decision-log citation.

The infection deadline is **not** a current decision/code discrepancy. DEC-041 explicitly supersedes the earlier 48-hour active-window wording in DEC-031 and conflicting parts of DEC-039/040: the active treatment window is 24 in-game hours, followed by the separate 48-hour critical rescue window from DEC-040. The inspected `zombie_infection_system.gd` constants (`ACTIVE_WINDOW_USEC = 24 * HOUR_USEC`, `CRITICAL_WINDOW_USEC = 48 * HOUR_USEC`) match that latest decision. P3-B must preserve DEC-037 bite accumulation together with DEC-040/041 stage/deadline semantics and add regression fixtures; it must not revert to the superseded 48-hour active window.

This does not block P3-A contract work. P3-B must include the DEC-029/037/040/041 encounter and infection regressions.
## 9. P2 transaction capability required by P3-D

### 9.1 Current gap

The current P2 source has separate mutation paths:
- entity registration/movement publishes `entity_registry` and derived index;
- aggregate-only commit publishes region aggregate state;
- aggregate+event commit stages aggregate plus outbox event;
- aggregate+receipt commit stages aggregate plus inbox receipt and event resolution.

The current combined aggregate/event APIs do not include canonical entity-registry mutation. The fact that all components are serialized in one P2 snapshot does not make separate in-memory mutation calls one atomic domain transaction.

### 9.2 Required generic P2 transaction capability

Before P3-D implementation, P2 must provide and validate a generic staged transaction that can include any required subset of:

- entity-registry insert/update/lifecycle transition with expected entity revision;
- P3 optional-record insert/update/delete (including group state) with expected record revision;
- one or more region-aggregate updates with expected aggregate revisions;
- outbox event creation;
- inbox receipt creation and event resolution;
- derived spatial-index rebuild/update;
- one world snapshot revision increment.

Protocol:
1. Validate operation ID, world ID, expected snapshot revision and all participant revisions.
2. Clone/stage the affected entity registry, aggregate store, event queue and derived indexes.
3. Apply candidate mutations only to staged copies.
4. Validate cross-record invariants: unique identity, world/scope match, no double ownership, count conservation, payload schema, event/receipt identity and index consistency.
5. If any stage fails, publish none of the candidates and leave all source revisions unchanged.
6. If all stages pass, publish all staged participants together and increment the world snapshot revision once.
7. Repeating an identical operation returns its prior receipt/result; reusing the operation ID with different immutable content is rejected.
8. Snapshot/restore includes the committed state, receipts and pending events. Crash-point fixtures prove pre-commit rollback and post-commit replay behavior.

This is a P2 generic capability requirement, not permission for P3 to create its own persistence layer. It may be delivered as a P2 contract/source extension before P3-D.

### 9.3 Physical save durability boundary

The current SaveManager writes one verified temporary artifact, rotates a backup and renames the new file into place. This is the intended single-file save authority, but source inspection alone does not prove power-loss durability or all filesystem semantics. P3 acceptance must distinguish:
- in-memory staged transaction atomicity;
- SaveManager artifact replacement/backup recovery;
- process-crash recovery;
- power-loss durability on supported target filesystems.

Do not label all four as proven by one passing unit test.

## 10. Group coordination semantics clarified

The group coordinator is a stateless P3 service, not a zombie leader. No individual member has special canonical authority because it was elected coordinator.

- Group identity, member set and shared alert records are versioned P3 data.
- Members are stored in canonical sorted entity-ID order.
- Shared alert records preserve original evidence type, source member, target identity only when known, last-known position, observation/stimulus ID and timestamp.
- Receiving a group alert does not upgrade hearing/location evidence into direct visual identification.
- Each member independently validates whether the shared evidence is actionable under its own state and perception policy.
- Group merge/split and alert propagation are explicit idempotent domain operations.
- A group overlay never increments regional population or owns canonical zombie entity records.

This removes the unnecessary requirement to elect a gameplay leader. Group fixtures should test deterministic coordinator service output, not leader election.

## 11. Required integration fixtures

| Fixture family | Required assertion |
|---|---|
| P3-SAVE-001..010 | Save v7 migration, legacy ID preservation, no position invention, conflicting duplicate detection, canonical-only v8 write, repeat migration idempotency, backup retained on failure, exact catalog/archetype restore, placeholder-to-authored replacement without ID change, and no duplicate runtime nodes. |
| P3-CLOCK-001..008 | Same simulation-time outcomes at normal/rest rates, pause/focus loss, emergency stall, multi-step backlog, cooldown/memory expiry, no wall-time advancement. |
| P3-PHYS-001..006 | Movement step tokens, stable candidate order, LOS layer policy, navigation failure, pending-intent snapshot barrier, physics-frame partition behavior. |
| P3-EVENT-001..008 | Durable sound stimulus, same-step immediate commit, duplicate/conflicting stimulus, expiry, dormant-region wake, redelivery, save/restore with pending stimulus. |
| P3-ATTACK-001..008 | Stable attack sequence/ID, duplicate attack delivery, stale attacker revision, invalid target, no direct AI damage, encounter contribution mapping, DEC-029 safe-close regression, DEC-037 bite accumulation regression. |
| P3-TXN-001..010 | Entity+aggregate+outbox commit, entity+inbox+resolution commit, each staged failure point, unchanged revisions on failure, count conservation, no double ownership, retry idempotency, crash before/after commit. |
| P3-GROUP-001..006 | Sorted membership, shared evidence provenance, no omniscient identity upgrade, duplicate alert idempotency, merge/split consistency, group does not own member entities. |
| P3-DET-001..006 | Pure reducer replay with recorded observations, event ordering, seed-stream stability, canonical hashes, no Node/dictionary order dependency, scoped physics determinism claim. |

All fixtures begin as **NOT RUN** until executed against a recorded commit and engine/tool version.

## 12. Package exit dependencies

- **P3-A:** Must settle sensor sampling boundary, canonical observation format, sound event mapping, memory schema and deterministic reducer inputs. Its runtime implementation is blocked until P2 exposes a staged canonical entity-payload update with expected revision; threat memory cannot live only in a Node or a second SaveManager map. It may proceed with recorded-observation fixtures; no cross-platform physics determinism claim.
- **P3-B:** Must settle movement/physics adapter ordering, attack-intent/result contract, unique attack IDs and encounter mapping; include DEC-029/037/040/041 regression fixtures and preserve the current 10-second source-backed safe-close behavior pending DEC-075 traceability. No direct damage from AI.
- **P3-C:** Must use the stateless group coordinator model and provenance-preserving shared alerts. No leader-election mechanic is required. Runtime implementation also requires a P2 staged optional-record transaction for group state.
- **P3-D:** Blocked until canonical zombie Save migration and generic P2 entity+optional-record+aggregate+event transaction capability are specified and tested. No identity collapse into anonymous cohorts in the first implementation.
- **P3-E:** Must build on P3 cohort schema and P2 aggregate catch-up; active/distant parity is defined over equivalent canonical inputs, with any approximation explicit and separately approved.

## 13. Specialist review lenses

Profiles were retrieved from the live `msitarzewski/agency-agents` catalogue for this task:

- Game Designer — player-facing purpose, mechanic clarity and balance discipline.
- Level Designer — LOS readability, occlusion, encounter fairness and spatial affordances.
- Godot Gameplay Scripter — typed GDScript, SceneTree lifecycle and separation of domain/runtime adapters.
- Software Architect — bounded contexts, transaction design, reversible evolution and ADR discipline.
- Game Audio Engineer — decoupling gameplay stimulus events from playback and avoiding hardwired middleware assumptions. The catalogue's FMOD/Wwise preference is not adopted because AFTER ZERO's zero-cost/offline constraint remains authoritative.
- Database Reliability Engineer — backup/restore validation, migration safety and crash recovery.
- Code Reviewer — correctness, duplicate authority, failure handling and regression coverage.
- Performance Benchmarker — workload measurement and representative stress fixtures; no unmeasured SLA/budget is invented.
- Test Automation Engineer and Test Results Analyzer — deterministic fixtures, reproducible execution and result analysis.
- Evidence Collector and Reality Checker — evidence-matched claims and explicit NOT RUN/NOT VERIFIED states.

The general AI Engineer profile is ML/MLOps-oriented and is not treated as a gameplay-AI authority; P3 is a deterministic rules/state-machine system and introduces no ML dependency. These profiles are review guides, not autonomous workers or persistent agents.

## 14. Companion tracking

Package-by-package contract status, blockers, dependencies, open values and exit evidence are maintained in `docs/P3_PACKAGE_CONTRACT_COMPLETION_REGISTER.md`.

## 15. Change history

- 2026-12-24: Added source-grounded runtime, Save v7 migration, canonical entity, fixed-step/physics, attack, group and P2 transaction integration requirements. No gameplay implementation or test execution is claimed.
