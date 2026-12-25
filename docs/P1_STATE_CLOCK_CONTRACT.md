# P1-A — State, Persistence and Simulation Clock Contract

**Status:** P1-A through P1-E source integration is present; SaveManager schema v8 now persists bounded fixed-step backlog; Godot runtime acceptance remains pending. Earlier source-audit sections below are historical snapshots unless superseded by the current reconciliation at the end.  
**Date:** 2026-12-23  
**Applies to:** P1 survival needs, injuries, zombie infection, treatment and save/load  
**Authority:** P1 system specification; Technical Architecture Plan §§29–30; approved DEC-016–020, DEC-022, DEC-024, DEC-027–030, DEC-037–055. Later decisions supersede conflicting earlier decisions.

## 1. Findings from the current source

- Save schema is currently **v4** (scripts/save_manager.gd).
- The current payload stores health, hunger, thirst, player position, inventory, searched containers, pickups, zombie states, safehouse progress and objective completion.
- Player hunger/thirst currently decay from _physics_process(delta) in scripts/player_controller.gd; this is not yet a shared authoritative time service.
- There is no authoritative persisted simulation clock, injury record model, zombie-infection case, or treatment scheduler.
- SessionController currently owns only the MVP objective/reset flag. Full lifecycle orchestration is not yet implemented.
- The current v4 loader validates before applying and falls back to backup, but P1 must strengthen this into isolated normalization/migration plus complete v5 validation before mutating live state.

## 2. Ownership and dependency contract

| Domain | Authoritative responsibility |
|---|---|
| SessionController | Run lifecycle; start/stop/reset/load/save orchestration; only authority that permits simulation advancement |
| SimulationClock | Monotonic accumulated simulation time; no wall-clock reads; no gameplay rules |
| SurvivalState | Need values and their threshold/state transitions |
| InjurySystem | Physical injury records, severity and effects |
| ZombieInfectionSystem | Unresolved bite case, infection stage, deadlines and one-shot warnings |
| TreatmentSystem | Independent treatment records, eligibility, completion and summary |
| SaveManager / SaveCoordinator boundary | Build a consistent snapshot; validate/migrate isolated data; restore only after complete validation |
| HUD | Read-only presentation of state and events; never owns gameplay values |

Gameplay domains must not directly mutate each other's internal state. Cross-domain operations use explicit commands/results or a narrow coordinator. Save/load must not restore a partially validated state.

## 3. Simulation clock contract

### 3.1 Canonical representation
- Persist the committed simulation_time_usec plus the unprocessed pending_simulation_usec and sub-second simulation_step_remainder_usec as signed 64-bit non-negative integers.
- simulation_time_usec represents committed whole in-game seconds; pending_simulation_usec represents accepted whole in-game seconds awaiting fixed-step processing; simulation_step_remainder_usec represents only the fractional interval below the next whole second.
- The effective accepted clock is the sum of all three values. The pending field is always a multiple of 1,000,000; the fractional remainder is always in 0..999,999.
- These values represent in-game simulation time, not Unix time, local date/time, session analytics, physics frame count or wall-clock time.
- The clock only moves forward during an authorized Running state. Pause, menus, load, restart, run-ended and shutdown do not advance it.
- A new run initializes it to zero. A valid load restores the saved value exactly.
- The offline game does not advance while the process is closed. No system-clock subtraction is permitted.
- All deadlines use absolute values on this clock (due_at_usec), not independently decremented counters. A deadline is reached when simulation_time_usec >= due_at_usec.
- Time comparisons and state transitions must be deterministic and idempotent; processing the same timestamp twice must not duplicate a completion or warning.

### 3.2 Rate and conversion boundary
- Simulation time is advanced from elapsed simulation delta, never by adding a fixed amount per rendered frame.
- The normal active-play conversion is approved by DEC-068 (2 real hours = 24 in-game hours). DEC-072 fixes the simulation quantum at one in-game second and the per-frame catch-up cap at six steps; see §14.
- Approved in-game durations/deadlines use the authoritative simulation clock. Their normal active-play conversion follows DEC-068; pause and discarded-stall intervals do not advance them.
- Do not silently interpret 24 in-game hours as 24 real-world hours, or as any arbitrary number of minutes.
- The authoritative clock retains whole-step backlog and fractional elapsed time separately and serializes both as stable integer microsecond values. Rounding must not cause repeated small deltas to disappear.

### 3.3 Lifecycle and pause
- SessionController is the only authority that advances or resets the clock.
- A paused/non-running session must not advance needs, injuries, infection, treatment, AI timers or warnings.
- Window focus loss, minimize/restore and OS suspension follow DEC-069. Long-stall handling follows DEC-070. The fixed-step quantum and short-hitch catch-up cap are defined by DEC-072 (§14). Pause availability during combat remains an implementation/design item.
- No gameplay domain may independently read engine monotonic ticks or local system time to progress gameplay; all advancement is mediated by the central clock.

## 4. P1 save schema v5 contract

Keep all v4 top-level fields and meanings for backward compatibility. Add these top-level fields in v5:

