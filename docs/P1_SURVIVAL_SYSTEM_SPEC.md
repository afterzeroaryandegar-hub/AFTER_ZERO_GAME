# AFTER ZERO — P1 Survival & Injury System Specification

**Status:** P1 initiated — design-to-implementation baseline  
**Date:** 2026-12-23  
**Authority:** Approved decisions DEC-014, DEC-016–020, DEC-022–055 and the product scope/decision register. Where this document does not define a value, the value remains OPEN; this document does not silently approve new mechanics or balance.

## 1. P1 objective and exit gate

Deliver integrated, persistent, readable survival and treatment systems covering all six approved needs: hunger, thirst, sleep/fatigue, health, body temperature, and illness/infection; plus approved physical injury families, treatment, zombie-bite infection progression, medicine availability, and medical-support decisions.

P1 is complete only when:
- all six needs and injury/infection states are integrated with the simulation clock and player state;
- player-facing feedback follows the low-micromanagement principle;
- treatment, medical support, and medicine rules follow the approved decision register;
- all persistent state is validated, migrated, saved, restored, and backup-safe;
- regression tests cover transitions, edge cases, persistence, and interactions;
- executable behavior is runtime-verified when a Godot 4.8 environment becomes available.

P0 remains a separate mandatory runtime-validation gate. P1 source work may proceed, but must not be reported as runtime-verified while P0's execution environment remains blocked.

## 2. Non-negotiable experience rules

- Needs normally progress in the background. Show actionable warnings only when a meaningful decision is required; avoid constant meter-watching and repetitive interactions (DEC-016).
- Hunger/thirst remain simple needs, not manual calorie/water-quality simulations (DEC-017).
- Fatigue accumulates in the background; rest/sleep is available in a safe location, severe fatigue affects performance, and emergencies may interrupt rest (DEC-018).
- Health is an understandable overall condition, not a medical dashboard. Injuries must create meaningful consequences without repetitive treatment micromanagement (DEC-019).
- Injury severity has exactly three player-facing levels: minor, serious, critical (DEC-020).
- Injury families: wounds/bites, impact injuries, and burns. Infection is a complication, not a separate physical injury family. Do not simulate dozens of body-part conditions (DEC-022).
- Critical injury must provide a legible rescue opportunity where applicable; do not impose one universal fixed rescue timer (DEC-024).
- Zombie infection is deterministic from unresolved bite accumulation, not random. One unresolved bite is suspicious; 2–4 is active; 5+ is critical under the approved initial thresholds, subject to future balance validation (DEC-027–029, DEC-037).
- Active zombie infection has a 24 in-game-hour treatment window. Critical infection has a separate 48 in-game-hour rescue window and requires the special medicine; doctor-only treatment is insufficient at this stage (DEC-040–042).
- During active infection, either one full dose of the special anti-infection medicine treats it immediately, or a shelter doctor can treat it in 12 in-game hours. The doctor route must complete before the active window expires (DEC-032, DEC-038, DEC-041, DEC-043).
- A physical zombie-bite wound is distinct from zombie infection: its treatment requires a doctor at the shelter treatment station and takes a base 6 in-game hours (DEC-046–047).
- Ordinary physical injuries: minor/ordinary treatment base 4 in-game hours; serious injuries base 12 in-game hours, at the shelter treatment station, without requiring a doctor. Treatment of bite wounds is excluded from this route (DEC-045, DEC-048).
- Treatment continues in the background after it is started. New injuries do not cancel existing treatment. Eligible treatments begin together, without queues or a concurrency cap. Treatment station upgrades affect duration only (DEC-044, DEC-049–055).
- Treatment UX is one simple start action, a summary of number of active treatments and time to the nearest completion, and one consolidated completion notification where appropriate (DEC-051–054).

## 3. System boundaries

### 3.1 Survival needs
- Hunger and thirst: retain existing MVP values and item restoration as transitional implementation; existing depletion rates are explicitly provisional and must not be treated as approved final balance.
- Sleep/fatigue: fatigue is 0–100 (100 rested, 0 exhausted); 24 in-game hours awake depletes the range, 2 hours rest restores 20, and 8 hours of safe sleep restores 100. Unsafe sleep is prohibited; direct threats interrupt sleep. Status bands: 60–100 normal, 30–59 tired, 10–29 very tired with performance/stamina reduction, 0–9 exhausted. These are approved baseline values subject to balance validation.
- Environmental temperature uses ambient °C, not core body temperature: below 5°C is cold danger; above 30°C is heatstroke danger; 5–30°C is the non-extreme band. World/environment inputs must be deterministic. Clothing, shelter, shade, wind, rain, wetness and heat sources can modify exposure; coefficients, rates and exact consequences remain implementation design work. Do not use 35–38°C body-temperature thresholds.
- General illness: initial catalog is one contaminated-water disease. Drinking contaminated water creates a case; repeat exposure while unresolved worsens it. Severity tiers are mild/serious/critical with baseline duration targets of 12/24/48 in-game hours. Clean water, rest and general medicine support recovery. General medicine and special zombie anti-infection medicine are mutually non-interchangeable. Detailed transition/effect magnitudes remain to be specified.
- Health: one centralized Health authority receives all typed damage/healing requests from survival, injury and zombie-infection domains; it applies each event once, owns 0–100 bounds and death transition, and prevents duplicate damage application.

