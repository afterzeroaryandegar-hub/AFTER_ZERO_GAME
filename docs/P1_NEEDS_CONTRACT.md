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
- Rest restores 10 fatigue points per in-game hour, capped at 100. Sleep recovery is proportional to the fatigue deficit at sleep start: (100 - fatigue_at_sleep_start) × elapsed_sleep_usec ÷ (8 in-game hours in usec), capped at 100; a completed 8-hour safe sleep reaches 100, while interrupted sleep grants only proportional recovery.
- A direct threat immediately interrupts sleep/rest; the authoritative clock returns from 60× to normal 12× active-play mode. Sleep cannot begin in an unsafe location. Continuing activity while tired remains the player's choice and has consequences.
- Approved fatigue model: canonical range 0–100; 100 = fully rested and 0 = exhausted. Suggested status bands are 60–100 normal, 30–59 tired, 10–29 very tired with performance/stamina reduction, and 0–9 exhausted. Continuous wakefulness depletes the full range over 24 in-game hours. A 2-hour rest restores 20 points; 8 hours of safe sleep restores fatigue to 100. Sleep is unavailable in unsafe locations and is interrupted by a direct threat. The player may continue acting while fatigued and bears the resulting performance penalties. These values and the DEC-073 recovery rules are approved design baselines and remain subject to later balance validation, not runtime-verified.

### 3.3 Health
- Retain one clear overall health condition and existing 0–100 compatibility (DEC-019).
- Injury-specific consequences belong to P1-C; zombie infection consequences belong to P1-D. P1-B must provide a single, explicit integration point for damage/healing without duplicating or double-counting effects.
- Health reaching zero remains the terminal player-death condition unless superseded by an approved product decision.
- All health damage/healing from survival needs, injuries and zombie infection must pass through one centralized Health authority. Domain systems submit typed damage/healing requests; Health applies each accepted event once, clamps the canonical 0–100 value, owns death transition, and prevents duplicate/overlapping application. Exact damage magnitudes remain separately governed by the owning domain contracts; no duplicate periodic damage paths may be introduced.

### 3.4 Environmental temperature
- Temperature is measured as ambient/world temperature in degrees Celsius (°C), not the player's core body temperature.
- Below 5°C is the cold-exposure danger band; above 30°C is the heatstroke danger band. The interval from 5°C through 30°C is the defined non-extreme ambient band. These two outer thresholds are approved by the user.
- Environmental temperature must be supplied by explicit, deterministic world/environment data. Clothing, shelter, shade, wind, rain, wetness and heat sources may modify exposure and recovery, but their exact coefficients, accumulation rates, warning cadence and health/performance consequences remain open for domain design; do not infer a body-temperature scale or use 35–38°C thresholds.

### 3.5 General illness
- General illness is separate from zombie-bite infection and physical injury. The initial illness catalog contains one disease: illness caused by contaminated water.
- Drinking contaminated water creates an illness case; further contaminated-water exposure while the case is unresolved worsens that same case.
- Severity has three levels: mild, serious and critical. Baseline progression/duration targets are 12, 24 and 48 in-game hours respectively; detailed transition semantics and symptom/effect magnitudes remain implementation/balance details to be finalized without changing this approved three-tier model.
- Clean water, rest and general medicine support recovery. General medicine does not treat zombie infection; special anti-infection medicine does not treat general illness.
- No random illness chance or additional disease catalog is authorized by this contract.

## 4. UX and warning rules

- Normal needs progress quietly; warnings appear only when an actionable decision is meaningful (DEC-016).
- Avoid permanent multi-meter micromanagement, per-need spam and medical-dashboard presentation.
- Health remains the overall condition; detailed injury/infection presentation is delegated to their owning domains.
- Fatigue labels/bands and the ambient-temperature danger thresholds above are approved. Other warning cadence and illness presentation should remain actionable and low-noise. DEC-015's universal four-level status model remains PROPOSED, not approved.

## 5. Persistence contract boundary