| Field | Type | Contract |
|---|---|---|
| simulation_time_usec | integer | Non-negative authoritative simulation clock |
| p1_survival | Dictionary | New need state not already represented by legacy health, hunger, thirst |
| p1_injuries | Array of Dictionary | Physical injury records; stable IDs; no body-part simulation |
| p1_zombie_infection | Dictionary | One unresolved infection case or an explicit empty/cleared case |
| p1_treatments | Array of Dictionary | Independent active/completed treatment records required for correct restoration |
| p1_medical | Dictionary | Shelter treatment-station level and approved medical-support presence/state only |

### 4.1 Survival state
- Existing health, hunger, thirst remain canonical legacy-compatible fields; do not duplicate them in p1_survival.
- p1_survival will hold fatigue, body-temperature condition and general illness state once their data representation and gameplay rules are approved.
- Do not invent temperature units, illness catalog IDs, severity thresholds or fatigue rates in the persistence layer.
- Values must be finite and validated against the eventual approved domain schema.

### 4.2 Physical injury record
Each injury record requires:
- id: non-empty stable unique string;
- family: approved family enum (wound_bite, impact, burn);
- severity: approved player-facing enum (minor, serious, critical);
- created_at_usec: non-negative integer;
- status: approved lifecycle enum, finalized with InjurySystem;
- optional source/context fields only when required by an approved rule.

Do not store per-body-part medical conditions. A bite wound is a physical injury record; zombie infection is stored separately. Treatment timing belongs to treatment records, not duplicated mutable counters in the injury.

### 4.3 Zombie infection case
The case must preserve:
- unresolved bite count;
- stage (clear, suspicious, active, critical, with exact enum spelling fixed in implementation);
- active-stage start/deadline when applicable;
- critical-stage start/deadline when applicable;
- one-shot warning flags for each approved milestone;
- a stable case identifier or explicit empty state.

Approved thresholds: 1 unresolved bite = suspicious; 2–4 = active; 5+ = critical. A new encounter adds to the same unresolved case until that case is treated/cleared; it does not reset merely because the encounter ended (DEC-029, DEC-030, DEC-037).

**Conflict resolution:** DEC-041 supersedes the older 48-hour active window in DEC-031/039. Active window = **24 in-game hours**; warnings at start, 6 hours remaining and 1 hour remaining (DEC-041). Critical rescue window = **48 in-game hours**; warnings at start, 24 hours remaining, 6 hours remaining and 1 hour remaining (DEC-040–042). Treatment clears/cancels pending warnings. Critical infection is rescued only by the special anti-infection medicine.

### 4.4 Treatment record
Each treatment record must preserve:
- stable unique id;
- treatment target/type and target injury/case ID where applicable;
- started_at_usec and due_at_usec;
- status sufficient to prevent duplicate completion;
- only those eligibility/medical facts that cannot be safely re-derived from the restored world.

Treatment timers are independent and may run concurrently. New injury does not cancel an existing treatment. No queue or concurrency cap is introduced. Treatment station upgrades modify duration only. Exact upgrade multipliers remain OPEN.

### 4.5 Validation and restore atomicity
- Validate the root type, exact supported schema version, required fields, primitive types, finite numeric values, allowed enum values, non-negative timestamps, unique stable IDs, referential integrity and all existing v4 fields.
- Reject NaN/infinity, negative deadlines, impossible stage/deadline combinations, duplicate IDs, missing treatment targets and malformed arrays.
- Normalize and migrate into a temporary in-memory v5 dictionary. Do not mutate player, world or autoload state while migration/validation is in progress.
- If the primary payload cannot be parsed, migrated and fully validated, try the backup through the same pipeline.
- Only after a complete normalized v5 payload is valid may restoration begin. If restoration fails, do not report load success or leave a partially active run.
- Preserve current atomic temp-write/backup rotation behavior; v5 must not weaken it.

## 5. Migration contract

- v1, v2, v3 and v4 remain supported.
- Each source version has an explicit ordered migration path to v5; do not infer a version from missing fields.
- v1→v2→v3→v4 legacy semantics remain intact, then v4→v5 adds deterministic P1 defaults.
- Legacy health, hunger, thirst, position, inventory, container, pickup, zombie, safehouse and objective state must be preserved exactly within existing validation/clamping rules.
- New-run defaults for fatigue, temperature, general illness, injuries, infection, treatments and medical state must be explicit, valid, and free of stale IDs/deadlines. Exact gameplay defaults that affect balance must be approved before implementation.
- Under DEC-071/072, a v4 save begins with `simulation_time_usec = 0` and `simulation_step_remainder_usec = 0`; never derive either from real-world file age.
- Add tests for every source version, malformed payloads, duplicate IDs, invalid references, primary corruption with valid backup, invalid primary and backup, round-trip, restart reset and migration idempotence.

## 6. Required invariants

1. Simulation time never decreases within a run.
2. Pause/offline time never changes gameplay state.
3. All gameplay deadlines share the same authoritative clock.
4. Every warning/completion is emitted at most once.
5. A successfully treated infection has no pending infection deadline or future warning.
6. Physical bite-wound treatment and zombie-infection treatment remain separate.
7. Multiple eligible physical treatments progress independently and concurrently.
8. Save validation completes before any live state mutation.
9. A valid v1–v4 save remains loadable after the v5 migration is implemented.
10. No open balance value is silently converted into a final constant.