### 3.2 Physical injuries
Represent injuries as persistent records with a stable identifier, family, severity, treatment category/state, and only the minimum fields needed for deterministic simulation and save migration. Do not expose per-body-part medical detail.
- Wound/bite: bleeding and bite-wound consequences as approved; zombie infection is a separate linked condition.
- Impact: movement/combat impairment appropriate to severity; detailed mapping remains OPEN.
- Burn: performance/health impairment appropriate to severity; detailed mapping remains OPEN.
- Critical injury: rescue/urgent state with clear warning and condition-dependent opportunity; per-injury rescue logic requires design closure before implementation.

### 3.3 Zombie infection
Keep a dedicated unresolved-infection case with accumulated unresolved bites, stage, active/critical deadlines, and one-shot warning flags. The bite accumulation rules must follow the approved definition of an encounter and unresolved-case rules in DEC-029 and DEC-037. Do not infer infection from random rolls.

### 3.4 Treatment and shelter medical support
- Separate physical injury treatment records from zombie-infection treatment.
- Support independent background treatment timers and simultaneous eligible treatments.
- Shelter treatment station is required for physical injury treatment; a doctor is required specifically for physical zombie-bite wound treatment and for the doctor route of active infection.
- Special anti-infection medicine can treat active infection immediately and is the only approved rescue route during critical infection.
- Treatment station upgrade changes treatment time only. Exact upgrade multipliers remain OPEN.
- Medical specialist/support benefits beyond the approved treatment routes remain constrained to the decision register; do not invent autonomous medical services.

## 4. Persistence and migration requirements

- Extend the existing save payload with a new schema version; preserve compatibility with versions 1–4.
- Validate all new fields before mutating live state. Invalid primary payload must fall back to a valid backup.
- Persist need values, injury records, zombie-infection case/deadlines/warning flags, active treatment records, and any required treatment-station/medical-support state.
- Use in-game time/deadline values that remain consistent across save/load and offline pauses. Do not advance simulation merely because real-world time elapsed while the offline game is closed unless an approved decision explicitly requires it.
- Restart/new-run behavior must reset all P1 state without leaving stale treatment or warning state.
- Add migration tests for each prior schema and malformed/partial new-schema payloads.

## 5. Player-facing feedback

- Normal conditions remain quiet and compact.
- Show a warning only when a threshold requires a meaningful action; distinguish ordinary need warnings from serious/critical injury and infection deadlines.
- Do not display exact medical internals, per-injury progress bars, or separate countdowns for every wound.
- Treatment summary: count of treatments in progress, nearest completion time, and overall treatment status.
- Zombie infection: stage, actionable deadline, and one-shot warning schedule as approved.
- Warnings must be canceled or reconciled after successful treatment; save/load must not duplicate already-issued one-shot warnings.

## 6. Implementation work packages

1. **P1-A — State and simulation contracts:** define typed data records, clock/deadline contract, save schema extension, validation and migration plan.
2. **P1-B — Six needs:** implement sleep/fatigue, temperature, general illness, and integrate hunger/thirst/health without provisional values becoming final balance.
3. **P1-C — Injury model:** add injury records, three severity levels, family effects, critical rescue contract, and deterministic damage entry points.
4. **P1-D — Zombie bite/infection:** implement encounter accumulation, suspicious/active/critical transitions, 24h active and 48h critical windows, warnings, and treatment routes.
5. **P1-E — Medical support/treatment:** implement shelter treatment station, doctor requirements, background parallel treatments, upgrades affecting duration only, summaries and completion notifications.
6. **P1-F — Integration and QA:** update HUD/interactions, persistence/migrations, automated regression coverage, source audit, and Godot runtime verification when available.

## 7. Explicit open design/balance items — do not guess

- Fatigue balance tuning and detailed performance/stamina effect magnitudes; approved baseline thresholds and rest/sleep durations are specified above.
- Environmental temperature input schema, exposure/protection coefficients and exact health/performance consequences; ambient danger thresholds (<5°C cold, >30°C heatstroke) are approved.
- Detailed contaminated-water illness transition semantics, symptoms/effect magnitudes and treatment tuning; the one-disease catalog, three severity tiers and 12/24/48-hour baseline durations are approved.
- Exact mapping from injury family/severity to effects; bleeding model; critical rescue conditions and opportunity.
- Encounter boundary is now specified by DEC-029, DEC-037 and DEC-075: aggregate all participating zombies; require no pursuit/attack/direct threat for 10 continuous in-game seconds; reset the timer on renewed threat; preserve unresolved infection cases.
- Special medicine spawn algorithm and distribution guarantee details; preserve at least one real opportunity per generated city as required by DEC-033.
- Critical-stage warning schedule beyond the approved 24h/6h/1h milestones (DEC-042).
- Treatment-station upgrade duration multipliers.
- Numerical tuning of all need/injury effects and warning thresholds.

Any open item that materially changes gameplay must be resolved from existing approved decisions or presented for user approval before implementation. Do not invent a final value to make a task appear complete.

## 8. QA strategy and current limitations

