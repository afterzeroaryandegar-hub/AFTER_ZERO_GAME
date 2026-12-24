# AFTER ZERO — P3 Package Contract Completion Register

**Status:** DESIGN TRACKING BASELINE — package contracts are not implementation authorization.  
**Approval authority:** DEC-095 approves Option B, S2 and P3-A through P3-E sequence.  
**Current review baseline:** P3 design branch `design/p3-zombie-ecology-contracts`; P2 source baseline `d5472ef9f6afb978a2cc7e7d79494c7402ef0174`.  
**Companion authority:** `P3_ZOMBIE_ECOLOGY_DOMAIN_CONTRACT.md` and `P3_RUNTIME_PERSISTENCE_AND_INTEGRATION_CONTRACT.md`.

## 1. Approved baseline — do not reopen without evidence

| Decision | Approved baseline |
|---|---|
| Ecology architecture | Option B — near individual simulation, local group coordination, distant cohort/regional simulation |
| Sensory model | S2 — Vision + Hearing Stimuli |
| Work-package order | P3-A → P3-B → P3-C → P3-D → P3-E |
| Clock | P1 SimulationClock only |
| Event transport / world persistence | P2 infrastructure only; P3 owns domain types and reducers |
| Persistent identity | P2 world-level canonical entity registry; Nodes/chunks are projections |
| Delivery semantics | At-least-once P2 transport; idempotent P3 effects |
| Multiplayer | Out of current scope |
| Cost model | Zero-cost/offline; no paid middleware/service dependency without separate approval |

The current source implements a 10-second encounter safe-close. Preserve it as a source compatibility invariant while the standalone DEC-075 decision record is located. Infection stage timing follows DEC-040/041: 24-hour active treatment window and separate 48-hour critical rescue window. DEC-041 supersedes the older 48-hour active-window wording in DEC-031/037.

## 2. Package status and completion gates

| Package | Contract baseline | Runtime implementation gate | Remaining design work |
|---|---|---|---|
| **P3-A — Perception & Threat Memory** | Domain contract specifies canonical sample identity/outcomes, evidence-ledger semantics, batch-order-independent arbitration, simulation-time decay semantics and PER-001..016 acceptance fixtures. | **Blocked** until P2 exposes staged canonical entity mutation with expected entity/world revisions and atomic entity + outbox/inbox event participation; P2 API conformance fixtures must pass. | Still open: approve the versioned sampling cadence, vision/FOV and collision-layer policy, transient-occlusion grace, stimulus type catalog/expiry policies, memory representation/decay parameters and player-facing ranking priorities. No tuning values are selected. |
| **P3-B — Pursuit & Encounter Behavior** | State vocabulary and transition table specified; attack intent boundary added. | **Blocked for integrated acceptance** until movement/physics adapter ordering, attack request/result idempotency and EncounterCoordinator mapping are validated. | Finalize navigation failure policy, search pattern, attack eligibility/preconditions and cadence; map P3 states to the existing encounter contributor API; keep direct damage outside AI. Preserve DEC-029/037/040/041 and current source-backed 10-second safe-close behavior. |
| **P3-C — Deterministic Group Coordination** | Stateless coordinator, canonical membership, evidence provenance and group overlay specified. | **Blocked** until P2 exposes staged optional-record updates for group state. | Finalize group formation/dissolution triggers, alert propagation eligibility/cadence, target-conflict policy, merge/split semantics and group capacity. No gameplay leader election is required. |
| **P3-D — Near/Far Handoff & Migration** | Individual identity preservation and anonymous cohort policy specified. | **Blocked** until Save v7→new-schema migration and generic P2 transaction spanning entity/optional records, aggregates, outbox/inbox and event resolution are implemented and fault-tested. | Finalize cohort payload schema, cohort-to-individual materialization eligibility, count reconciliation, migration event types and crash-recovery protocol. First implementation does not fold canonical individuals back into anonymous cohorts. |
| **P3-E — Regional Threat Distribution & World Response** | Ownership boundary and aggregate/reducer responsibilities specified. | **Blocked** on P3-D cohort schema/transaction foundation and P2 bounded catch-up adapter. | Finalize region/cohort payload fields, deterministic time integration, threat-pressure derivation, typed world-response events and P4 consumer contract. Exact formulas/rates/region dimensions remain open. |