## 7. P1-A exit criteria

P1-A design contract is ready for implementation when:
- clock scale, pause/focus-loss, fixed-step quantum and bounded catch-up policy are explicitly resolved;
- v5 field definitions and per-domain validators are finalized alongside the domain state contracts;
- v1–v4 migration defaults are documented;
- restore atomicity and test cases are specified.

Current status: **CONTRACT DRAFTED / IMPLEMENTATION NOT STARTED / GODOT RUNTIME NOT VERIFIED**.



## 8. Source audit addendum — legacy migration and lifecycle (2026-12-23)

This section records only behavior observed in the current production branch. It does not convert prototype behavior into an approved final gameplay policy.

### 8.1 Existing v1–v4 save behavior

The current `SaveManager` accepts versions 1, 2, 3 and 4 (current `SAVE_VERSION = 4`). Its validator checks the legacy player fields and position for every version. For versions 2–4 it additionally requires a valid inventory snapshot, searched-container dictionary, safehouse level and objective-completion boolean. Version 3 additionally requires collected-pickup state. Version 4 additionally requires zombie state records.

| Source version | Fields validated beyond player core | Restore behavior observed |
|---|---|---|
| v1 | None | Clear inventory; objective false; containers and pickups unsearched/uncollected; safehouse progress reset to zero |
| v2 | Inventory, searched containers, safehouse level, objective flag | Restore inventory/objective/container states; pickups reset false; zombie state is not restored |
| v3 | v2 fields plus collected pickups | Restore inventory/objective/containers/pickups; zombie state is not restored |
| v4 | v3 fields plus zombie health/death records | Restore all above plus matching persistent zombie states |

Current implementation detail: `safehouse_level` and `objective_completed` validation is performed for every version >=2, not only v4. The v1–v4 compatibility path is conditional restoration, not a sequence of isolated migration functions. The current loader mutates player core fields before deferred world restoration; this does not meet the stronger all-or-nothing v5 restore contract.

### 8.2 Required explicit v5 migration mapping

Implementation must use ordered, testable migration steps rather than relying on the current nested version conditionals:

- v1 → v2: add only the established v2 fields using deterministic legacy defaults; preserve player core values and position.
- v2 → v3: add collected-pickup state with every known pickup defaulting to uncollected; preserve v2 state.
- v3 → v4: add zombie-state container with no fabricated zombie damage/death; preserve v3 state.
- v4 → v5: preserve every validated v4 field and add the P1 state containers plus `simulation_time_usec` and `simulation_step_remainder_usec`.

For v4→v5, initialize `simulation_time_usec = 0` and `simulation_step_remainder_usec = 0` under DEC-071/072. Do not use file modification time, system time, elapsed offline duration, or any wall-clock source. New P1 defaults must be explicit and must not invent balance values or stale IDs/deadlines.

Migration tests must verify preservation at each edge (v1→2, v2→3, v3→4, v4→5), plus direct end-to-end migration of every supported source version to normalized v5, idempotent normalization, invalid-primary/valid-backup fallback, and no live-state mutation on failure.

### 8.3 Existing pause/lifecycle behavior observed

- `SessionController` currently stores `objective_completed`, completes the supply-run objective, exposes objective text, and resets the objective/inventory. It does not currently own run lifecycle, save/load orchestration, or a simulation clock.
- `PauseMenu` sets its own process mode to `PROCESS_MODE_ALWAYS`, toggles `SceneTree.paused`, and provides resume, save, restart and quit actions.
- `project.godot` autoloads `InventoryManager`, `SessionController` and `SaveManager`; no `SimulationClock` autoload exists in the inspected configuration.
- The observed pause implementation is a current prototype mechanism only. It does not establish a final policy for window focus loss, OS suspension, long frame stalls, catch-up, or whether pausing is allowed during combat.
- Player hunger/thirst decay currently consumes physics `delta` in `PlayerController._physics_process`. This remains a local prototype update path, not an authoritative shared clock.

### 8.4 Encounter-boundary audit status

The decision register requires bite accumulation to remain within one unresolved case until treatment/clearance, with encounter boundaries governed by DEC-029/030/037. The current source files inspected in this pass do not yet establish a verified encounter-end transition suitable for the infection system. Do not infer a safe-interval duration or clear/reset the case on a timer until the authoritative decision text and relevant zombie AI implementation are located and reconciled.

### 8.5 Audit disposition

- Legacy field mapping: **SOURCE-AUDITED**.
- Explicit migration functions and v5 defaults: **NOT IMPLEMENTED**.
- Session lifecycle/clock ownership: **CONTRACT ONLY; SOURCE NOT IMPLEMENTED**.
- Pause toggle: **SOURCE OBSERVED; final focus/suspension policy OPEN**.
- Encounter-end transition: **NOT YET SOURCE-VERIFIED**.
- Runtime/parser/migration tests: **NOT RUN — P0 ENVIRONMENT BLOCKER**.