- Add deterministic unit-style checks for state transitions, timers, thresholds, treatment eligibility, and warning idempotence.
- Add integration checks for shelter/doctor/medicine interactions, injury while another treatment is active, save/load round-trips, backup recovery, and migrations 1–4 to the new schema.
- Preserve the existing smoke suite and expand it; do not reduce coverage.
- Static source checks are not runtime passes. Godot parser/import, scene launch, test execution, Windows export, and target-hardware performance remain unverified until executed in Godot 4.8.


## P1-A state and clock contract

The authoritative state/persistence contract is recorded in `docs/P1_STATE_CLOCK_CONTRACT.md`. It defines the current v4 source baseline, proposed v5 schema extension, isolated migration/validation, atomic restore, one authoritative simulation clock, absolute deadlines, pause/offline invariants, and the precedence of DEC-041 over the older active-infection window in DEC-031/039. Approved policies now include: 12× normal active-play and 60× sleep/rest clock modes (DEC-068/073); focus-loss/minimize/OS-suspension (DEC-069); short-hitch/long-stall handling (DEC-070); deterministic zero clock/remainder baseline for v4→v5 (DEC-071/072); one-second fixed quantum, six-step frame cap and integer remainder (DEC-072); Pause during combat with full simulation freeze (DEC-074); and aggregate encounter closure after 10 uninterrupted in-game safe seconds (DEC-075). Domain-specific validators, enums and field ownership remain defined by P1-B through P1-E contracts. P1-A design decisions are closed; implementation, automated execution and Godot runtime verification remain NOT RUN.


## P1-B needs contract

The domain contract is recorded in `docs/P1_NEEDS_CONTRACT.md`. It preserves v4 health/hunger/thirst compatibility and assigns need-state ownership to SurvivalState. User-approved P1-B baselines now cover fatigue/sleep, ambient temperature (<5°C cold; >30°C heatstroke), one contaminated-water illness with three severity tiers, and a centralized Health authority. Detailed environment coefficients and balance tuning remain open. DEC-015's universal four-level model remains PROPOSED. P1-B implementation has not started.


## Approved global simulation-time policy — DEC-068

Normal active-play time conversion is 2 real hours = 24 in-game hours (12×). During an active sleep/rest action, the same authoritative clock temporarily uses 60× (DEC-073); 2 in-game hours of rest take about 2 real minutes and 8 in-game hours of sleep take about 8 real minutes. No separate sleep clock exists. A direct threat immediately interrupts sleep/rest and restores the normal 12× rate. Sleep cannot begin in an unsafe location. Rest restores 10 fatigue points per in-game hour, capped at 100. Sleep recovers proportionally to the fatigue deficit at sleep start over an 8 in-game-hour completion period; interruption awards only proportional recovery. Pause and closing/exiting freeze survival time; no offline progression. All P1 domains and deadlines consume the same authoritative clock. Focus-loss/OS-suspension, long-stall catch-up and v4→v5 baseline are defined by DEC-069/070/071. This is design approval only, not implementation or runtime verification.


## Approved frame-hitch and long-stall policy — DEC-070

Short frame hitches preserve elapsed time and are caught up through small fixed simulation steps; do not inject one large delta. A single frame taking more than 0.5 real seconds triggers emergency Pause. Discard the interval associated with that long stall and keep the authoritative clock at its last valid state; do not catch it up later. Never auto-resume; explicit player action from the Pause menu is required. All survival domains and deadlines advance only through the central simulation clock. DEC-072 fixes the quantum at one in-game second with at most six steps per frame. DEC-073 changes only the simulation-time conversion multiplier during sleep/rest; the fixed-step cap and long-stall behavior remain unchanged. This is design approval only; implementation and runtime verification remain NOT RUN.


## DEC-073 — Sleep/rest clock mode and fatigue recovery

Use one authoritative simulation clock. Normal active gameplay is 12×; active sleep/rest temporarily switches that clock to 60×. Every time-dependent P1 domain advances from the same clock at the active mode's rate. A direct threat interrupts sleep/rest immediately and restores 12×. Sleep is unavailable in unsafe locations. Rest recovers 10 fatigue points per in-game hour, capped at 100. Sleep recovers proportionally to the fatigue deficit at sleep start over an 8 in-game-hour completion period; interruption awards only the proportional recovery earned. The one-second fixed quantum, six-step frame cap and DEC-070 emergency-pause policy remain unchanged. Design approval only; implementation and tests NOT RUN.


## Approved encounter and pause boundaries — DEC-074/075

Pause is available even during combat and freezes all gameplay simulation, the authoritative survival clock and all deadlines; resume requires explicit player action (DEC-074). Encounter closure requires every tracked participating zombie to stop pursuing/attacking and no direct threat to remain, followed by 10 uninterrupted in-game seconds of safety; any renewed pursuit/attack/direct threat resets the timer. The encounter coordinator aggregates participating zombies; local idle state is insufficient. Encounter closure does not clear unresolved infection cases (DEC-075, DEC-037). These are approved design contracts, not implementation or test claims.


## DEC-076 — Fatigue movement penalties (approved)

Fatigue is 0–100 (100 fully rested, 0 exhausted). At 30–59, show tired status and a low-noise warning with no movement penalty. At 10–29, movement speed is reduced by 10%; at 0–9, movement speed is reduced by 20%. Do not add a separate Stamina system or bar. Existing fatigue clock, depletion and recovery rules remain unchanged. Design approval only; implementation and tests NOT RUN.