- Existing v4 `health`, `hunger`, and `thirst` remain canonical compatibility fields in v5; do not duplicate them inside `p1_survival`.
- `p1_survival` may contain only finalized P1-B-owned fatigue, body-temperature and general-illness representations.
- Values must be finite and validated against finalized domain rules; do not clamp malformed persisted values silently during validation.
- Migration must preserve legacy values exactly subject only to already-approved canonical validation. New P1-B values may receive defaults only after those defaults are explicitly specified and approved.
- No gameplay progression is derived from wall-clock time or offline duration.

## 6. Dependency gates before implementation

1. P1-A provides the approved clock advancement/lifecycle contract: 12× normal active play, 60× during sleep/rest, one central clock, fixed one-second steps and bounded catch-up. Implementation still requires P1-A code and regression tests.
2. Fatigue behavior is approved at the baseline level above; remaining tuning and implementation details must preserve it.
3. Temperature thresholds and units are approved; environmental input schema, exposure/protection coefficients and consequences still require implementation design.
4. General illness initial catalog, severity tiers, baseline durations and treatment separation are approved; exact progression/effect implementation details remain to be specified.
5. Health integration is approved as one centralized damage/healing/death authority across P1-B/P1-C/P1-D.

## 7. Required deterministic regression coverage

- legacy v4 health/hunger/thirst round-trip and v1–v4 migration preservation;
- bounds and finite-value rejection for all finalized need values;
- clock pause/load/restart/offline-freeze invariants inherited from P1-A;
- hunger/thirst restoration at full/depleted boundaries and no item consumption on no-op restoration;
- no double damage when multiple needs are depleted;
- fatigue accumulation/recovery, safe-rest eligibility, 60× sleep/rest mode, proportional interrupted-sleep recovery, direct-threat interruption and return to 12×;
- temperature exposure/recovery and environment-source changes once approved;
- illness exposure/progression/clearance and separation from zombie infection once approved;
- warning idempotence and HUD read-only ownership.

## 8. Current status

**Core P1-B domain decisions approved and recorded; detailed environmental coefficients, illness transition/effect details and balance tuning remain implementation-level work. P1-B gameplay implementation NOT STARTED. Godot runtime NOT VERIFIED.** This document does not authorize guessed balance values or waive P0 runtime validation.


## Approved fatigue and illness timing amendments — DEC-076/077 (2026-12-23)

- Fatigue movement effects are fixed: 30–59 = tired status/low-noise warning only, no speed penalty; 10–29 = movement speed −10%; 0–9 = movement speed −20%. No separate Stamina system/bar is added. Existing 0–100 fatigue scale and DEC-067/073 accumulation/recovery rules remain authoritative.
- Contaminated water starts one mild general-illness case. If untreated, 12 in-game hours in mild advances to serious; 24 in-game hours in serious advances to critical. Critical has a 48 in-game-hour baseline response window; its expiry does not instantly kill the player, but untreated illness then causes ongoing damage through centralized Health.
- Damage magnitude, treatment effects and detailed balance remain unspecified and require separate approval; do not invent values. Repeated exposure worsens the same unresolved case, not a parallel case. General illness treatment remains separate from zombie-infection treatment.
- These decisions are approved design only. P1-B implementation, automated execution and Godot runtime verification remain NOT STARTED / NOT VERIFIED.


## DEC-078 — Approved ambient-temperature exposure principles

- Keep temperature as deterministic ambient/world °C; below 5°C is cold danger, above 30°C is heatstroke danger, and 5–30°C is non-extreme. Do not model player core-body temperature.
- Exposure accumulates gradually with duration. Brief exposure followed by prompt exit must not cause severe or immediate damage.
- Suitable clothing, shelter, shade and appropriate heat/cooling sources reduce exposure; wind, rain and wetness intensify it.
- A safe, suitable environment gradually reduces accumulated exposure; recovery is not instantaneous.
- Consequences escalate: actionable low-noise warning first, performance effects only after sustained/severe exposure, and advanced-stage Health damage only through centralized Health.
- Exact rates, coefficients, stage thresholds, warning cadence and effect magnitudes remain open for separate design/balance decisions. Do not invent values.
- DEC-078 approves principles only. Implementation and runtime verification remain NOT STARTED / NOT VERIFIED.