### 8.6 Zombie AI and encounter-boundary source audit

The authoritative decision text was re-read in `STUDIO_MEMORY/DECISION_LOG.md`:
- DEC-029: an encounter begins with a direct zombie attack; it remains active while zombies pursue/attack and the player has not left danger; it ends only after the player has escaped pursuit/attack and remained safe briefly. The exact technical safe-state criterion and duration are OPEN.
- DEC-030: initial per-encounter bite thresholds are 1 suspicious, 2–4 active, 5+ critical; these are approved starting values subject to gameplay balance validation.
- DEC-037: new bites continue accumulating in the same unresolved infection case until treatment/clearance, even across different encounters/days. Ending an encounter does not clear an unresolved infection case.

The current `scripts/zombie_controller.gd` has only local `idle`, `pursue`, `attack` and `dead` states. It switches to `idle` immediately when target distance exceeds `detection_range`, and attacks on a local cooldown. It has no encounter identifier, encounter coordinator, bite event, aggregate multi-zombie threat state, or safe-duration timer. Therefore its local AI state cannot alone implement DEC-029: a single zombie becoming idle is not proof that the player is globally safe, and the current detection-range boundary is not the approved encounter-end condition.

P1-D must consume explicit bite events and use a shared encounter coordinator that observes all relevant pursuing/attacking threats. It must not reset an unresolved infection case when an encounter closes. DEC-075 now closes the safe-state predicate and duration: all tracked encounter members must stop pursuing/attacking, no direct threat may remain, and the conditions must persist continuously for 10 in-game seconds on the authoritative clock. Any renewed pursuit/attack or direct threat resets the timer. The encounter coordinator must aggregate all contributing zombies; local idle/detection-range state is insufficient. Closing the encounter never clears an unresolved infection case (DEC-037).

Updated audit disposition:
- DEC-029/030/037 authoritative wording: **RE-READ / CONFIRMED**.
- Existing zombie AI transition behavior: **SOURCE-AUDITED**.
- Encounter coordinator, bite events and safe-duration tracking: **NOT IMPLEMENTED**.
- Exact safe-state predicate/duration: **RESOLVED BY DEC-075 — 10 continuous in-game seconds with all tracked encounter members non-pursuing/non-attacking and no direct threat; timer resets on renewed threat**.


## 9. P1-A domain validation matrix — structural contract

This matrix closes validation responsibilities without inventing gameplay rates, thresholds, or treatment balance. It is the required validation boundary for the future v5 normalizer. Exact enum spellings and any additional domain fields must be frozen by the owning system before implementation; validators must reject unknown values rather than silently coerce them.

### 9.1 Root and legacy payload

| Area | Required validation | Failure behavior |
|---|---|---|
| Root | JSON parses to Dictionary; exact integer `version` in {1,2,3,4,5} | Reject candidate |
| Player core | health/hunger/thirst numeric, finite, within existing accepted bounds; position exactly three finite numeric coordinates | Reject candidate |
| v2+ inventory | InventoryManager snapshot validator passes | Reject candidate |
| v2+ searched containers | Dictionary; non-empty string IDs; Boolean values | Reject candidate |
| v3+ pickups | Dictionary; non-empty string IDs; Boolean values | Reject candidate |
| v4+ zombies | Dictionary; non-empty IDs; each record has integer health in accepted range and Boolean is_dead | Reject candidate |
| v2+ safehouse/objective | safehouse_level integer in existing range; objective_completed Boolean | Reject candidate |
| v5 required fields | Every v5 top-level field exists and has exact declared container/primitive type | Reject candidate |

### 9.2 Canonical time

- `simulation_time_usec` must be an integer representable by signed 64-bit storage and >= 0.\n- `simulation_step_remainder_usec` must be an exact integer in `0..999999`; reject missing, fractional, negative or out-of-range values in v5.\n- The effective accumulated simulation time is `simulation_time_usec + simulation_step_remainder_usec`; the remainder is sub-quantum time not yet committed as a complete one-second step.
- Every timestamp/deadline must be an integer >= 0 and must not exceed the representable signed 64-bit maximum.
- A record timestamp cannot be later than the snapshot's `simulation_time_usec`, except a future `due_at_usec` deadline by definition.
- Deadline subtraction must not be used as persisted state; compute remaining time from absolute timestamps with overflow-safe comparisons.
- No validator may derive or repair timestamps from wall-clock values.

### 9.3 Domain containers