## DEC-077 — General illness stage timing (approved)

Contaminated-water exposure starts one mild general-illness case. If untreated, 12 in-game hours in mild advances it to serious; 24 in-game hours in serious advances it to critical. Critical has a 48 in-game-hour baseline response window. Expiry does not cause instant death; untreated illness then causes ongoing damage through centralized Health. Damage magnitude and treatment effects remain separate, undecided design details and must not be guessed. Repeat exposure worsens the same unresolved case rather than creating another. General-illness treatment remains separate from zombie-infection treatment. Design approval only; implementation and tests NOT RUN.


## DEC-078 — Ambient temperature exposure and protection principles

Use deterministic ambient/world temperature in °C (not core-body temperature), preserving the approved <5°C cold-danger and >30°C heat-danger thresholds. Exposure accumulates gradually with duration; brief exposure followed by prompt exit must not cause severe or immediate damage. Suitable clothing, shelter, shade and appropriate heat/cooling sources reduce exposure; wind, rain and wetness intensify it. Safe suitable conditions gradually reduce accumulated exposure. Consequences escalate from actionable low-noise warnings, to performance effects under sustained/severe exposure, and only then to advanced-stage Health damage through centralized Health. Exact accumulation/recovery rates, coefficients, thresholds, warning cadence and effect magnitudes remain open; no numerical values may be guessed. Design principles approved only; implementation and tests NOT RUN.

## DEC-079 — Environmental exposure index (approved)

The temperature model uses a hidden accumulated-exposure index from 0–100, not a separate HUD meter. A value of 25 triggers a low-noise actionable warning; 50 begins performance consequences; 75 permits Health damage only through the centralized Health authority. Suitable clothing, shelter, shade and appropriate heating/cooling reduce accumulation; wind, rain and wetness intensify it; a safe suitable environment gradually reduces accumulated exposure. This index is not body temperature; ambient world temperature remains in °C with danger thresholds below 5°C and above 30°C. Exact rates, coefficients, performance effects and damage magnitudes remain OPEN and must not be guessed.



## DEC-080 — General illness treatment (approved)

Renewed contaminated-water exposure during an unresolved case worsens the same case and pauses recovery. Clean water and rest support gradual natural recovery, not an instant cure. General medicine accelerates recovery and may be used in mild, serious and critical stages. During the critical stage, ongoing Health damage continues through the centralized Health authority until the illness is controlled. General medicine and zombie anti-infection medicine remain separate. Exact recovery rates, medicine-use parameters, effect timing and Health damage magnitudes remain OPEN; no values are guessed. Design approval only; implementation and tests NOT RUN.

## DEC-081 — General illness recovery and medicine persistence (approved)

Natural recovery from contaminated-water illness proceeds after contaminated exposure stops, supported by clean water and rest. Each severity stage has a separately defined recovery duration, but the actual durations remain OPEN. General medicine doubles the recovery rate and is not an instant cure. Renewed contaminated-water exposure pauses recovery and worsens the same unresolved case rather than creating a parallel case. Active medicine effect/duration is preserved or paused during renewed contamination rather than wasted, and recovery may continue after exposure stops. Exact stage durations and medicine-use parameters remain undecided; general medicine remains separate from zombie anti-infection treatment. Design approval only; implementation and tests NOT RUN.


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


## DEC-086 — Injury case baseline (approved, 2026-12-23)

- Each injury is an independent, uniquely identified, persistable case.
- Minimum case data: unique ID, injury family, severity, source/causing event, lifecycle status, and creation time on the authoritative simulation clock.
- Families remain limited to wound/bite, blunt trauma, and burn (DEC-022); severity remains minor, serious, or critical (DEC-020).
- Lifecycle status is active, under treatment, or recovered. Infection remains a separate complication/case and is not folded into the injury lifecycle status.
- Family-specific consequences remain aligned with DEC-023: wounds/bites may bleed and zombie bites link to a separate infection case; blunt trauma may impair movement or combat capability; burns impair relevant function.
- All Health changes route exclusively through the centralized Health authority. Damage events must be idempotent and applied no more than once.
- Injury progression, deadlines and persistence use the single authoritative simulation clock; no injury-specific clock is permitted.
- This baseline does not supersede DEC-020/022/023/024 or treatment decisions DEC-045–051.
- Bleeding rates, numeric severity effects, recovery timing/conditions and critical-injury rescue windows remain open for separate decisions.
- Design approved only. Implementation, automated tests, balance validation and Godot runtime verification remain NOT STARTED / NOT VERIFIED.


## DEC-087 — Injury severity effects and bleeding rates (approved, 2026-12-23)

- Severity effects: minor injuries have no direct performance penalty; serious injuries reduce relevant performance by 10%; critical injuries reduce relevant performance by 20%.
- Apply penalties only to functions relevant to the injury's type/location, not globally to every activity. Examples: leg injury affects movement; hand injury affects hand-dependent activities. Exact injury-to-function mappings remain implementation detail and must be explicit and consistent.
- Wound/bite bleeding per in-game hour: minor 0.25 Health, serious 1 Health, critical 2 Health. Preserve fractional accumulation across simulation steps; do not round away fractional damage.
- All bleeding damage must be submitted through the centralized Health authority and applied idempotently.
- A zombie-bite wound links to a separate infection case. Starting valid treatment for the wound stops bleeding from that injury, but does not treat, clear or suppress the linked infection.
- Independent injury cases retain independent treatment and progression. DEC-045–051 treatment eligibility, doctor/location requirements, background progression and base durations are unchanged.
- Recovery timing/conditions and critical-injury rescue windows remain open. Design approved only; implementation, automated tests, balance validation and Godot runtime verification NOT RUN.