## DEC-079 — Approved environmental exposure index

- Track accumulated environmental exposure using a hidden internal index in the range 0–100; do not display a separate HUD meter.
- At 25, issue a low-noise actionable warning. At 50, performance consequences begin. At 75, Health damage may begin, exclusively through the centralized Health authority.
- Suitable clothing, shelter, shade and appropriate heating/cooling sources reduce accumulation; wind, rain and wetness intensify it. Safe, suitable conditions gradually reduce accumulated exposure.
- The index represents accumulated exposure, not core-body temperature. Ambient input remains deterministic world °C with danger bands below 5°C (cold) and above 30°C (heat).
- Exact rates, modifiers, performance-effect details and Health damage magnitudes remain OPEN for separate implementation/balance design. DEC-079 does not invent these values.



## DEC-080 — General illness treatment rules (approved, 2026-12-23)

- Renewed contaminated-water exposure while a general-illness case is unresolved worsens that same case and pauses recovery; it does not create a parallel case.
- Clean water and rest support gradual natural recovery; neither is an instant cure.
- General medicine accelerates recovery and is usable in mild, serious and critical stages.
- In the critical stage, medicine may accelerate recovery, but ongoing Health damage continues through the centralized Health authority until the illness is controlled.
- General medicine treats general illness only; zombie anti-infection medicine remains separate and cannot substitute for it.
- Exact recovery rates, medicine-use/dose parameters, effect timing and Health damage magnitudes remain OPEN for separate implementation/balance decisions. Do not invent values.
- Design approved only; implementation, automated tests, balance validation and Godot runtime verification NOT RUN.

## DEC-081 — General illness recovery and medicine persistence (approved, 2026-12-23)

- Natural recovery proceeds only after contaminated-water exposure stops, supported by clean water and rest. Each illness stage has its own defined recovery duration; the actual durations remain OPEN and must not be guessed.
- General medicine doubles the recovery rate; it is not an instant cure.
- Renewed contaminated-water exposure pauses recovery and worsens the same unresolved case; it does not create a parallel case.
- Active medicine effect/duration must not be wasted during renewed contamination; preserve/pause the active treatment effect until contaminated exposure stops, then allow recovery to continue.
- This remains general-illness treatment and does not cross-treat zombie infection.
- Exact stage recovery durations, medicine-use/timing parameters and Health damage magnitudes remain OPEN. DEC-081 is design approval only; implementation, automated tests, balance validation and Godot runtime verification NOT RUN.


## DEC-082 — General illness stage recovery durations (approved, 2026-12-23)

Base recovery duration per stage: mild 12 in-game hours, serious 24 in-game hours, critical 48 in-game hours. General medicine doubles recovery speed, so effective durations while its effect is active are 6, 12 and 24 in-game hours respectively. Renewed contaminated-water exposure pauses recovery progress; after exposure stops, recovery resumes from the remaining duration. Same-case worsening and preservation/pausing of active medicine effect remain governed by DEC-080/081. Design approval only; implementation, automated tests, balance validation and Godot runtime verification NOT RUN.


## DEC-083 — Approved ambient-temperature exposure rates and consequences (2026-12-23)

- Keep the hidden accumulated environmental-exposure index in 0–100. Input remains ambient/world temperature in °C, not core-body temperature; 5–30°C remains non-extreme.
- Accumulation per in-game hour: 1–4°C = +1; 0 to −10°C = +2; below −10°C = +3; 31–35°C = +1; 36–40°C = +2; above 40°C = +3. No accumulation band is added for 5–30°C.
- Suitable clothing reduces exposure accumulation by 30%; suitable shelter by 50%; an appropriate heating/cooling source by 75%.
- Each of wind, rain and wetness increases the exposure rate by 25%. Protection and aggravation modifiers are applied together; the resulting rate must never be negative. Exact technical composition of simultaneous modifiers is an implementation detail and must not be guessed inconsistently.
- Recovery: safe, suitable environment reduces the index by 2 per in-game hour; suitable shelter with suitable conditions reduces it by 3 per in-game hour. Recovery is gradual.
- Consequences: index 25 triggers a low-noise actionable warning; at 50 or above, movement speed and activity speed are reduced by 10%; at 75 or above, centralized Health receives 1 damage per in-game hour; at 90 or above, Health damage is 2 per in-game hour.
- All temperature-related damage must pass through the centralized Health authority.
- Design approval only. P1-B gameplay implementation, automated tests, balance validation and Godot runtime verification remain NOT STARTED / NOT VERIFIED.