| Container | Structural requirements | Cross-record invariants |
|---|---|---|
| `p1_survival` | Dictionary; only approved keys; every present value finite and typed according to its eventual domain definition | Must not duplicate legacy health/hunger/thirst; unknown keys rejected |
| `p1_injuries` | Array of Dictionaries; each has non-empty unique `id`, approved `family`, approved `severity`, non-negative `created_at_usec`, approved `status` | No duplicate IDs; no body-part keys; timestamps not after snapshot time |
| `p1_zombie_infection` | Dictionary with explicit empty/cleared or active-case representation; non-empty unique case ID when a case exists; non-negative unresolved bite count; approved stage | Bite count and stage must agree (0=clear, 1=suspicious, 2–4=active, 5+=critical); active/critical timestamps and deadlines must agree with stage; warning flags Boolean and one-shot |
| `p1_treatments` | Array of Dictionaries; unique non-empty treatment IDs; target/type, target ID, start/deadline timestamps, approved status | Target must exist in the correct injury/infection/medical domain; start <= due; no duplicate active treatment for the same target/type unless an approved rule explicitly permits it; concurrent distinct eligible treatments remain valid |
| `p1_medical` | Dictionary; treatment-station level typed and within approved range; medical-support state uses approved representation | No fabricated specialist state; only persist facts needed to restore approved medical support |

The infection stage/count relation is a deterministic consistency invariant from DEC-027–030/037, not a balance guess. The exact meaning of count zero is an explicit empty/cleared case, never a live case with a stale deadline.

### 9.4 Warning and treatment idempotence

- Warning milestone flags are persisted per infection stage/case and may transition only false→true.
- When treatment clears an infection case, active/critical deadlines and pending warning flags are cleared or made unreachable as part of the same state transition.
- A completed treatment must not complete or emit its completion event twice after save/load.
- An active treatment must have exactly one valid target reference and a deadline not earlier than its start.
- Restoring the same normalized snapshot repeatedly must not duplicate records, warnings, or completion events.

### 9.5 Normalization and mutation boundary

1. Parse primary payload into an isolated Variant.
2. Validate its exact source version and legacy fields.
3. Apply pure ordered migration functions to a temporary Dictionary (v1→2→3→4→5).
4. Validate the complete normalized v5 structure and all cross-references.
5. If any step fails, discard the temporary candidate and run the same pipeline against backup.
6. Only a fully validated v5 candidate may be handed to the restore coordinator.
7. Restore coordinator stages/validates all target references before committing live mutations; if any required target cannot be resolved, fail the load without reporting success.
8. No partial fallback to defaults is allowed for malformed v5 records. Defaults are applied only by explicit migration functions for older schemas.

### 9.6 Deliberately unresolved (not blockers for structural validator code)

The validator can be implemented without deciding:
- fatigue/temperature/general-illness numeric domains and balance values, provided the fields remain absent until their owner schema is approved;
- injury effect magnitudes and critical rescue rules;
- encounter safe-state predicate/duration;
- long-stall/frame-hitch catch-up policy, provided clock accumulation remains independent of gameplay-hour conversion;
- v4 migration clock baseline;
- station upgrade multipliers and treatment balance.

These are blockers for their respective gameplay implementations, not permission to insert guessed values into v5. Until their owner contracts are approved, the v5 normalizer must accept only the explicitly defined structural subset and must not fabricate the unresolved fields.

**P1-A validation disposition:** structural invariants and the global clock advancement policies are specified by DEC-068 through DEC-073; final domain enums/defaults remain owned by P1-B through P1-E. Clock implementation may proceed against these approved contracts, but must not invent unresolved domain values.


## 10. Approved simulation time scale — DEC-068 (2026-12-23)

The user approved the following global simulation-time policy:

- Normal active-play conversion: **2 real hours = 24 in-game hours**, equivalent to a 12× simulation rate (12 in-game seconds per real second) while the session is actively running.
- The survival simulation clock advances only during active gameplay. A game pause or closing/exiting the game freezes survival time; no offline wall-clock progression is applied.
- Sleep and rest advance the same authoritative in-game clock in an explicit 60× activity mode under DEC-073. Normal active gameplay remains 12×. This is a temporary rate on the single central clock, not a second clock.
- All P1 needs, environmental exposure, illness, injury, zombie-infection deadlines and treatment durations must consume the same authoritative simulation clock and express durations in in-game time.

This decision's original open items were subsequently resolved by DEC-069 (focus loss/OS suspension), DEC-071 (v4→v5 clock baseline), and DEC-073 (sleep/rest mode and rate).

**Disposition:** design policy approved; clock implementation and runtime verification remain NOT RUN. Combat pause availability is resolved by DEC-074; Pause freezes all gameplay simulation and deadlines, including during combat.


## 11. Approved focus-loss and OS-suspension policy — DEC-069 (2026-12-23)

The user approved the following lifecycle behavior:

- On window focus loss (including Alt+Tab or switching to another application), the game immediately auto-pauses.
- Minimizing the game window immediately auto-pauses it as well.
- Regaining focus or restoring the window never auto-resumes gameplay. The game remains paused and displays the Pause menu; an explicit player action is required to resume.
- During operating-system process suspension or computer sleep, elapsed wall-clock time is discarded. On return, the game remains paused and requires explicit player resumption.
- No survival needs, environmental exposure, illness, injuries, zombie infection, treatment, or simulation deadlines progress during any of these intervals.
- This is consistent with DEC-068: simulation time advances only during actively running gameplay; pause and offline time do not advance survival time.