## DEC-088 — Critical injury rescue and death condition (approved, 2026-12-23)
- A critical injury immediately creates an emergency state and a prominent, actionable warning; critical injury does not itself trigger instant death.
- No fixed or universal death timer is used. Rescue opportunity is conditional on the player's current Health and the combined active Health-damage rate: estimated time to death = current Health / total active damage rate, where a meaningful estimate is available.
- Death occurs only when centralized Health reaches zero. Injury cases do not run independent death timers; all damage remains centralized and idempotent.
- Existing wound/bite bleeding rates remain governed by DEC-087. Starting valid treatment for a wound stops bleeding from that wound, without treating or suppressing a linked zombie infection.
- Rescue actions include stopping/removing the hazard, using available medical assistance, reaching a shelter, or receiving survivor assistance. Rescue is not guaranteed.
- Blunt-trauma and burn Health-damage rates are not yet defined; therefore, a reliable time-to-death estimate for cases involving those damage sources remains unavailable until separate rates are approved.
- DEC-088 clarifies DEC-024 and does not replace existing injury treatment requirements or the centralized Health authority.
- Status: DESIGN CONFIRMED; implementation, automated tests, balancing and Godot runtime verification have not been performed. P1 remains incomplete; P0 remains OPEN / ENVIRONMENT-BLOCKED.


## P1-C–F approved design decisions — 2026-12-23


## DEC-089 — نرخ آسیب Health در جراحت ضربه‌ای و سوختگی (تأییدشده، 2026-12-23)
- جراحت ضربه‌ای جزئی: بدون آسیب دوره‌ای Health؛ جدی: ۰٫۲۵ واحد در ساعت درون‌بازی؛ بحرانی: ۱ واحد در ساعت.
- سوختگی جزئی: بدون آسیب دوره‌ای Health؛ جدی: ۰٫۵ واحد در ساعت درون‌بازی؛ بحرانی: ۱٫۵ واحد در ساعت.
- تمام آسیب‌ها فقط از مرجع مرکزی Health عبور می‌کنند؛ کسری‌ها و پیشرفت زمانی حفظ می‌شوند و رویدادها idempotent هستند.
- این نرخ‌ها با نرخ خون‌ریزی زخم/گازگرفتگی DEC-087 جمع می‌شوند؛ مرگ همچنان فقط با Health صفر رخ می‌دهد.
- وضعیت: DESIGN CONFIRMED؛ پیاده‌سازی و تست/بالانس/runtime هنوز انجام نشده‌اند.

## DEC-090 — زمان درمان جراحت‌ها (تأییدشده، 2026-12-23)
- زمان درمان جراحت جزئی: ۴ ساعت درون‌بازی؛ جدی: ۱۲ ساعت؛ بحرانی: ۲۴ ساعت.
- درمان فیزیکی زخم گازگرفتگی همچنان ۶ ساعت و منوط به حضور پزشک در محل درمانی پناهگاه است؛ درمان زخم، عفونت زامبی را درمان نمی‌کند.
- قواعد موجود محل درمان، شروع درمان معتبر، درمان پس‌زمینه‌ای و استقلال پرونده‌ها طبق DEC-045 تا DEC-051 و DEC-087 بدون تغییر باقی می‌مانند.
- با شروع درمان معتبر زخم/گازگرفتگی، خون‌ریزی همان جراحت متوقف می‌شود؛ درمان عفونت مستقل است.
- وضعیت: DESIGN CONFIRMED؛ پیاده‌سازی و تست/بالانس/runtime هنوز انجام نشده‌اند.

## DEC-091 — نگاشت محل جراحت به عملکرد (تأییدشده، 2026-12-23)
- آسیب پا: کاهش سرعت حرکت.
- آسیب دست و بازو: کاهش عملکرد استفاده از سلاح و فعالیت‌های وابسته به دست.
- آسیب تنه: کاهش حرکت و عملکردهای وابسته به تنه.
- ضرایب شدت مطابق DEC-087 هستند: جدی ۱۰٪ و بحرانی ۲۰٪؛ جزئی بدون جریمه مستقیم. جریمه فقط روی عملکرد مرتبط اعمال می‌شود و جریمه عمومی ممنوع است.
- محل/نوع دقیق‌تر آسیب درون هر ناحیه باید فقط عملکردهای واقعاً مرتبط را هدف بگیرد؛ نگاشت نباید عملکرد نامرتبط را جریمه کند.
- وضعیت: DESIGN CONFIRMED؛ پیاده‌سازی و تست/بالانس/runtime هنوز انجام نشده‌اند.