## DEC-084 — General illness damage and hunger/thirst consequences (2026-12-23)
- General illness: mild causes no direct Health damage; serious causes 1 Health damage per 6 in-game hours; critical causes 1 Health damage per in-game hour.
- All illness damage is routed exclusively through centralized Health. Periodic illness damage stops when recovery begins. In critical stage, medicine alone does not immediately stop damage; illness must be brought under control.
- Hunger and thirst are independent 0–100 indices (higher is better): 60–100 normal; 40–59 warning; 20–39 activity speed −10%; 1–19 activity speed −20%; at 0, hunger causes 1 Health damage/hour and thirst 2 Health damage/hour.
- Food/water raises its corresponding index. The corresponding periodic damage stops once that index rises above zero. Hunger and thirst activity penalties stack.
- Depletion rates and per-item food/water recovery values remain open for separate decisions; no values are assumed here.
- Design approved only. Implementation, automated tests, balance validation and Godot runtime verification remain NOT STARTED / NOT VERIFIED.


## DEC-085 — Approved hunger/thirst depletion and consumable recovery (2026-12-23)
- Hunger decreases by 1 point per in-game hour; thirst decreases by 2 points per in-game hour.
- One `food` item restores 35 hunger points; one `water` item restores 40 thirst points. `water` means safe drinking water; contaminated-water illness exposure is separate.
- Both needs are capped at 100. Consumption is disallowed when the corresponding need is already 100, preventing item waste.
- Depletion follows the authoritative in-game clock, including sleep/rest progression under DEC-073.
- Design approval only. Implementation, automated tests, balance validation and Godot runtime verification remain NOT STARTED / NOT VERIFIED.

## Current implementation reconciliation — 2026-12-24

This section supersedes the historical status labels above; approved DEC values remain authoritative, and open balance values remain open.

- P1-B source implementation is integrated through `SurvivalState`: hunger/thirst, fatigue, environmental exposure, general illness, Health damage routing, recovery and snapshot validation.
- The main scene includes a deterministic configurable `WorldClimateController`; the current blockout uses a neutral static sample. A dynamic weather/time-of-day climate model is not claimed.
- Contaminated-water exposure sources, safehouse shelter/rest interactions, general medicine, and the approved need/illness effects are connected to the survival state. Zombie infection remains separately owned by P1-D; physical injuries remain separately owned by P1-C.
- Current persistence is Save schema v7, not the historical v4/v5 described in earlier sections. SaveManager and the P1 readiness contracts validate the current persisted representation and migrations.
- A previous Python project validation run returned EXIT_CODE=0 with RNG vectors, but that PASS predates the current source/test additions and is historical only. The current inventory is 198 Python unittest methods across 10 files plus RNG vectors; latest-head execution is NOT RUN. Godot/GDScript execution is not inferred from that result.
- Current provisional integration-only numeric values are catalogued in `docs/P1_PROVISIONAL_BALANCE_PROFILE.md`; they are not approved final balance and do not close the open DEC tuning items.
- **Godot-only pending:** runtime verification of clock-driven depletion/recovery, environment producer integration, illness transitions, Health routing, save/load restoration and all P1 foundation/smoke fixtures. These remain NOT RUN / NOT VERIFIED.
- Open spawn rates, dose counts and unapproved balance coefficients remain deferred; no implementation baseline should be misrepresented as a newly approved product decision.
