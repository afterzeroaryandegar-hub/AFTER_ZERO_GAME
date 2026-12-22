# P1-A — State, Persistence and Simulation Clock Contract

**Status:** DESIGN CONTRACT — source implementation pending  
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
- Persist one monotonic integer: simulation_time_usec (signed 64-bit integer, non-negative).
- It represents accumulated in-game simulation time, not Unix time, local date/time, session analytics, physics frame count or wall-clock time.
- The clock only moves forward during an authorized Running state. Pause, menus, load, restart, run-ended and shutdown do not advance it.
- A new run initializes it to zero. A valid load restores the saved value exactly.
- The offline game does not advance while the process is closed. No system-clock subtraction is permitted.
- All deadlines use absolute values on this clock (due_at_usec), not independently decremented counters. A deadline is reached when simulation_time_usec >= due_at_usec.
- Time comparisons and state transitions must be deterministic and idempotent; processing the same timestamp twice must not duplicate a completion or warning.

### 3.2 Rate and conversion boundary
- Simulation time is advanced from elapsed simulation delta, never by adding a fixed amount per rendered frame.
- The conversion between real process seconds and in-game seconds (game-time scale), the in-game day length, fixed update quantum, and maximum catch-up policy are OPEN. Do not select or hardcode values without an approved decision.
- Consequently, approved windows such as 24 in-game hours and 48 in-game hours are stored as game-time durations/deadlines, but their real-play duration cannot be calculated until the time-scale decision is closed.
- Do not silently interpret 24 in-game hours as 24 real-world hours, or as any arbitrary number of minutes.
- The authoritative clock should retain fractional elapsed time internally and serialize a stable integer microsecond value. Rounding must not cause repeated small deltas to disappear.

### 3.3 Lifecycle and pause
- SessionController is the only authority that advances or resets the clock.
- A paused/non-running session must not advance needs, injuries, infection, treatment, AI timers or warnings.
- Window focus loss, OS suspension, long frame stalls, pause availability during combat and catch-up/clamp behavior require an explicit policy before final clock integration.
- Until that policy is approved, no system may independently read engine monotonic ticks or local system time to progress gameplay.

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
- A v4 save begins its P1 clock at a defined migration baseline. Whether migration sets zero or a new-run-relative baseline must be fixed in implementation; do not derive it from real-world file age.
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
- clock scale, pause/focus-loss and catch-up policy are explicitly resolved or the implementation boundary is limited to clock accumulation without gameplay-hour conversion;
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
- v4 → v5: preserve every validated v4 field and add the P1 state containers plus `simulation_time_usec`.

For v4→v5, clock baseline is **OPEN**. The migration must not use file modification time, system time, or elapsed offline duration. A zero baseline is a possible deterministic policy but is not yet approved as the chosen migration rule. New P1 defaults must be explicit and must not invent balance values or stale IDs/deadlines.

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

P1-D must consume explicit bite events and use a shared encounter coordinator that observes all relevant pursuing/attacking threats. It must not reset an unresolved infection case when an encounter closes. The safe-state predicate and minimum safe duration remain OPEN and require a product/technical decision before final implementation; no arbitrary duration is introduced.

Updated audit disposition:
- DEC-029/030/037 authoritative wording: **RE-READ / CONFIRMED**.
- Existing zombie AI transition behavior: **SOURCE-AUDITED**.
- Encounter coordinator, bite events and safe-duration tracking: **NOT IMPLEMENTED**.
- Exact safe-state predicate/duration: **OPEN**.
