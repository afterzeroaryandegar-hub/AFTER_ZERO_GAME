# P1-B — Six Survival Needs Contract

**Status:** DOMAIN CONTRACT DRAFT — no P1-B gameplay implementation started  
**Date:** 2026-12-23  
**Authority:** DEC-014, DEC-016–020 and the P1 survival specification. Confirmed decisions take precedence; unapproved mechanics and numeric tuning remain OPEN.

## 1. Scope and ownership

P1-B covers hunger, thirst, sleep/fatigue, health, body temperature, and general illness. Zombie-bite infection remains owned by P1-D; physical injury records/effects remain owned by P1-C. Treatment and shelter medical support remain owned by P1-E.

SurvivalState is the sole owner of need-state values and need transitions. PlayerController, HUD, inventory, environment and AI may issue commands or consume read-only results; they must not independently advance or mutate canonical need values. P1-B must use the authoritative SimulationClock contract from P1-A and must not advance from per-node physics delta independently.

## 2. Existing compatibility baseline

Source audit of `scripts/player_controller.gd` confirms:
- health is an integer with a current 0–100 range;
- hunger and thirst are floating-point values currently initialized and restored within a 0–100 range;
- food/water consumption currently restores a fixed amount, clamped to 100;
- hunger and thirst currently decay in PlayerController physics processing;
- when either hunger or thirst reaches zero, a shared periodic non-blockable damage tick is applied;
- these existing depletion rates, restoration amounts, damage interval and damage amount are MVP implementation values, not approved final P1 balance.

P1-B must preserve the player-facing health/hunger/thirst compatibility expected by the v4 save fields while moving ownership and time advancement into the new survival domain. Do not silently reinterpret legacy saved values or reset them during migration.

## 3. Need-by-need behavioral contract

### 3.1 Hunger and thirst
- Remain simple background needs with low-micromanagement UX (DEC-016/017).
- Retain the existing bounded legacy-compatible values during transition; 0 represents depleted and 100 represents full for the current implementation.
- Food/water actions are simple restoration commands; no manual calorie accounting, water-quality meter or repeated consumption bookkeeping.
- Contaminated water may be a source of general illness, but contamination rules and item/world data are not yet specified.
- Severe depletion may affect health/performance as approved by DEC-017; exact thresholds, effects, and final rates remain OPEN.
- Replace independent physics-delta decay with clock-derived elapsed simulation time only after P1-A conversion/lifecycle policy is closed.

### 3.2 Sleep and fatigue
- Fatigue accumulates in the background; rest/sleep is initiated in a safe location, and the player does not manage sleep phases or a continuous schedule (DEC-018).
- Adequate rest reduces fatigue; severe fatigue gradually impairs performance.
- Emergencies/threats may interrupt rest; continuing activity while tired remains the player's choice and has consequences.
- Fatigue direction, canonical range, accumulation/recovery rates, severe thresholds, safe-location predicate, rest interaction, interruption conditions, and exact performance effects are OPEN. Do not select defaults in code or save migration.

### 3.3 Health
- Retain one clear overall health condition and existing 0–100 compatibility (DEC-019).
- Injury-specific consequences belong to P1-C; zombie infection consequences belong to P1-D. P1-B must provide a single, explicit integration point for damage/healing without duplicating or double-counting effects.
- Health reaching zero remains the terminal player-death condition unless superseded by an approved product decision.
- The relationship between severe hunger/thirst, fatigue, temperature, general illness and health damage is not numerically defined here; no duplicate periodic damage paths may be introduced.

### 3.4 Body temperature
- Must represent a survival condition affected by world/environment context, not an arbitrary standalone timer.
- Temperature inputs must come from explicit environment data/contracts (e.g. ambient conditions and exposure/protection sources) and be deterministic.
- Units, neutral point, exposure bands, clothing/protection, heat sources, accumulation/recovery, warning thresholds, performance/health consequences and environmental source schema are OPEN.
- Until those dependencies are defined, P1-B may establish interfaces/data ownership only; it must not simulate guessed temperature values.

### 3.5 General illness
- General illness is distinct from deterministic zombie-bite infection (P1-D) and from physical injury (P1-C).
- Contaminated water is an approved possible source; no broader source catalog is approved by this contract.
- Illness catalog/IDs, exposure and incubation rules, progression, severity, duration, effects, treatment/medicine and save representation are OPEN.
- No random illness chance, disease list, symptoms or medicine behavior may be invented. The domain may define a neutral empty state and interface boundary, but must not persist speculative illness fields as if finalized.

## 4. UX and warning rules

- Normal needs progress quietly; warnings appear only when an actionable decision is meaningful (DEC-016).
- Avoid permanent multi-meter micromanagement, per-need spam and medical-dashboard presentation.
- Health remains the overall condition; detailed injury/infection presentation is delegated to their owning domains.
- Warning thresholds, severity labels and event cadence are OPEN unless already explicitly approved. DEC-015's four-level need status is PROPOSED, not confirmed; it must not be implemented as an approved universal enum.

## 5. Persistence contract boundary

- Existing v4 `health`, `hunger`, and `thirst` remain canonical compatibility fields in v5; do not duplicate them inside `p1_survival`.
- `p1_survival` may contain only finalized P1-B-owned fatigue, body-temperature and general-illness representations.
- Values must be finite and validated against finalized domain rules; do not clamp malformed persisted values silently during validation.
- Migration must preserve legacy values exactly subject only to already-approved canonical validation. New P1-B values may receive defaults only after those defaults are explicitly specified and approved.
- No gameplay progression is derived from wall-clock time or offline duration.

## 6. Dependency gates before implementation

1. P1-A must provide an approved clock advancement/lifecycle contract before any need rates or in-game-hour deadlines are implemented.
2. Fatigue needs an approved range/direction, rate, severe threshold, safe-rest and interruption contract.
3. Temperature needs an environment input contract and approved exposure/protection/effect model.
4. General illness needs an approved minimal catalog and progression/treatment contract.
5. Health integration needs one damage/healing authority and explicit non-duplicating consequences across P1-B/P1-C/P1-D.

## 7. Required deterministic regression coverage

- legacy v4 health/hunger/thirst round-trip and v1–v4 migration preservation;
- bounds and finite-value rejection for all finalized need values;
- clock pause/load/restart/offline-freeze invariants inherited from P1-A;
- hunger/thirst restoration at full/depleted boundaries and no item consumption on no-op restoration;
- no double damage when multiple needs are depleted;
- fatigue accumulation/recovery, safe-rest eligibility and interruption once approved;
- temperature exposure/recovery and environment-source changes once approved;
- illness exposure/progression/clearance and separation from zombie infection once approved;
- warning idempotence and HUD read-only ownership.

## 8. Current status

**Contract boundary drafted; numerical and domain dependencies remain OPEN. P1-B implementation NOT STARTED. Godot runtime NOT VERIFIED.** This document does not authorize guessed balance values or waive P0 runtime validation.
