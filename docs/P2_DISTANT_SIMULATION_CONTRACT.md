# AFTER ZERO — Distant Simulation and Catch-up Contract

**Status:** P2-E generic region-aggregate storage, atomic aggregate/event transaction hooks, durable event transport, bounded catch-up, active/distant reducer parity fixture and v5 persistence integration are source-complete. P3/P4 production domain handlers remain owned by their respective stages.

## 1. Scope and ownership

P2 owns generic scheduling, durable event transport, region-level aggregate storage hooks, authoritative clock integration, deterministic catch-up orchestration and persistence boundaries.

P3 owns zombie/ecology domain state and its aggregate semantics. P4 owns community/faction domain state and its aggregate semantics. P2 must not invent their rules, rates, probabilities, conflict outcomes or gameplay consequences.

## 2. Distant representation — DB-12

Select a hybrid representation:

- **Durable scheduled events** represent discrete, causally meaningful transitions with a known due time or trigger condition: arrival, expiry, state transition, scheduled work completion, and similar domain-owned events.
- **Region aggregates** represent compact summaries of large populations or continuous state that should not require one live Node/entity per simulated actor while distant.
- **Canonical entity records** remain authoritative for individually persistent entities whose identity, inventory, health, ownership or unique state must survive streaming.
- **Derived spatial indexes** are rebuilt from canonical records and region/aggregate ownership; they are not independent authority.

A domain adapter decides which state belongs in events, aggregates or individual canonical entities. The same entity or effect must not be authoritatively represented in two layers at once.

On activation/approach, the adapter materializes only the entities and details required by the active simulation; on departure, it folds results back into its canonical distant representation under one coordinator snapshot boundary. Conversion must be deterministic and reversible to the extent required by that domain's contract.

## 3. Distant update cadence — DB-13

Select event-driven scheduling as the primary wake-up mechanism, with deterministic reconciliation on region activation and at explicitly requested maintenance boundaries.

- A region with no due event and no domain-defined continuous process need not receive a periodic update solely because wall-clock time passed.
- A due durable event wakes the relevant adapter at its authoritative simulation timestamp.
- Continuous aggregate evolution must declare a deterministic integration/catch-up rule owned by the domain adapter. P2 provides the elapsed simulation interval and bounded scheduling opportunity; it does not invent the formula.
- On region reactivation, the adapter reconciles from its last committed simulation timestamp to the current authoritative SimulationClock time. It must not simulate time backwards or double-apply already receipted events.
- Catch-up work is bounded per coordinator pass to protect frame time. Remaining work stays durable and is resumed in deterministic order; it may not be silently skipped.
- Any approximation or time-step coalescing that changes gameplay outcomes requires explicit P3/P4 domain approval and parity fixtures.

Selected conservative coordinator caps: at most 8 due events per pass and at most 4 domain-owned catch-up steps per region pass. These are work-count limits, not elapsed-time claims; the domain adapter owns the meaning and duration of each step. Region size and population caps remain domain/content decisions.

## 4. Determinism and persistence

- Event ordering uses due simulation timestamp, then stable event ID as the tie-break.
- Aggregate updates use stable region IDs, explicit schema versions and deterministic arithmetic/ordering.
- The same initial aggregate, event stream and elapsed simulation interval must produce the same canonical result regardless of chunk load order or frame partitioning.
- Event receipts, aggregate revisions and last-processed simulation timestamp are committed consistently.
- A crash before commit replays the uncommitted operation; a crash after commit returns the durable prior result.
- Unknown required domain adapters or aggregate schemas are preserved and block unsafe activation; P2 does not drop them or substitute defaults.
- Active simulation remains authoritative while loaded. A region may not be advanced simultaneously by active entity simulation and distant aggregate simulation.

## 5. Required fixtures

| Fixture | Assertion |
|---|---|
| DS-001 | Discrete event due-time ordering is stable by due timestamp and event ID. |
| DS-002 | Region aggregate and event revisions commit at one coordinator boundary. |
| DS-003 | A region is not advanced by both active and distant simulation at the same time. |
| DS-004 | Reactivation catch-up uses authoritative SimulationClock time, not wall-clock time. |
| DS-005 | Repeated catch-up with the same committed interval is idempotent. |
| DS-006 | Splitting elapsed time across different frame partitions yields equivalent canonical results for adapters that claim partition independence. |
| DS-007 | Bounded catch-up defers remaining work durably without skipping it. |
| DS-008 | Unknown required adapter/schema blocks activation while preserving source data. |
| DS-009 | Chunk load/unload order does not change aggregate/event outcomes. |
| DS-010 | P3/P4 adapters own and pass domain-specific active-vs-distant parity fixtures. |

