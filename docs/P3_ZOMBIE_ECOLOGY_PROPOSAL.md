# AFTER ZERO — P3 Zombie Ecology Architecture Proposal

**Status:** ARCHITECTURE APPROVED — DOMAIN CONTRACT BASELINE RECORDED; IMPLEMENTATION NOT AUTHORIZED BY THIS DOCUMENT.
**Prepared:** 2026-12-24
**Source baseline reviewed:** `84fdd33c7d8d350d9828287f3d687c4aa97d2779`
**Authority:** `docs/FINAL_PRODUCT_ROADMAP.md`, `docs/PRODUCT_SCOPE.md`, approved decision log DEC-021, DEC-029, DEC-031, DEC-037, DEC-040, DEC-041, DEC-068 and DEC-069, plus the P1 SimulationClock contract and P2 distant-simulation/event contracts. DEC-095 references DEC-075, but the currently inspected decision-log snapshot has no standalone DEC-075 section; the 10-second safe-close behavior is confirmed in `EncounterCoordinator.SAFE_EXIT_USEC` and is treated as a source compatibility invariant pending record reconciliation.

## 1. Purpose and approved design boundary

P3 expands the existing single-target zombie prototype into a persistent zombie-centered threat ecology. It must make zombies materially affect exploration, shelter security, resource access, travel and community decisions, without turning AFTER ZERO into a combat-only game.

Already-approved constraints carried forward:
- Zombies are a defining threat, but avoidance, stealth, route choice and shelter planning must remain meaningful alongside combat (DEC-021).
- Bite accumulation and encounter boundaries retain the approved rules in DEC-029 and DEC-037; infection timing follows the latest DEC-040/041 decisions (24-hour active window plus a separate 48-hour critical rescue window). The current source implements a continuous 10-second no-threat safe-close (`EncounterCoordinator.SAFE_EXIT_USEC`); P3 preserves that behavior pending recovery/reconciliation of the standalone DEC-075 decision record.
- All deadlines and world-time effects use the single authoritative SimulationClock (DEC-068–073).
- P2 owns generic event transport, world identity, persistence and distant-simulation infrastructure. P3 owns zombie-specific event types, aggregate meaning, reducers and migration adapters.
- Existing P2 near/active/distant simulation tiers, bounded catch-up, persistent entity ownership, deterministic seed streams and at-least-once delivery are the integration boundary. No second clock or per-frame simulation of the whole city is allowed.
- Current zombie scene/controller is a deliberately small prototype: one target, direct distance detection, direct pursuit, one attack cadence and no sight occlusion, hearing, group behavior, navigation pathing or migration model. Its values are prototype values, not approved P3 balance.

## 2. Architecture options

### Option A — Fully individual simulation
Every zombie retains an individual AI and advances its perception, movement and decision logic across the whole city, including distant regions.

**Advantages:** maximum per-zombie continuity and simple conceptual ownership.

**Costs/risks:** CPU and memory scale with city population; distant simulation becomes expensive; chunk streaming and save/restore must preserve large numbers of active agents; this conflicts with the P2 aggregate/event tiering and the project's low-end hardware concern.

**Disposition:** not recommended.

### Option B — Hierarchical near/far ecology (recommended)
Use individual agents only where the player can meaningfully perceive/interact with them; coordinate nearby groups through a deterministic group-level model; represent distant populations and migration through P3-owned regional aggregates and P2's durable event transport.

**Advantages:** preserves readable local encounters while allowing city-scale movement and consequences; aligns with P2 ownership, persistence and bounded catch-up; scales work with relevance rather than total city population.

**Costs/risks:** requires explicit transition rules between individual and aggregate representations; entity identity, group membership and event idempotency need strict tests; distant outcomes are intentionally abstract.

**Disposition:** APPROVED by product owner on 2026-12-24; contract completion and review are authorized, gameplay implementation is not.

### Option C — Aggregate-first simulation
Represent nearly all zombies as regional/group aggregates and instantiate individuals only for short scripted or proximity encounters.

**Advantages:** lowest simulation cost and simplest city-wide population management.

**Costs/risks:** less emergent local continuity; group behavior may feel authored rather than naturally arising; transitions can be more visibly discontinuous.

**Disposition:** viable fallback if Option B cannot meet the measured performance budget.

## 3. Approved P3 work-package sequence (mechanics remain subject to their contracts)