## DEC-092 — ضرایب ارتقای محل درمانی و حضور پزشک (تأییدشده، 2026-12-23)
- محل درمانی پایه از زمان درمان عادی استفاده می‌کند.
- ارتقای سطح ۱ زمان درمان را ۲۵٪ کاهش می‌دهد؛ سطح ۲ زمان درمان را ۵۰٪ کاهش می‌دهد.
- حضور پزشک برای درمان‌های پزشکی واجد شرایط، ۲۵٪ کاهش اضافه در زمان درمان اعمال می‌کند.
- ضرایب ارتقا و پزشک به‌صورت ضربی روی زمان پایه اعمال می‌شوند؛ برای نمونه سطح ۱ همراه پزشک: زمان پایه × ۰٫۷۵ × ۰٫۷۵.
- درمان فوری با داروی ضدعفونت زامبی مشمول این ضرایب نیست. شروط صلاحیت درمان، حضور پزشک و دامنه محل درمانی تغییر نمی‌کنند.
- وضعیت: DESIGN CONFIRMED؛ پیاده‌سازی و تست/بالانس/runtime هنوز انجام نشده‌اند.

## DEC-093 — معیارهای تکمیل یکپارچه‌سازی و QA برای P1-F (تأییدشده، 2026-12-23)
- تمام داده‌های authoritative نیازها، جراحت‌ها، پرونده‌های عفونت، هشدارهای پایدار/وضعیت‌های اضطراری و درمان‌های فعال باید در Save schema v5 ذخیره و بازیابی شوند؛ داده‌های مشتق‌شده فقط در صورت نیاز معماری ذخیره می‌شوند و پس از restore باید deterministic بازسازی شوند.
- مهاجرت نسخه‌های Save 1 تا 4 به v5، validation داده‌ها، backup recovery و atomic restore باید تست خودکار داشته باشند؛ مهاجرت باید امن، قطعی و بدون از دست‌دادن داده معتبر باشد.
- تمام رویدادهای آسیب، درمان، پیشرفت زمان‌مند و اعمال Health باید در برابر اجرای تکراری idempotent باشند؛ کسری‌های نرخ/زمان در مرز گام‌های شبیه‌سازی از دست نروند.
- تست خودکار باید آستانه‌ها و نرخ‌ها، زمان درمان و بهبود، توقف/ادامه در مواجهه مجدد، گازگرفتگی و جدایی درمان زخم از عفونت، تجمیع آسیب و مرگ در Health صفر، Save/Load/migration و تعامل بین تمام زیرسیستم‌های P1 را پوشش دهد.
- تست‌های رگرسیون موجود نباید حذف یا ضعیف شوند؛ تست جدید باید کنار آن‌ها افزوده شود.
- هیچ تست دستی از کاربر تا آماده‌شدن اولین نسخه قابل‌تحویل درخواست نمی‌شود؛ QA خودکار و ممیزی سورس مسئولیت تیم توسعه/دستیار است.
- هر تست اجرا‌نشده باید صریحاً NOT RUN یا BLOCKED گزارش شود؛ تست Godot runtime بدون اجرای واقعی Pass محسوب نمی‌شود.
- معیار خروج P1-F: تمام موارد بالا در سطح سورس/تست خودکار قابل بررسی باشند، نتایج تست‌ها ثبت شوند و محدودیت‌های محیط/runtime شفاف بمانند. تأیید این معیارها به‌معنای انجام پیاده‌سازی یا Pass شدن تست‌ها نیست.
- وضعیت: DESIGN/QA GATE CONFIRMED؛ اجرای پیاده‌سازی و تست‌ها هنوز باید انجام شود.



---

## Source implementation tracking — 2026-12-23

### Implemented in source (runtime status remains unverified)

- SimulationClock autoload uses integer microseconds, fixed one-in-game-second steps, 12x normal and 60x rest/sleep progression, a six-step per-frame processing cap that preserves overflow in a persisted whole-step backlog while keeping the fractional remainder below one second, explicit pause/resume, focus-loss auto-pause without auto-resume, and emergency pause/discard on frame delta greater than 500ms.
- HealthAuthority owns the canonical 0–100 Health value, accepts fractional damage/healing, rejects duplicate event IDs, deduplicates periodic damage by source/timestamp, and emits death only on the transition to zero.
- SurvivalState owns hunger/thirst, fatigue, environmental exposure and general illness. Player movement and HUD consume derived penalties/statuses; rest and sleep use the authoritative clock and encounter-start interruption.
- InjurySystem stores independent injury records and routes periodic damage through HealthAuthority. Physical bite-wound treatment stops that wound's bleeding; infection remains a separate case.
- EncounterCoordinator tracks only contributing zombies/direct threats and closes an encounter after ten continuous safe in-game seconds. New direct pursuit during the open safe-exit window emits a new threat signal and interrupts rest/sleep again.
- ZombieInfectionSystem stores one unresolved case, cumulative bite events across encounters, deterministic stage thresholds, active/critical deadlines and one-time warning flags. Critical expiry applies fatal damage through HealthAuthority; doctor treatment is cancelled immediately on critical transition.
- TreatmentSystem stores independent background treatment records, applies the approved base durations and multiplicative facility/doctor reductions, and keeps general medicine separate from zombie anti-infection medicine.
- SaveManager currently writes schema v8. The v7→v8 migration preserves the existing P2 world snapshot and initializes pending simulation backlog to zero; v1–v6 retain their ordered legacy migrations. v8 validation includes the pending whole-step backlog before live restore.