These are required future fixtures; none are claimed executed.

## 6. Decision register impact

- **DB-12:** CLOSED at framework-contract level as hybrid (durable discrete events + domain-owned region aggregates + canonical unique entities). P3/P4 representation semantics remain their responsibility.
- **DB-13:** CLOSED at framework-contract level as event-driven wakeups plus deterministic bounded catch-up/reconciliation. Numeric cadence and budgets remain open.
- **P2-E/P2-F:** still require implementation, P3/P4 adapters, parity tests and performance measurements. No domain behavior is approved by this framework contract.

## 7. Non-goals

This contract does not define zombie ecology, community/faction behavior, combat/encounters, population density, event rates, aggregate formulas, exact region dimensions, update cadence values, or a Godot runtime implementation.


## Generic region aggregate storage checkpoint — 2026-12-24

Added `P2RegionAggregateStore` in GDScript and a matching Python reference. P2 treats the domain payload as opaque and validates only world identity, owning domain namespace (P3/P4), stable region ID, aggregate schema version, monotonic revision, non-regressing authoritative simulation timestamp, canonical payload and SHA-256 integrity. Updates use compare-and-swap; records are canonically ordered and included in P2 world snapshot schema v3.

World snapshot schema v1 migrates to v3 with an empty event queue and empty aggregate registry. Schema v2 preserves its event queue and initializes an empty aggregate registry. Both migrations verify the original outer integrity hash before upgrade. These are storage hooks only: no zombie/community formulas, catch-up cadence, approximation, active/distant handoff, or P3/P4 adapter behavior is invented. Python/GDScript fixtures are authored/read back but NOT RUN; engine/runtime validation remains NOT RUN.


## Aggregate/outbox/inbox transaction hooks — 2026-12-24

The P2 world store now exposes staged transaction APIs for domain-owned region aggregates:

- Producer path: `commit_region_aggregate_and_event` commits one aggregate revision and its scheduled outbox event together, or commits neither.
- Consumer path: `commit_region_aggregate_and_receipt` commits the next aggregate revision, inbox receipt and event resolution together, or commits neither.
- Both paths validate against staged copies and publish one aggregate world revision. Aggregate payloads remain opaque; the P3/P4 adapter must compute the candidate state and its canonical integrity hash.

These hooks provide a reference atomic boundary inside the in-memory P2 world snapshot. They do not prove physical disk transaction durability or atomically include arbitrary external P3/P4 state held outside the region aggregate. P3/P4 adapters and active-vs-distant parity remain unimplemented.


## Bounded event-driven coordinator checkpoint — 2026-12-24

Added `P2DistantSimulationCoordinator` in GDScript and a matching Python reference. Callers provide the authoritative simulation timestamp and an explicit per-pass event budget; the coordinator combines due scheduled events with unreceipted dispatched events, orders by (due simulation time, stable event ID), and returns unprocessed IDs as deferred work. Domain handlers are registered by consumer ID and return a candidate opaque region aggregate, expected revision and resolution ID. Successful handlers commit aggregate effect + inbox receipt + event resolution through the atomic store API.

Unknown required adapters are quarantined without deleting the event. Transient/invalid handler results leave dispatched events pending for deterministic redelivery. No numeric budget is selected by P2; the caller must supply it. The coordinator does not advance continuous aggregate formulas, choose time-step approximation, or implement P3/P4 behavior. GDScript/Python fixtures are authored/read back but NOT RUN.


## World-session barrier integration — 2026-12-24

Each `P2WorldSession` now owns a `P2DistantSimulationCoordinator` bound to its persistence store and exposes explicit adapter registration and bounded processing methods. `WorldSessionCoordinator.process_distant_world_events` permits dispatch only while the world-session lifecycle is ACTIVE. Snapshot quiescence and restore preparation/commit therefore prevent new distant event dispatch through the coordinator API. The caller still supplies the authoritative SimulationClock timestamp and explicit event budget; no implicit wall-clock scheduling is introduced.

No P3/P4 adapters are registered by the current main scene. The framework is callable and source-integrated, but automatic tick scheduling, domain simulation, active/distant parity and engine validation remain open.


## Authoritative clock-step gate — 2026-12-24