**Implementation notes:** This is a design contract, not an implementation claim. The runtime must reliably detect focus loss, window minimization, and resume after OS suspension; avoid double-pausing or accidental auto-resume; and route all transitions through the authoritative session/pause lifecycle. Add automated regression coverage for focus loss, minimize/restore, suspend/resume, and proof that simulation time and domain deadlines remain unchanged while paused. Godot runtime verification remains NOT RUN.

**P1-A design decisions are closed:** DEC-074 permits Pause during combat and freezes the entire simulation; DEC-075 defines the aggregate encounter safe-state and 10 in-game-second continuous timer. DEC-070 through DEC-073 resolve stall handling, migration baseline, fixed-step behavior and sleep/rest clock mode. Implementation and automated/runtime verification remain NOT RUN.


## 12. Approved short-hitch and long-stall policy — DEC-070 (2026-12-23)

The user approved the following frame-hitch policy:

- Short frame hitches preserve elapsed time and are caught up through small fixed simulation steps; never inject one large delta into survival or deadline systems.
- If a single frame takes more than **0.5 real seconds**, immediately enter an emergency Pause state.
- Discard the elapsed interval associated with that long stall. The authoritative simulation clock remains at its last valid state; do not catch up the discarded interval.
- Do not auto-resume after the emergency pause. The player must explicitly resume from the Pause menu.
- Needs, environmental exposure, illness, injury, zombie infection, treatment and all deadlines advance only through the authoritative central simulation clock.
- DEC-072 subsequently fixed the quantum at one in-game second and the per-frame cap at six steps; see §14.

**Implementation and QA requirements:** distinguish short hitches from a frame exceeding 0.5 seconds; ensure the discarded interval cannot leak into a later delta; preserve deterministic clock accumulation; trigger emergency Pause exactly once; require explicit resume; and add automated tests for below/equal/above-threshold behavior, repeated hitches, bounded catch-up, clock monotonicity, and no deadline advancement during the discarded interval. This is a design contract only. Code implementation, automated execution and Godot runtime verification remain NOT RUN.


## 13. DEC-071 — v4→v5 simulation clock migration baseline (approved)

For every schema-v4 Save migrated to schema v5:
- Set `simulation_time_usec` to exactly `0`.
- Do not derive elapsed time from file modification time, system time, offline duration, or any wall-clock source.
- Preserve existing legacy player and world data, apart from explicit schema transformations required by the migration.
- Initialize new P1 domain containers with valid, explicit defaults. Do not fabricate deadlines, treatment records, infection cases, or synthetic identifiers.
- After migration, advance the authoritative simulation clock only according to DEC-068, DEC-069, and DEC-070.

**Required implementation/QA coverage:** migrate representative v4 saves with varied file timestamps and prove the resulting clock is always zero; prove old player/world fields are preserved; validate all new P1 defaults; prove no synthetic deadline, treatment, infection, or ID is introduced; and prove migration output is deterministic and independent of OS time. This is a design contract only. Code implementation, automated execution, and Godot runtime verification remain NOT RUN.


## 14. DEC-072 — fixed simulation quantum and bounded catch-up (approved; persistence clarification)

- The survival simulation consumes elapsed simulation time in fixed quanta of exactly **1 in-game second**.
- With DEC-068's 12× active-play conversion, each quantum corresponds to approximately **83.333333 milliseconds of real active-play time**.
- Process no more than **6 simulation quanta per rendered frame**. A frame duration of exactly **0.5 real seconds** is allowed. The six-step limit is a processing budget, not permission to discard accepted elapsed time.
- Accepted elapsed simulation time is split into three integer fields: simulation_time_usec (committed whole seconds), pending_simulation_usec (accepted whole seconds awaiting processing), and simulation_step_remainder_usec (fractional time below one second). The effective accepted clock is their sum.
- pending_simulation_usec must be a non-negative integer multiple of 1,000,000. simulation_step_remainder_usec must be a non-negative integer in 0..999999. The pending backlog is processed FIFO on later rendered frames, still subject to the six-step cap. New accepted elapsed time is added behind the existing backlog; no accepted whole-step time may be dropped.
- The current mode rate is applied only to each newly accepted frame delta: 12× during normal active gameplay and 60× during active sleep/rest. Backlog already expressed in simulation microseconds is not multiplied again when drained.
- If a single rendered frame takes **more than 0.5 real seconds**, DEC-070 emergency Pause applies. Discard only the elapsed interval associated with that rejected frame. Preserve previously accepted pending whole steps and fractional remainder; do not clear or re-scale them.
- This quantum applies only to authoritative survival-clock consumers and their deadlines. It does not alter Godot's physics tick rate, rendering rate, or player movement cadence.
- Save schema **v8** persists all three fields. A v7→v8 migration preserves the existing P2 world snapshot exactly and initializes pending_simulation_usec to 0; v1–v6 continue through their existing ordered migrations before the v8 extension. No file timestamp, system clock, offline duration or other wall-clock source may contribute.
- **Required validation:** reject missing, non-integer, negative or non-whole-step pending backlog values; reject malformed fractional remainder rather than clamp or repair it. Legacy v1–v7 migration must be deterministic and idempotent.
- **Required automated coverage:** below/equal/above 0.5-second frame boundaries; 1-second quantum boundaries; six-step maximum; 60× backlog accumulation and multi-frame draining; fractional deltas; snapshot/restore and save/load preservation of pending and fractional time; v7 world-snapshot preservation; malformed v8 rejection; and long-stall isolation without losing previously accepted time.
- Design approval is recorded here. Source implementation is present; automated and Godot runtime verification remain pending.


