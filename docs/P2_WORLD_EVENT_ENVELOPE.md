# AFTER ZERO — P2 World Event Envelope and Domain Adapter Contract

**Status:** Generic P2 event queue reference implemented in GDScript/Python; domain adapter atomicity and physical durability remain incomplete; P3/P4 semantics are out of scope  
**Date:** 2026-12-23  
**Authority:** P2 City World Contract, P2 World Data Contract, P2 Interface and Validation Matrix, P1 State/Clock Contract and approved simulation-clock decisions.

## 1. Purpose and ownership

P2 owns a generic, persistent, deterministic event transport/scheduler. It does not own the meaning or gameplay consequences of P3 zombie-ecology events or P4 community-simulation events.

- P2 owns event identity envelope, due-time ordering, persistence, dispatch handoff, retry/replay protection and generic lifecycle.
- P3 owns zombie ecology event type IDs, payload schemas, eligibility, conflict resolution and consequences.
- P4 owns community event type IDs, payload schemas, eligibility, conflict resolution and consequences.
- P1 remains owner of the authoritative SimulationClock and save/load lifecycle boundary.
- P2 must not synthesize missing P3/P4 behavior when an adapter is absent.

This contract defines a transport envelope only. No zombie migration, horde, survivor role, relationship, morale, needs, settlement or encounter rules are introduced here.

## 2. Versioned envelope

Every persisted event uses a data-only record with these logical fields:

| Field | Required | Meaning / invariant |
|---|---:|---|
| `event_id` | yes | Stable world-scoped unique ID; retries and reloads retain the same ID |
| `event_type_namespace` | yes | Owning domain: `p2.world`, `p3.zombie_ecology`, or `p4.community` |
| `event_type_id` | yes | Stable type identifier allocated by the owning domain; never inferred from display text |
| `event_schema_version` | yes | Positive version for this event payload contract |
| `envelope_schema_version` | yes | Version for the generic transport envelope |
| `producer_id` | yes | Stable producer subsystem ID |
| `consumer_id` | yes | Stable intended domain adapter ID |
| `created_at_sim_usec` | yes | Non-negative timestamp from the authoritative P1 simulation clock |
| `due_at_sim_usec` | yes | Non-negative absolute due timestamp on the same clock; must be >= creation time |
| `scope` | yes | Typed stable world/district/region/chunk/entity reference; no scene path or Node pointer |
| `causation_id` | no | Stable ID of the event/command that caused this event |
| `correlation_id` | no | Stable ID grouping a multi-event operation |
| `payload` | yes | Data-only owner-defined payload, validated by the owning adapter/schema |
| `status` | yes | One of scheduled, dispatched, resolved, cancelled, or quarantined |
| `resolution_id` | conditional | Stable result ID required for resolved events |
| `attempt_count` | yes | Non-negative diagnostic count; must not influence gameplay outcome or random stream |
| `last_error_code` | no | Stable diagnostic code; no arbitrary exception text required for deterministic state |

The envelope schema version is independent of the P2 world schema, P1 save envelope, generator version, content catalog version and domain event payload schema version.

## 3. Time and deterministic ordering

- All timestamps are absolute integer microseconds from the authoritative P1 SimulationClock. No wall-clock timestamp or offline elapsed time may schedule or advance gameplay events.
- A pause, focus loss, minimize, OS suspension, or DEC-070 emergency stall does not advance due events.
- Due events are selected when `simulation_time_usec >= due_at_sim_usec`.
- For a batch with the same due timestamp, P2 dispatches in stable ascending `event_id` order. This is a transport ordering rule only; domain conflict resolution remains with P3/P4.
- Any event-local randomness must derive from `event_id`, `event_type_id`, `event_schema_version`, and an explicitly versioned domain stream. It must not depend on attempt count, frame number, chunk activation order or shared global RNG.
- Event scheduling must be idempotent: submitting the same `event_id` and identical canonical envelope twice is a no-op; submitting the same ID with different immutable fields is a hard identity conflict.

## 4. Delivery, receipts and consequence idempotency

A scheduler cannot guarantee exactly-once side effects merely by setting a status flag. The consumer boundary therefore requires an idempotent receipt protocol:

1. P2 persists a scheduled event before it becomes eligible for dispatch.
2. P2 marks/records dispatch intent and hands the immutable event to its registered consumer adapter.
3. The consumer validates namespace, type, both schema versions, scope and payload.
4. The consumer atomically records an inbox receipt keyed by `(consumer_id, event_id)` with its domain state mutation/result, or returns a typed rejection without applying effects.
5. P2 records the stable `resolution_id` and terminal status only after the consumer's durable acknowledgement is available.
6. On crash/reload, an event without a durable receipt may be redelivered. The consumer must return the prior receipt/result without repeating the consequence.
7. A terminal receipt and its domain mutation must be included in the same logical save transaction or recoverable journal protocol.

This yields at-least-once transport with idempotent domain effects. Do not claim exactly-once delivery. If atomic domain mutation plus receipt cannot be guaranteed by a consumer, its adapter is not production-ready and must expose the recovery limitation explicitly.

## 5. Lifecycle and failure semantics

| Condition | Required behavior |
|---|---|
| Unknown required namespace/type/schema | Quarantine and preserve raw validated envelope; do not silently discard or execute a fallback |
| Missing consumer adapter | Keep event pending/quarantined per explicit compatibility policy; never emulate P3/P4 |
| Invalid payload/scope | Reject with typed error; no domain mutation |
| Duplicate event ID, identical immutable content | Idempotent no-op / return existing receipt |
| Duplicate event ID, conflicting immutable content | Hard conflict; preserve existing record and reject new record |
| Consumer transient failure before receipt | Keep event recoverable and retry with same ID |
| Consumer already has receipt | Return existing resolution; no repeated effect |
| Cancellation before dispatch | Persist cancelled terminal state |
| Cancellation after dispatch | Domain owner must resolve cancellation race; P2 cannot reverse committed domain effects |
| Corrupt event record | Quarantine record, preserve save/backup and report typed recovery result |
| Save interrupted during dispatch | Recover from durable inbox/outbox receipt; no duplicate effect |