1. **P3-A — Local perception and threat memory:** deterministic sight/line-of-sight and hearing stimuli; explicit last-known-position and forgetting semantics; no numerical ranges or decay rates selected here.
2. **P3-B — Pursuit and encounter behavior:** readable pursuit/search/attack transitions, obstacle-aware movement integration, fair warning and fallback opportunities; preserve current encounter and bite contracts.
3. **P3-C — Group coordination:** shared alert propagation, bounded group roles/targets and deterministic conflict resolution; avoid every zombie independently reacting to the same stimulus.
4. **P3-D — Near/far transition and migration:** change simulation detail/ownership of work for canonical individual entities without changing their P2 identity; represent anonymous bulk population as stable P3 cohorts in regional aggregates; cohort-to-individual spawn must atomically decrement cohort population and register the individual. The first implementation does not fold canonical individuals back into anonymous cohorts; use P2 event queue namespace `p3.zombie_ecology`.
5. **P3-E — Threat distribution and world response:** seed-derived regional pressure influenced by approved world state, time and stimuli; connect threat to route/resource/shelter choices rather than combat rewards alone.

Each package needs its own contract, Python reference/fixtures where useful, GDScript implementation, Godot SceneTree fixtures and measured acceptance. P3 domain events must be registered by P3 adapters; P2 remains domain-agnostic.

## 4. Approved sensory model and deferred alternatives

- **S1 — Vision only:** line-of-sight and visibility checks. Lowest complexity, but does not support the approved sound-sensitive world direction.
- **S2 — Vision + hearing stimuli (recommended):** vision uses range/occlusion; hearing consumes discrete, typed sound stimuli with source, position, intensity class and simulation timestamp. This enables player choices around movement, combat and environmental noise without a continuous sound simulation.
- **S3 — Multi-sense model:** vision, hearing, smell and additional environmental cues. More expressive, but adds balancing and performance costs without approved requirements for each sense.

No hearing radius, sound intensity threshold, memory duration, decay curve, group size, migration speed, population count or spawn rate is selected by this proposal. All such values remain `[PLACEHOLDER]` until separately justified and approved/tested.

## 5. Cross-cutting requirements

- **Determinism:** P3 pure reducers use named/versioned RNG streams, stable sorting/tie-breaks and no wall-clock input. Equivalent canonical results are required for identical canonical records, recorded sensor observations, event stream and simulation timestamps. Godot physics LOS outputs are not assumed bitwise-identical across platforms without separate proof.
- **Persistence:** stable zombie/group/cohort IDs, region aggregate revisions, event inbox receipts, explicit schema versions and fail-closed restore. Individually persistent zombies remain canonical P2 entity records while distant; regional aggregates represent anonymous bulk cohorts only. Never silently regenerate, fold or discard a stored population.
- **Streaming:** SceneTree creation/removal stays on the main thread; no zombie may exist simultaneously as both an authoritative regional aggregate member and an active scene entity.
- **Fairness/readability:** no unseen direct damage without a designed/telegraphed ambush; provide meaningful non-combat responses; do not make darkness an absolute movement lock.
- **Performance:** measure active-agent count, AI time, physics time, Navigation cost, event backlog, aggregate catch-up and memory on a representative fixture. Do not invent numerical budgets before profiling.
- **Audio:** keep the architecture middleware-free and compatible with the project's zero-cost/offline constraint unless a separate tool/license decision is approved. Sound stimuli are gameplay data; audio playback/occlusion remains a presentation adapter.
- **Testing:** test deterministic stimulus ordering, occlusion edge cases, duplicate event delivery, entity/aggregate handoff, save/load, stale generations, chunk-boundary transitions, encounter closure and infection regressions.

## 6. Product-owner decisions — APPROVED 2026-12-24

1. **Primary ecology architecture:** **APPROVED — Option B, hierarchical near/far ecology.**
2. **Local sensory model:** **APPROVED — S2, vision + hearing stimuli.**
3. **Implementation boundary:** **APPROVED — P3-A through P3-E in the sequence above.** Unapproved numeric parameters remain placeholders; new player-facing gameplay rules require separate approval.

The approved architecture and work-package sequence are recorded in `docs/P3_ZOMBIE_ECOLOGY_DOMAIN_CONTRACT.md`; runtime, persistence and transaction gates are detailed in `docs/P3_RUNTIME_PERSISTENCE_AND_INTEGRATION_CONTRACT.md`. Package dependencies, blockers and open values are tracked in `docs/P3_PACKAGE_CONTRACT_COMPLETION_REGISTER.md`. This approval authorizes contract completion and review only. It does not authorize P3 gameplay implementation, numerical balance selection, or runtime claims. Each work package remains gated by its contract and acceptance evidence.

## 7. Review lenses consulted

Current Agency Agents catalogue profiles were consulted as role-specific review guides: Game Designer, Level Designer, Software Architect, Godot Gameplay Scripter, Game Audio Engineer, Database Reliability Engineer, Code Reviewer, Performance Benchmarker, Test Automation Engineer, Test Results Analyzer, Evidence Collector and Reality Checker. The ML-oriented AI Engineer profile was not treated as a gameplay-AI authority. No autonomous or persistent agent execution is claimed.