### P1-F test coverage added (not executed)

- Fixed-step clock, 12x/60x progression, fractional remainder, pause freeze and emergency stall.
- Central Health bounds, fractional values, idempotency, periodic timestamp deduplication and one-time death transition.
- Need drain/damage, fatigue, rest/sleep duration, unsafe sleep rejection and threat interruption.
- Environmental exposure rates, protection/aggravation multipliers, safe recovery and Health damage thresholds.
- General-illness stage progression, recovery durations, medicine acceleration and contamination pause/re-exposure behavior.
- Injury event identity, location-specific penalties, damage-rate aggregation and rescue ETA.
- Encounter safe-exit reset/closure, infection thresholds/deadlines, medicine clearing and treatment independence.
- Injury/doctor treatment eligibility, independent completion times and facility/doctor duration multipliers.
- Save v1–v4 migration, v5 validation, P1 round-trip persistence, fractional Health, backup recovery and cross-system bite-wound/infection behavior.

### Remaining source integration

- World climate/weather must provide deterministic ambient temperature and exposure modifiers to SurvivalState.
- Contaminated-water gameplay sources must call the illness exposure API.
- Doctor NPC/rescue and medical facility upgrade progression need world/gameplay producers.
- Medicine items need loot/pickup sources.
- Blunt-trauma and burn gameplay events need to create the corresponding InjurySystem cases.
- Bite severity/location is currently a conservative prototype default (minor / other) and remains a balance/design assumption pending explicit approval.
- The current bite event is emitted from the existing zombie close-range attack. A bite creates an independent physical wound and increments the unresolved infection case; neither case clears the other.

**Acceptance status:** design decisions are approved; source implementation is in progress; Godot runtime tests and full QA are **NOT RUN**. This section does not declare P1 complete.


---

## World integration implementation update — 2026-12-23

- Main scene now contains a configurable deterministic WorldClimateController. The current blockout baseline is 20°C with no weather modifiers; safehouse proximity supplies shelter/safe-environment protection. This wires the ambient sample contract without inventing a day/night or weather curve.
- Two one-shot contaminated-water sources call the approved illness exposure API and restore 40 thirst. Their consumed state is reconstructed from the already-persisted exposure-event IDs.
- Safehouse contains a live doctor NPC. Treatment support is discovered from the scene. Facility upgrades progress 0–2, using the existing 3-scrap upgrade action; approved duration multipliers remain unchanged. Save validation now accepts facility level 2.
- General medicine and special anti-infection medicine are available in separate searchable loot caches.
- One-shot impact and burn hazard areas emit injury events. Current scene instances use minor severity to avoid inventing unapproved severity thresholds; the event producer supports configured severity/location.
- Player controller duplicate/malformed function declarations were repaired.
- Automated P1 suite increased to 109 assertions, including scene-load, source-event idempotency and live doctor/facility checks. Suite remains NOT RUN.

### Approved physical zombie-bite injury default — DEC-094
The user explicitly approved the default physical injury generated by a basic zombie bite: severity `minor`, location `other`. This is a conservative default only; configurable event producers may specify another severity/location when supported by a distinct approved gameplay context. The physical wound remains independent from the zombie-infection case. Treating the wound does not cure or suppress infection; infection progression and deadlines remain unchanged.


### Runtime status
No Godot 4.8 execution has been performed. Parser/import, main scene, automated tests, persistence execution and export remain NOT RUN / NOT VERIFIED.


### Regression test additions — 2026-12-23
- Smoke test explicitly checks the approved physical bite default (`minor / other`) on the independent injury records.
- The v5 persistence round-trip now includes an unresolved suspicious zombie-infection case, not only survival, injury, treatment and medical-support state.
- Current source counts: P1 foundation 109 assertions; smoke suite 187 assertions. Both remain NOT RUN pending a real Godot 4.8 runtime execution.

- Follow-up refinement: infection persistence coverage now round-trips an active case and verifies its exact active-treatment deadline timestamp. Smoke suite: **188 assertions**; P1 foundation: **109 assertions**; both NOT RUN.


---

## P1-F implementation and persistence audit — 2026-12-23

The previously documented P1-A through P1-E source implementations and world producers are present in the active production branch. A further P1-F static integration audit tightened the persistence boundary:

- SaveManager now validates treatment/injury references bidirectionally before restoring live state. An active injury treatment must map to an existing injury whose status is `under_treatment`; conversely, an injury in `under_treatment` must have exactly one active treatment record. Orphaned states are rejected.
- TreatmentSystem validation rejects duplicate active treatments for the same target, preventing double progression/completion against one case.
- Regression coverage now explicitly rejects both an orphan `under_treatment` injury and duplicate active treatment records for one injury. The pre-existing orphan active-treatment check remains.
- Current authored coverage: smoke suite **190 assertions**; P1 foundation suite **109 assertions**. These counts describe authored source checks, not executed tests.
- Source files and tests were read back from GitHub and their returned blob SHAs matched the update results.