Quarantine must be visible to diagnostics and save recovery. A quarantined required event must not be silently treated as resolved.

## 6. Domain adapter contract

Each P3/P4 adapter must register a versioned descriptor before receiving events:

- stable `consumer_id` and owned namespace;
- supported event type IDs and payload schema versions;
- pure payload validator/normalizer;
- supported migration functions, if old payload versions are retained;
- deterministic event handler contract;
- inbox receipt persistence and atomicity strategy;
- typed rejection/transient-failure/permanent-failure results;
- owner-defined conflict-resolution rules;
- automated fixtures for replay, duplicate delivery, save/load, migration and crash recovery.

P2 passes an immutable validated envelope to the adapter and records its acknowledgement. P2 must not inspect or mutate owner-specific payload fields beyond generic envelope validation.

## 7. Save/restore integration

A coherent world snapshot includes scheduled events, terminal event receipts needed for replay protection, consumer inbox receipts, and any dispatch/outbox records not yet acknowledged.

Restore order:
1. validate outer save and P1/P2 schema versions;
2. validate world identity and authoritative clock snapshot;
3. validate generic event envelope structure and unique IDs;
4. resolve registered namespace/type/schema compatibility;
5. stage event queue and inbox/outbox receipts in isolation;
6. stage domain-owned event state with P3/P4 adapters;
7. activate dispatch only after the world snapshot is committed and lifecycle coordinator authorizes simulation.

Do not dispatch events while a world is only partially restored. A restored event with a due time earlier than the restored clock is due immediately after activation, but remains subject to stable ordering and idempotent consumer receipts.

## 8. Required automated fixtures

- EVT-001: envelope schema/version validation and unknown required type rejection.
- EVT-002: same timestamp ordering is stable by event ID, independent of insertion/load order.
- EVT-003: paused/offline/stall intervals do not advance event due state.
- EVT-004: duplicate identical schedule request is idempotent.
- EVT-005: conflicting duplicate event ID is rejected.
- EVT-006: crash after dispatch intent but before consumer receipt safely redelivers.
- EVT-007: crash after consumer mutation+receipt but before P2 acknowledgement returns prior receipt without duplicate effect.
- EVT-008: terminal receipt survives save/load and replay.
- EVT-009: unknown P3/P4 adapter/type is quarantined and preserved, not executed or discarded.
- EVT-010: payload migration is explicit, deterministic and owner-provided.
- EVT-011: cancellation-before-dispatch and cancellation-after-dispatch race behavior.
- EVT-012: corrupt event/inbox/outbox record preserves last valid snapshot/backup and yields typed recovery diagnostics.
- EVT-013: event-local RNG is independent of frame rate, chunk load order and retry count.
- EVT-014: staged restore does not dispatch until full world activation.

These fixtures are requirements only; they have not been implemented or executed.

## 9. Open decisions

- Whether the durable inbox/outbox is stored in the main world snapshot, append-only journal, or a hybrid.
- Retention/compaction policy for terminal event receipts and resolved events.
- Domain-specific priority/conflict semantics (owned by P3/P4).
- Supported event payload version retention windows (owned by each domain).
- Whether any event class needs a cancellable deadline or rescheduling semantics beyond creating a replacement event with a causation link.
- Storage cost and dispatch cadence under measured world scale.

**Status:** transport envelope and safety semantics proposed; P3/P4 type catalogs and domain rules intentionally remain unowned by P2 and pending their respective contracts.


## Version compatibility policy reference — 2026-12-23

See `docs/P2_VERSION_COMPATIBILITY_POLICY.md` for the proposed fail-closed compatibility matrix, independent version axes, staged migration ordering, generator/catalog compatibility rules, downgrade/backup safeguards and VC-001..VC-012 required fixtures. This is a technical proposal; version retention, old-generator support, quarantine UX and destructive recovery behavior remain open. No runtime validation is claimed.


## Durable producer/consumer transaction reference — 2026-12-23

`docs/P2_ENTITY_OWNERSHIP_AND_EVENT_DURABILITY_CONTRACT.md` closes the logical DB-14 boundary: producer mutation plus outbox record commit together; consumer domain effect plus durable inbox receipt commit atomically. Delivery remains at-least-once and effects are idempotent by `(consumer_id, event_id)`. Physical snapshot/journal/hybrid layout, retention/compaction and write-amplification remain open. EO-009..EO-016 supplement EVT-001..EVT-014.


## Generic event queue implementation checkpoint — 2026-12-24

Added a data-only queue with strict generic envelope validation, idempotent scheduling, conflicting-ID rejection, stable due ordering, dispatch attempt tracking, pending redelivery, consumer inbox receipt deduplication, resolution acknowledgement, pre-dispatch cancellation, quarantine and canonical queue snapshots. The same contract is implemented in GDScript and the Python reference.

The queue snapshot is embedded in P2 world snapshot schema v3. Schema-v1 snapshots migrate to empty event and aggregate collections; schema-v2 snapshots preserve their event queue and add an empty aggregate registry. Both migrations occur only after the original outer integrity hash has been verified. This is an in-memory reference/persistence-envelope capability, not a production disk journal or atomic filesystem commit. Consumer domain mutation plus inbox receipt still requires an owner adapter's atomic transaction; no P3/P4 handler is invented. Python and GDScript fixtures are authored/read back but NOT RUN.