“Blocked” means the current source lacks a required integration capability; it does not mean the package design cannot be refined in parallel.

## 3. Open values — intentionally not selected

These are not missing accidental constants. They require playtest, representative fixture or performance evidence, and separate product-owner approval where they change player-facing rules:

- vision range, FOV/cone, target eligibility, occlusion layers and transient-occlusion grace;
- sound intensity classes, attenuation/occlusion, hearing eligibility, priority and lifetime;
- threat-memory strength representation, decay function and forgetting duration;
- wandering/investigation/search movement patterns, navigation retry policy and attack cadence;
- group capacity, alert propagation cadence, merge/split thresholds and role distribution;
- region dimensions, cohort size/population caps, migration eligibility/rates and spawn rates;
- regional threat formula, pressure tiers, route/resource/shelter consequences and world-response thresholds;
- per-package performance budgets, target concurrency, memory budget and event/catch-up budget beyond the existing P2 work-count limits.

No value may be copied from the current single-zombie prototype and described as approved P3 balance.

## 4. Cross-package dependency graph

```text
P1 SimulationClock + approved encounter/infection boundaries
                         |
P2 canonical entity registry, event queue, aggregate store,
   save/restore barrier and staged transaction capabilities
                         |
          +--------------+--------------+
          |              |              |
        P3-A            P3-C           P3-E*
          |              |              ^
          v              v              |
        P3-B          Group Records     |
          |                             |
          +-------------+---------------+
                        |
                      P3-D
                        |
                 P3-E cohort parity
```

`P3-E*` may refine its aggregate/reducer design while P3-A/C/B/D progress, but its implementation and parity acceptance depend on the finalized cohort and handoff contract from P3-D.

## 5. Required evidence before any package is called complete

Every package must supply the applicable evidence, all tied to an exact commit SHA:

1. **Python reference:** pure reducer/validator fixtures, deterministic ordering, negative cases, idempotency and migration where applicable.
2. **GDScript parity:** same canonical inputs and expected outputs as the Python reference; typed code and no hidden wall-time/Node-order dependencies.
3. **Godot SceneTree:** lifecycle, physics/navigation/audio adapter and main-thread behavior for the package.
4. **Persistence/recovery:** save/load, schema migration, duplicate delivery, interrupted commit and restore-before-activation fixtures.
5. **Cross-tier parity:** near/far equivalence wherever promised; any intentional approximation must be explicit, separately approved and tested.
6. **Performance:** representative stress fixture with active entity count, perception/LOS cost, navigation cost, group reducer cost, aggregate catch-up, event backlog and memory.
7. **Evidence record:** exact command, engine/tool version, commit SHA, fixture IDs, raw result and PASS/FAIL/NOT RUN/NOT VERIFIED status.

Authored fixtures are not execution evidence. A documentation commit does not close a package.

## 6. Immediate next engineering sequence

1. Finish P3-A's canonical observation, hearing-event and threat-memory schema details without selecting tuning values.
2. Specify the P2 entity-payload update transaction required for P3-A and P3-B; keep the API generic and domain-agnostic.
3. Finish P3-B's movement/physics and attack-result adapter contracts, including the existing encounter coordinator and bite/infection regressions.
4. Specify P2 optional-record transactions and finalize P3-C group record schema.
5. Close Save v7 migration and the P2 multi-participant staged transaction design before P3-D implementation.
6. Finalize P3-E cohort payload and region reducer only after P3-D's ownership/count rules are stable.

## 7. Change history

- 2026-12-24: Created from live source review and the approved P3 architecture. This register distinguishes specified contracts, missing P2 integration capabilities, open player-facing values and required evidence. No P3 implementation or runtime tests are claimed.