**Current acceptance status:** P1 source implementation and static integration audit are substantially advanced, but P1-F is **NOT COMPLETE** until Godot 4.8 parser/import, main-scene launch, the 190 smoke assertions, the 109 P1 assertions, runtime save/load/migration and relevant integration checks are actually executed and reviewed. No runtime pass is claimed. The current assistant environment has no Godot executable, and the active branch head has no Actions run for either push or pull-request events. P0 remains OPEN / ENVIRONMENT-BLOCKED and stays out of the active workstream until P1 is closed.


### Final P1-F source audit refinement — 2026-12-23
- Zombie-infection snapshot validation now enforces stage/bite-count consistency (suspicious=1, active=2–4, critical=5+), event-ledger sufficiency, exact 24-hour active and 48-hour critical deadline arithmetic, and required stage-entry warning flags.
- Added three P1 foundation regression assertions for a valid active-case snapshot, a tampered active deadline, and an active stage with an invalid bite count.
- Authored suite counts after this refinement: smoke **190**; P1 foundation **112**. Both remain **NOT RUN**.


## P1-F additional non-Godot validation — 2026-12-23

- Zombie infection event-ledger validation now rejects false ledger entries and ensures the current case bite count is supported by distinct recorded bite events. Historical entries from previously cleared cases may remain in the global ledger, so the current case count is constrained not to exceed, rather than equal, the total ledger size.
- Save v5 cross-reference validation now rejects injury timestamps later than the authoritative simulation time, active infection saves at/after the active deadline, and critical infection saves at/after the fatal deadline or with an expired flag.
- Regression coverage added: false bite-ledger entry, insufficient distinct bite-event history, and stale active-infection deadline in save cross-references.
- Authored test counts: Smoke **190**, P1 Foundation **115**. Both **NOT RUN**.
- Latest source head: `5f5306deae778b48a86b14d19daa3c3ebbe17454`. Runtime status remains NOT RUN / NOT VERIFIED; these source-level checks do not close P1.


## Survival snapshot and time-reference validation — 2026-12-23

- All persisted fractional Health-damage remainders (hunger, thirst, environment, illness) must be finite and in [0, 1), preventing corrupted saves from creating unbounded catch-up damage loops.
- General-illness recovery remaining time cannot exceed its current severity's approved maximum (mild 12h, serious 24h, critical 48h); a recovered illness must have a completed recovery state.
- SaveManager verifies general-illness stage and critical-start timestamps do not lie in the future relative to the authoritative simulation clock.
- Six smoke assertions added for these boundaries. Current authored source counts: Smoke **196**, P1 Foundation **115**; both **NOT RUN**.
- Latest game head: `e70bafa114a5fe5f1b84b575e24cb10687cfc18d`. Runtime acceptance remains NOT RUN / NOT VERIFIED.


## Current implementation and balance-status reconciliation — 2026-12-24

This section supersedes earlier statements in this specification that P1-A–P1-E implementation had not started. Approved DEC values remain authoritative; open balance values remain open.

- P1-A–P1-E source integration is present: authoritative fixed-step clock, centralized Health, hunger/thirst/fatigue, environmental exposure, general illness, physical injury, encounter aggregation, zombie infection, independent treatment routes and schema-v7 staged SaveManager restore.
- Current implementation-only numeric values for unapproved depletion rates, exposure coefficients, Health damage magnitudes, injury impairment/damage, and treatment durations/multipliers are explicitly catalogued in `docs/P1_PROVISIONAL_BALANCE_PROFILE.md`. They are provisional integration scaffolding, not user-approved final balance. Do not cite them as approved DEC values or release-ready tuning.
- Approved temperature thresholds (<5°C and >30°C) are now enforced continuously for fractional ambient samples; exactly 5°C and 30°C remain outside the danger bands. Exposure accumulation/protection coefficients and Health-damage magnitudes remain provisional.
- Approved fatigue/sleep baselines, illness stage/recovery durations, infection bite thresholds/windows, warning milestones and encounter safe-exit policy remain governed by the DEC register. Unapproved balance values and domain spawn/dose rates remain open.
- P1 foundation fixture currently contains 154 assertion call sites. The Python project inventory is 200 unittest methods across 10 files plus RNG vectors; latest-head Python execution is NOT RUN. Godot 4.8 parser/import, P1 foundation/smoke fixtures, save/load runtime, Windows export and performance remain NOT RUN.

**Disposition:** P1 source integration is complete for the connected sample; Godot runtime acceptance and explicit balance approval remain separate later gates.


## Current SimulationClock / SaveManager reconciliation — DEC-072 (2026-12-26)

The six-step per-rendered-frame cap is strictly a work budget. Accepted simulation elapsed time that cannot be processed in the current frame is retained in pending_simulation_usec and drained in later frames. The clock snapshot, prepared restore and rollback checkpoint preserve this backlog alongside the committed whole-second timestamp and sub-second remainder. SaveManager schema v8 persists all three clock components.

At 60×, a 0.5-second accepted frame contributes 30 in-game seconds: at most six are committed immediately and the remaining 24 are retained as pending whole-step time. A later accepted frame adds its newly converted time behind the backlog; it does not cause the existing backlog to be multiplied again. A frame exceeding 0.5 seconds is rejected before accumulation, and its invalid interval is discarded without clearing previously accepted pending time or fractional remainder.

Source changes and focused regression fixtures are present on the working branch. Godot runtime verification is pending; this documentation does not claim those tests have passed.