Added `WorldSessionCoordinator.process_distant_world_events_for_current_step`, which reads `SimulationClock.simulation_time_usec` and refuses dispatch unless the clock is currently dispatching a fixed simulation step. The lower-level explicit-time method remains available for deterministic fixtures and controlled orchestration. No wall-clock time or implicit cadence is used. The runtime owner still supplies the per-step event budget; no numeric budget or automatic per-frame scheduler is selected.


## P2-F time adapter source checkpoint — 2026-12-24

Added `P2WorldTimeAdapter` as a read-only adapter over the authoritative `SimulationClock.simulation_time_usec`. The caller must supply a positive day duration and an authored `Curve`; the adapter computes normalized phase with integer modulo and samples the supplied curve. It does not own or mutate gameplay time, select day length, invent a sunrise/sunset curve, or alter gameplay systems. GDScript regression fixtures are authored/read back but NOT RUN. DB-15 and P2-F remain OPEN pending curve/day-length approval, renderer/readability review and world-event behavior contracts.


## Atomic transaction failure fixtures — 2026-12-24

Extended the producer/consumer transaction fixtures to force failure after the staged aggregate update has succeeded: a duplicate outbox event must leave the original aggregate and world revision unchanged; an inbox consumer mismatch must leave the aggregate unchanged and the event dispatched for retry. The positive path then commits the consumer aggregate, receipt and resolution. Both Python and GDScript fixtures are authored/read back but NOT RUN.


## Invalidated adapter dispatch guard — 2026-12-24

The GDScript coordinator now validates the registered Callable immediately before changing an event from scheduled to dispatched. A Callable that becomes invalid after registration is reported as INVALID_DOMAIN_ADAPTER without incrementing attempt_count or moving the event into dispatched/redelivery state. A regression fixture explicitly invalidates the registered adapter and verifies the event remains scheduled with zero attempts. This guard preserves retry semantics and avoids manufacturing a failed delivery for a handler that was never invoked. Fixture authored/readback only; Godot execution remains NOT RUN.


## Bounded aggregate reconciliation adapter — 2026-12-24

Added `P2DistantSimulationCoordinator.reconcile_region` in GDScript and the Python reference. A domain adapter is registered by its P3/P4 namespace and receives the current sealed aggregate, authoritative target simulation timestamp and explicit maximum step count. P2 validates identity, revision, integrity, monotonic timestamp, reported work count and forward progress before committing the next aggregate revision through the world store. If the adapter stops before the target, the committed timestamp remains the durable resume cursor and the result is marked deferred. Invalid, over-budget, regressing or forged results are rejected without publishing an aggregate revision.

`P2WorldSession` exposes registration/reconciliation, and `WorldSessionCoordinator` gates the operation through the active world-session lifecycle. The domain callback still owns all continuous formulas, step size, approximation and parity semantics; P2 validates only the bounded transaction contract. Python and GDScript regression fixtures cover partial progress, completion, budget rejection and no-mutation failure behavior. Fixtures are authored/readback only and NOT RUN; no P3/P4 handlers or outcome parity are claimed.


## P2-E completion record — 2026-12-24

`P2DistantSimulationPolicy` supplies default limits of 8 event dispatches and 4 catch-up steps per pass. `P2DistantSimulationCoordinator` exposes default entry points while retaining explicit-budget APIs. A fixture-only deterministic reducer applies the same event effect through an active path and a distant aggregate/event receipt path; the canonical aggregate outputs must match. The resulting aggregate and resolved receipt are verified across the atomic v5 world snapshot. This proves P2 transport/transaction parity for the fixture reducer only; it does not claim P3 zombie or P4 community gameplay handlers exist.


## Startup fixed-step dispatch integration — 2026-12-24

A startup source audit found that the main-scene bootstrap invoked the lower-level explicit-timestamp event API from its wall-frame streaming timer. Although that API remains useful for deterministic fixtures and controlled orchestration, it bypassed the fixed-step guard at the production call site. `P2StartupBootstrap` now subscribes to `SimulationClock.step_advanced` and dispatches the bounded event pass through `WorldSessionCoordinator.process_distant_world_events_for_current_step`. Wall-frame cadence remains limited to chunk streaming and renderer presentation. This aligns production dispatch with the authoritative simulation-step barrier; source readback is verified, but Godot signal/runtime execution remains NOT RUN.


Distant event dispatch is also gated on successful P2 world-runtime readiness. If initial chunk materialization or a later streaming pass fails, the bounded event handler remains dormant until the runtime recovers; due events remain durable and are processed later under the existing per-step budget. This avoids advancing distant consequences while the playable world is not ready.