## 15. DEC-073 — sleep/rest acceleration and fatigue recovery (approved)

- Normal active gameplay uses DEC-068's 12× rate. During an active sleep or rest action, the same authoritative simulation clock temporarily uses a 60× rate. No separate sleep clock is permitted.
- At 60×, 2 in-game hours of rest take approximately 2 real minutes; 8 in-game hours of sleep take approximately 8 real minutes.
- Every time-dependent survival domain and deadline consumes this same clock at the current mode's rate during sleep/rest: needs, environmental exposure, illness, injury, zombie infection, treatment and threat timers. No domain may introduce its own clock or multiplier.
- The fixed one-second in-game quantum, six-step per-frame cap, persisted integer remainder, and DEC-070 stall handling remain unchanged. Pause, focus loss, minimization and OS suspension stop time under DEC-068/069. A direct threat immediately interrupts sleep/rest and returns the clock to 12× normal active-play mode.
- Rest restores 10 fatigue points per in-game hour, capped at 100 (20 points over 2 in-game hours).
- Sleep recovery is proportional to the fatigue deficit at sleep start: (100 - fatigue_at_sleep_start) * elapsed_sleep_usec / (8 in-game hours in usec), capped at 100. Completing 8 in-game hours of safe sleep reaches 100; interruption grants only the proportional recovery earned before interruption.
- Sleep cannot begin in an unsafe location. Interruption uses the authoritative direct-threat event; this decision does not define a new threat predicate.
- Required automated coverage: normal 12× vs sleep/rest 60×; 2h-rest/8h-sleep elapsed real-time equivalents; every clock consumer advances from the same clock; interruption and return to 12×; unsafe-start rejection; proportional interrupted-sleep recovery; rest recovery rate/cap; fixed-step cap and stall behavior remain invariant under 60×; pause/focus/OS-suspend freeze.
- Design approval only. Implementation, automated execution and Godot runtime verification remain NOT RUN.


## 16. DEC-074 — Pause during combat (approved)

- Pause is available at all times, including during active combat/encounter and direct zombie attack.
- Pause freezes the entire gameplay simulation: player and zombie simulation, gameplay-relevant animation/state progression, the authoritative survival clock, and every domain deadline/timer. No attack, damage, bite, infection progression, treatment progress or other simulation event advances while paused.
- Resume requires explicit player action; automatic resume is prohibited. Focus loss, minimization and OS suspension remain governed by DEC-069.
- Required automated coverage: pause during pursuit, attack wind-up, active attack, and bite resolution; assert no player/zombie state, damage, bite count, infection/treatment deadline, simulation clock or remainder advances while paused; assert explicit resume only; verify focus-loss/minimize/suspend interactions.
- Design approval only. Implementation, automated execution and Godot runtime verification remain NOT RUN.

## 17. DEC-075 — encounter safe-close criterion (approved)

- Encounter closes only when every zombie tracked as a member/contributor to that encounter has stopped pursuing and attacking the player and no direct threat/attack is active.
- Start a continuous 10 in-game-second safe timer on the authoritative simulation clock only after all safe conditions are simultaneously true.
- Any tracked member resuming pursuit/attack, or any direct attack/threat becoming active, resets the timer to zero. A local idle state or leaving one zombie's detection range cannot establish global safety.
- Close only after the complete 10-second interval elapses without interruption. A subsequent direct zombie attack starts a new encounter.
- The coordinator tracks all zombies contributing pursuit/attack to the encounter; unrelated non-engaged zombies are not automatically members.
- Encounter closure never clears an unresolved infection case. New bites continue to accumulate under DEC-037.
- Required automated coverage: multi-zombie aggregation; one zombie idle while another pursues; no timer start while any member attacks/pursues; exact 10-second boundary; reset on renewed pursuit/attack/direct threat; close only after uninterrupted duration; new encounter after closure; unresolved infection case persistence and continued bite accumulation.
- Design approval only. Implementation, automated execution, balance validation and Godot runtime verification remain NOT RUN.


## 15. Implementation progress — first source milestone (2026-12-23)

- Added the fixed-step SimulationClock autoload with approved 12x/60x rates, one-second simulation quantum, six-step frame cap, pause freeze, focus-loss auto-pause/no-auto-resume and >500ms emergency pause behavior.
- Added HealthAuthority as the centralized bounded Health owner with fractional damage/healing and event-ID idempotency. Player combat damage and need-depletion damage now route through it.
- Player hunger/thirst progression now consumes authoritative one-second simulation steps and uses approved DEC-085 drain rates plus DEC-084 zero-need Health damage. Safe water restores 40 points.
- Added automated source-level runtime checks for clock rates/remainder/pause/stall and Health idempotency/fractional values; Godot execution remains NOT RUN until the configured CI workflow executes successfully.
- Still outstanding: complete SimulationClock/session lifecycle integration, focus/minimize edge validation, full v1–v4→v5 migration and atomic restore, SurvivalState, injury, infection/encounter, treatment, and P1-wide integration/regression suite.

## Current implementation reconciliation — 2026-12-24

This section supersedes the historical implementation-status statements above; the earlier v5 schema text remains the original design contract, not the current schema version.

- Current implementation uses Save schema **v7**. SaveManager exposes explicit migration entry points for v1–v6 to v7; the current P0/P1 readiness test checks this contract.
- Save persistence includes the authoritative simulation clock/remainder, SurvivalState, injuries, infection case/event IDs, active treatments and medical-support state. Current save integrity uses a canonical integrity envelope and primary/backup recovery path.
- Restore is staged: participant candidates are prepared and validated before commit; a generation-scoped coordinator controls commit/rollback and leaves the clock disabled on failed rollback. P1 restore participants expose prepare/commit/validation APIs.
- The authoritative clock and player activation are gated by world/session and P2 startup readiness. P2 runtime readiness is part of the coordinator rollback checkpoint.
- SimulationClock now also treats `NOTIFICATION_APPLICATION_PAUSED` as a fail-closed pause alongside application/window focus loss. Focus-in and application-resumed notifications do not re-enable simulation; explicit player Resume remains required. Matching Godot fixture assertions and Python source-contract guards are authored, not executed.
- The current implementation is source-integrated and covered by Python source-contract checks plus authored Godot fixtures. These checks do not prove GDScript parsing, runtime lifecycle behavior, disk durability or migration behavior in Godot.
- The old statements in §§4, 9–17 and the first implementation milestone that describe schema v5, incomplete participants, or P1 systems as not started are historical checkpoints. They must not be used as current implementation status.
- **Godot-only pending:** Godot 4.8 import/parser; main-scene startup and restore; P1 foundation and smoke fixtures; runtime Save/Load and v1–v7 migrations; failure-injection/rollback; Windows x86_64 export and clean launch; performance/stability. All remain NOT RUN / NOT VERIFIED.


## Current implementation reconciliation — 2026-12-24

This section supersedes the historical source-status statements in Sections 8–9 and earlier dated audits; approved decision text remains authoritative.

- P1-A foundation: authoritative fixed-step `SimulationClock`, centralized `HealthAuthority`, SaveManager schema v7, canonical integrity envelope, v1–v7 migration path, prepare/commit restore participants, and coordinator-owned staged restore/rollback are integrated in source.
- P1-B: `SurvivalState` owns hunger/thirst/fatigue, deterministic environmental exposure, general illness progression/recovery and snapshot validation. The main scene supplies a deterministic neutral `WorldClimateController` sample; dynamic weather simulation is not claimed.
- P1-C: `InjurySystem` owns typed injury records, deduplication, movement/weapon modifiers, periodic Health effects and prepared restore.
- P1-D: `EncounterCoordinator` tracks aggregate pursuit/attack threats and the approved 10-second safe-exit window; `ZombieInfectionSystem` owns one unresolved bite case, thresholds, deadlines, warning flags and treatment deduplication.
- P1-E: `TreatmentSystem` and safehouse/doctor integration provide independent injury and infection treatments plus general-illness recovery/medicine separation.
- SaveManager validates P1 cross-references, prepares every participant before commit, captures a prior checkpoint, commits while the clock/world are gated and rolls back in reverse order on failure. P2 world snapshot is carried in the same v7 save artifact.
- Current engine-independent validation contains 200 Python unittest methods across 10 test files plus the P2 RNG golden-vector verifier. These are authored test counts, not execution evidence for the current head. The last recorded Termux PASS predates the latest added tests and is historical.
- Eight Godot SceneTree fixtures are wired in the unified Godot runner, including smoke, P1 foundation, RNG, macro, chunk/world, event queue, world-time presentation and save integrity. They remain NOT RUN on the current head. GDScript parser/import, runtime, Windows export and target-device performance are not certified.

**Current disposition:** P1-A–P1-E source implementation is integrated; Python validation of the latest head and all Godot runtime acceptance remain pending. Do not infer gameplay correctness from source review alone.


## 17. DEC-072 persistence clarification — Save schema v8

The implementation reconciliation for DEC-072 adds pending_simulation_usec as a first-class clock field. It is required in v8 payloads, must be an exact non-negative integer divisible by 1,000,000, and is included in SimulationClock snapshot/restore and SaveManager's prepared restore and rollback checkpoint. The fractional remainder remains strictly below one second.

Migration is ordered: v1–v6 pass through the established v7 migration; v7 saves preserve their existing p2_world_snapshot unchanged; every v1–v7 source then receives pending_simulation_usec = 0 and version 8. Existing v6 and v7 integrity envelopes remain readable. A malformed v8 pending field is rejected before live-state mutation.

A long-stall frame is rejected before its delta is accumulated. It therefore cannot erase already accepted backlog or the previously accumulated fractional remainder. The six-step limit bounds work per frame while preserving all accepted simulation time for later frames.
