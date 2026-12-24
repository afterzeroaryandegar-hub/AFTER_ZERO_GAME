# AFTER ZERO — Build Status

**Authoritative status:** 2026-12-24  
**Active branch:** `work/p2-b-catalog-integration`  
**Current code/test source baseline:** `2fbf09eaf58c64d8d2a89b21ef88f5ffb9803171`  
  
**Engine baseline:** Godot 4.8; Compatibility renderer selected as the initial validation baseline, not benchmark-approved.

## Current project state

- **P0:** project/configuration and source-level readiness checks completed; Godot import/runtime and Windows export remain unverified.
- **P1:** survival, needs, injury, infection, treatment and staged persistence source integration is present; runtime acceptance remains pending.
- **P2-A through P2-G:** source integration is present, including persistence, versioned authored macro catalog, six district families, deterministic district content, chunk streaming/materialization, distant event infrastructure, time presentation and initial scale policies. Runtime and engine acceptance remain pending.
- **P3–P8:** later production phases; not represented as implemented by this status record.

## Python pre-Godot validation

The unified runner `python tools/validation/run_project_python_validation.py` previously returned exit code **0** on 2026-12-24, and the P2 RNG golden vector previously passed with SHA-256 `c98ab19b114a027cb7a4f265d85945b0a276c17b8a132a0a3a28a49ee0a2e983`. That execution predates the latest source/test additions and is historical evidence only.

The current source inventory contains **200 Python unittest methods across 10 test files**, plus the separate P2 RNG golden-vector verifier. This is a source inventory count, NOT a latest-head execution result. The latest suite has **NOT RUN** after the geometry, version-negotiation and manifest-v2 changes. Do not claim a fresh PASS until the unified runner is executed against the current code/test baseline.

## Remaining Godot-only acceptance

1. Godot 4.8 project import and parser validation.
2. Execute the eight-fixture combined P1/P2 Godot runner, including smoke, foundation, RNG, macro, chunk, event queue, time presentation and save-integrity tests.
3. Verify actual GDScript/Python parity, including RNG, catalog generation, geometry and streaming contracts.
4. Verify SceneTree startup, chunk activation/unload, navigation/collision, save/load, migrations, rollback, corruption recovery and storage durability.
5. Export the Windows build and verify clean launch and core gameplay.
6. Measure frame time, memory, streaming behavior and stability on the target hardware. No performance pass or target-device benchmark is claimed.

These are unverified acceptance gates, not established failures. The user has deferred personal/manual playtesting until the complete deliverable is ready.

## Historical status records

The dated entries below preserve the project's development history. Their old milestone labels, branch names, test counts and environment/automation observations are historical snapshots and are superseded wherever they conflict with the authoritative status above. Do not use them as the current project status.

---

## Implemented in source

- Godot project configuration and main scene entry point.
- Minimal 3D ground plane with collision.
- Primitive player placeholder with collision.
- Camera configured for an isometric-style orthographic view.
- Camera-relative WASD and arrow-key movement.
- Low-cost initial lighting with real-time shadows disabled.
- Generated Godot/editor/export folders excluded from Git.

## Not yet verified

- Project import and parse in Godot 4.8.
- Scene launch and player movement on the user's Windows laptop.
- Exported Windows build.
- Renderer suitability and visual quality.
- 40 FPS floor / 50 FPS preferred target.
- Memory use, frame-time distribution, stutter and stability.

No successful local run or performance benchmark is claimed by this document. The next verification must happen in the installed Godot 4.8 editor on the target laptop.


## Automated validation pipeline

- Added GitHub Actions workflow: `.github/workflows/godot-smoke-test.yml`.
- Intended checks: install Godot 4.8 headless, import/parse the project, then launch the main scene headlessly.
- Workflow file has been committed and read back exactly.
- Workflow execution status: **PENDING / no run result returned yet**. Do not treat this as a passing test.
- This automated pipeline does not replace final testing on the target Windows laptop or release QA.


## First gameplay-loop source milestone

- Added a separate low-cost zombie placeholder scene.
- Added a lightweight idle / pursue / attack state loop using direct distance checks (no navigation mesh or pathfinding yet).
- Added a player health value and damage receiver.
- Added a minimal HUD health label.
- Integrated one zombie into the main test scene.
- Zombie detection, pursuit, attack cadence, player damage and HUD behavior are **NOT YET RUNTIME-VERIFIED**.
- No death/respawn loop, zombie animation, patrol, obstacle navigation, inventory, scavenging or survival meters are implemented in this slice.


## CI execution finding — 2026-12-22

GitHub accepted and activated the workflow, but the observed runs terminated before any job step started. The job records report `runner_id: 0`, empty step lists, and the log-download endpoint returns no job log. This indicates a runner/provisioning or account-level Actions execution problem; it is **not evidence of a Godot project parse/runtime failure**. The workflow triggers were narrowed to relevant pull-request file changes plus manual dispatch to avoid duplicate push/PR runs. Until a runner starts and executes the steps, automated project validation remains **BLOCKED / NOT RUN**.


## First survival and scavenging source milestone

- Added hunger and thirst values with provisional passive depletion rates.
- Added an E-key interaction that collects the nearest resource pickup within a short radius.
- Added one food pickup and one water pickup; each restores its corresponding survival stat.
- Expanded the HUD to show health, hunger and thirst.
- These rates and interaction distances are prototype tuning values, not approved final balance.
- Resource collection, stat depletion and HUD updates remain **NOT RUNTIME-VERIFIED**. No successful Godot smoke test has yet been recorded.


## Source-level consistency review

A repository-side static consistency pass was completed against the committed files (without executing Godot). It confirmed that the main scene is configured, all referenced `res://` source paths exist in the retrieved project set, scene `load_steps` counts match their external/subresource declarations plus the scene resource, the scavenging input/group names agree, and the CI workflow points to the official Godot 4.8 builds release. These checks are **source consistency checks only**; they do not replace Godot parsing, scene instantiation or runtime tests.

The current execution environment does not contain a Godot binary and cannot reach GitHub releases directly. GitHub Actions attempts are failing before a runner is assigned (`runner_id: 0`, no steps/logs). Runtime verification remains blocked and is not claimed as passed.


## Safehouse and persistent save source milestone

- Added a simple three-sided safehouse shelter with collision on its walls and an open entrance.
- Added safehouse interaction through the existing E key; safehouse interaction takes priority over nearby resource pickup interaction.
- Added a versioned JSON save manager as an autoload.
- Save payload currently contains health, hunger, thirst and player world position.
- Save writes use a temporary file, rotate the previous save to a backup, and restore the backup if finalization fails; loading falls back to the backup if the primary file cannot be parsed.
- Player state is restored automatically at startup when a valid compatible save exists.
- HUD displays contextual interaction/save feedback.
- Save format version is currently 1; migration tooling and multi-slot saves are not implemented.
- All of these behaviors remain **NOT RUNTIME-VERIFIED**. Source consistency checks are not a substitute for executing Godot.


## Latest repository consistency pass

The safehouse/save milestone was checked against the committed source files. Scene resource counts match declarations; all referenced source resource paths resolve within the retrieved project files; the SaveManager autoload points to an existing script; the safehouse group and E-key interaction are connected; the save/load fields agree; the safehouse has collision shapes on its three walls; and the HUD reads the player's interaction feedback. These are static repository checks only. The environment has no installed Godot executable, and the latest GitHub Actions job again ended before runner assignment (runner_id 0, no steps). Runtime validation remains blocked.


## Survival consequence and death-loop source milestone

- Hunger or thirst reaching zero now starts a periodic health-damage timer; the initial prototype tuning is 5 health every 5 seconds while either meter remains empty.
- Health reaching zero enters a terminal death state, stops player control, and displays a restart instruction.
- Pressing R reloads the main scene for a fresh run.
- Zombie pursuit/attack stops when the target's health reaches zero.
- Saving a dead player is rejected.
- These rules are provisional prototype tuning and remain NOT RUNTIME-VERIFIED.

## Automated gameplay smoke-test suite

- Added `tests/smoke_test.gd` for headless scene instantiation, required actor/object presence, group registration, save/load round-trip, backup rotation, corrupt-primary fallback, dead-save rejection, and starvation damage.
- Updated GitHub Actions to run the test script after project import and headless scene launch; changes under `tests/**` now trigger the workflow.
- The test script preserves existing local primary, temporary and backup saves before testing and restores them afterward; if it cannot safely preserve or restore any artifact, it aborts rather than overwriting it.
- The suite has been committed but has NOT RUN yet. GitHub Actions runner provisioning remains the execution blocker. No automated test is marked Passed until actual Godot output is available.


## Isometric neighborhood blockout milestone

- Added `scenes/neighborhood_blockout.tscn` as a first environment pass and instanced it into the main gameplay scene.
- The blockout contains three low-cost building masses with roof slabs and static collision, a road strip, two sidewalk strips, and three simple low-poly trees.
- The blockout is deliberately made from built-in primitive meshes/materials; it is not final art, does not include interiors, doors, windows, detailed props, navigation, or polished collision for vegetation.
- This expands the gameplay camera's visible space beyond an empty test plane while keeping the approved elevated oblique/isometric third-person presentation.
- This is source implementation only. Godot scene import/parse, runtime collision behavior, camera framing, visual quality, and performance remain NOT VERIFIED until the queued Godot Actions run executes successfully.

## Neighborhood readability pass — 2026-12-22

- Added dark inset-style window glazing and distinct door panels to the three existing building masses.
- Added a simple shop awning to distinguish the storefront from residential buildings.
- Added two low-poly street lamps as silhouette and scale landmarks along the road.
- Reused shared primitive meshes/materials to keep draw-resource variety controlled; this remains a blockout/detail pass, not final environment art.
- Static source check: the neighborhood scene declares 22 subresources and `load_steps=23`, matching the scene resource count. This check does not prove Godot parsing or visual correctness.
- GitHub Actions execution is currently unavailable because the repository/account Actions quota has been exhausted (user-reported). CI is therefore **BLOCKED / NOT RUN**; no workflow rerun is attempted. Godot import, runtime collision, camera framing, exported Windows build, and target-device performance remain **NOT VERIFIED**.

## Zombie silhouette readability pass — 2026-12-22

- Replaced the single capsule visual with a lightweight primitive humanoid silhouette: separate torso, head, arms, legs, and small eye accents.
- Added distinct muted shirt, skin, trouser, and eye materials to improve enemy readability from the elevated isometric camera.
- Kept the existing CharacterBody3D root, AI script, and collision capsule unchanged; movement and combat logic were not modified.
- Static source check: scene resource declarations and `load_steps` were counted; all referenced subresource identifiers resolve within the scene text.
- This is an unanimated placeholder mesh assembly, not final character art. Animation, visual proportions in-engine, collision fit, and runtime rendering remain **NOT VERIFIED**.
- GitHub Actions remains **BLOCKED / NOT RUN** due to the user-reported exhausted quota; no CI rerun was attempted.


## Player survivor silhouette source milestone — 2026-12-22

- Replaced the single capsule-shaped player visual with a lightweight assembled survivor silhouette: torso, head, separate arms and legs, and a compact backpack.
- Kept the existing `Player/BodyMesh` MeshInstance3D path because `scripts/player_controller.gd` rotates this node to face movement direction.
- Preserved the existing Player CharacterBody3D, PlayerCollision capsule, Camera3D, controller script, camera placement, and gameplay logic.
- Used low-segment primitive meshes and simple rough materials to keep the visual change compatible with the low-end performance budget.
- Scene static checks passed: `load_steps=19` matches 6 external resources + 12 subresources + scene; all 12 SubResource references resolve; expected BodyMesh, PlayerCollision, Camera3D, head, limbs, and backpack nodes are present.
- Scene was fetched again after commit and exact content readback matched.
- Godot editor import, scene parse, runtime appearance, animation, and performance remain **NOT VERIFIED**. GitHub Actions remains unused due the exhausted quota; no manual user testing requested or performed.


## Neighborhood environmental storytelling pass — 2026-12-22

- Added a low-poly abandoned vehicle to the roadside using shared primitive meshes and muted rough materials: body, cabin, side glazing and four tires.
- Added two restrained road-center marking segments and a small roadside debris cluster to break up the clean blockout surfaces.
- No scripts, player movement, zombie behavior, pickups, save logic, or existing collision shapes were changed. The car and debris are visual props only; physical vehicle collision is not implemented.
- Static source checks passed: `load_steps=34` matches 33 subresources plus the scene; every referenced `SubResource` identifier resolves; the file was fetched after commit and exact readback matched.
- This remains low-poly blockout art. Godot import/parse, camera composition, visual quality, prop scale, and performance are **NOT VERIFIED** in runtime. CI remains blocked by the previously reported Actions quota; no workflow run was attempted.


## Expanded headless gameplay smoke coverage — 2026-12-22

- Expanded `tests/smoke_test.gd` to exercise the zombie's pursue/attack state transitions and damage application against the player.
- Added integration checks for safehouse interaction and save feedback, plus food and water pickup restoration of hunger/thirst.
- Retained the existing save/load round-trip, backup rotation, corrupt-primary fallback, dead-save rejection, and starvation-damage checks.
- The suite preserves pre-existing primary, temporary and backup save files before execution and restores them afterward; inability to preserve or restore them safely aborts the run.
- Static review confirms the new test references the existing scene nodes, script methods, and player properties. This is a source-level review only; the expanded suite has **NOT RUN** because GitHub Actions quota remains exhausted and no local Godot execution has been performed by the assistant.
- Next test gate: run Godot 4.8 headless import, main-scene launch, then `res://tests/smoke_test.gd`; do not mark any check passed until its actual output is captured.

## Player defense / baseline combat source milestone — 2026-12-22

- Added a Space-key melee attack with a 2.0-unit reach, a forward-facing arc check, 35 damage, and a 0.8-second cooldown. The attack selects the nearest eligible zombie; it cannot hit targets behind the player.
- Added baseline zombie health (70) and a terminal defeated state. At zero health the zombie stops processing, loses collision participation, and is hidden rather than freed, keeping references stable for save/test and future encounter logic.
- Expanded automated smoke coverage for hit damage, non-lethal damage, cooldown enforcement, defeating the zombie, terminal state/visibility, and directional rejection.
- These are MVP prototype combat values and remain subject to balance review. No animation, weapon inventory, hit effects, knockback, or ranged combat is included.
- Static source review only; Godot parsing, runtime combat behavior, and performance remain **NOT VERIFIED**. GitHub Actions quota remains exhausted, so CI was not run.


## Combat threat-feedback HUD source milestone — 2026-12-22

- Extended the HUD to display the nearest living zombie's current and maximum health, update the value as damage is applied, and report when all registered zombies are defeated.
- Expanded the headless smoke-test source to check initial threat display, health refresh after a melee hit, and the cleared-threat state after defeating the zombie.
- This is source implementation and test-authoring only. The Godot parser, HUD runtime updates, combat integration, and performance remain **NOT VERIFIED**.
- GitHub Actions remains intentionally unused while the account quota is exhausted. No manual user testing is requested before the complete MVP build is ready.


## Incoming combat damage feedback — 2026-12-22

- Player damage handling now records the exact applied damage in the HUD interaction message (for example, `DAMAGE TAKEN: 10`); applied damage is clamped to remaining health before the message is generated.
- The smoke test now verifies both the configured health reduction from a zombie attack and the corresponding player-facing damage message.
- Source-level change only. Godot parsing, runtime display, and automated smoke execution remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while quota is exhausted; no manual user testing is requested before the complete MVP build.


## Melee hit-reaction source milestone — 2026-12-22

- Added a short configurable stagger window and horizontal knockback response when a zombie survives a melee hit. During the reaction window, the zombie briefly pauses pursuit/attack and is displaced away from the player; normal AI resumes afterward.
- Lethal hits still enter the existing terminal defeated state without starting a stagger reaction.
- Expanded smoke-test source coverage to assert that a non-lethal melee hit activates the stagger timer.
- This is source implementation and static review only. Godot parsing, collision response, runtime feel, and performance remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while quota is exhausted.


## Player guard / damage mitigation source milestone — 2026-12-22

- Added a hold-to-guard defensive action on Left/Right Shift. While guarding, blockable incoming damage is reduced by 50% using integer floor rounding, with a minimum of 1 applied damage for any positive hit; the HUD interaction message reports `BLOCKED: N` with the damage actually applied.
- Guarding is input-driven and does not add a stamina system or invulnerability; even very small positive hits retain minimum chip damage.
- Expanded smoke-test source coverage for the mitigation amount and block feedback message.
- Source-level implementation only. Godot parsing, input behavior, runtime damage handling, and smoke execution remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while quota is exhausted.

## Guard control HUD prompt — 2026-12-22

- Updated the gameplay HUD instruction line to include `SHIFT: GUARD`, matching the player controller's existing `block` input action.
- This is a discoverability/documentation-in-UI change only; guard mechanics and input bindings were not modified.
- Static read-back confirms the scene text contains the new prompt. Godot parse/runtime and actual Shift input behavior remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while quota is exhausted.

## Active guard-state HUD feedback — 2026-12-22

- The HUD now displays `GUARDING` while the player's guard input state is active, while retaining contextual combat feedback alongside it when present.
- Expanded `tests/smoke_test.gd` source coverage to check that the HUD displays the active guard state.
- This is source implementation and test-authoring only. Godot parse/runtime and the smoke suite remain **NOT RUN / NOT VERIFIED**. The check currently sets the guard state directly; physical keyboard input remains unverified. GitHub Actions remains unused while quota is exhausted.



## Scavenging interaction integration coverage — 2026-12-22

- Extended `tests/smoke_test.gd` to exercise the player's actual nearest-pickup interaction path (`_try_interact`) for both food and water rather than calling each pickup's `collect` method directly.
- The source-level checks now verify the matching survival stat is restored, the player receives `RESOURCE COLLECTED` feedback, and the consumed pickup leaves the active scene after the deferred free.
- This closes a gap in test authoring: the earlier checks verified the pickup callback in isolation but did not verify player-to-pickup interaction routing.
- The tests remain **NOT RUN / NOT VERIFIED**. No Godot parser, runtime, or smoke-test execution is claimed. GitHub Actions remains unused while quota is exhausted; user manual testing remains deferred until the complete approved MVP build is ready.


## Scavenging interaction boundary and priority coverage — 2026-12-22

- Expanded `tests/smoke_test.gd` to cover the interaction boundaries around resource pickup selection: an out-of-range food pickup remains uncollected and reports `NOTHING IN REACH`; a safehouse within range takes priority over a nearby resource and performs its save action; and, when food and water are both in range, the nearest food pickup is selected while the water pickup remains available.
- Existing interaction-path checks for food and water restoration, contextual feedback, and deferred removal are retained.
- Test source commit: `cc1361e21a7edbff899d292e3dd42a05d3267059`.
- Static review confirms the test uses the existing safehouse interaction contract (`SAFEHOUSE  •  GAME SAVED`) and player interaction selection rules. This is source-level review only; Godot parsing, runtime execution, and the smoke suite remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while the account quota is exhausted. User manual testing remains deferred until the complete approved MVP is implemented and an integrated deliverable build is ready.


## Core gameplay input-binding coverage — 2026-12-22

- Extended `tests/smoke_test.gd` with source-level checks that the runtime-configured InputMap contains the expected physical key bindings: Shift for guard, Space for melee attack, and E for interaction.
- The helper checks actual `InputEventKey.physical_keycode` entries registered by the player controller; it does not simulate a physical keyboard press or prove in-game input behavior.
- Test source commit: `588943faff294e13e55a778f2af28359affb6403`.
- Godot parse/runtime and the smoke suite remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while the account quota is exhausted; manual user testing remains deferred until the complete approved MVP build is ready.


## Scavenging rejection and failure feedback — 2026-12-22

- Hardened pickup collection: `collect(player)` now returns a boolean, rejects invalid players, dead players, and unsupported resource stat types, and only queues the pickup for deletion after a valid hunger/thirst restoration request.
- Player interaction now reports `CANNOT COLLECT RESOURCE` when a nearby pickup rejects collection instead of falsely reporting success.
- Smoke coverage added for dead-player rejection and unsupported resource types, asserting that the pickup remains available and no success is reported.
- Source commits: pickup `37cb4edea54007f3c97d1b7ed0379620dad0b8ef`, player controller `53be4033d68eb5659264b9eddda370ff6f76cc4f`, smoke test `852ad751e770a4641ecbcd64970b26a7e8510530`.
- This is source-level implementation and review only. Godot parsing/runtime and smoke execution remain **NOT RUN / NOT VERIFIED**; GitHub Actions remains unused while quota is exhausted. User manual testing remains deferred until the complete approved MVP build is ready.


## Guard scope correction — 2026-12-22

- Source review found that the shared player damage receiver applied the 50% guard multiplier to every damage source, including periodic starvation damage. This incorrectly allowed holding Guard to mitigate hunger/thirst consequences.
- Updated `take_damage(amount, blockable = true)` so only blockable damage is reduced; the survival depletion path explicitly marks starvation damage as non-blockable.
- Expanded `tests/smoke_test.gd` to keep Guard active during a starvation tick and assert the full 5 damage is applied. Existing combat guard coverage still checks that a 10-point blockable hit is reduced to 5.
- Player controller commit: `0d9439f32f9802426c01f75a6f5612d3bbcb6938`; smoke-test commit: `744ec5e5ff1ddaca7bc6bcc29def215b91de2af6`.
- Source review and test-authoring only. Godot parse/runtime and smoke execution remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while quota is exhausted; no manual user testing requested before the integrated MVP build.


## Guard feedback accuracy correction — 2026-12-22

- Follow-up source review found a feedback inconsistency after the prior guard-scope fix: non-blockable starvation damage was correctly applied at full value while Guard was held, but the HUD message still labeled it as `BLOCKED`.
- Updated the damage feedback branch so `BLOCKED: N` is shown only when the incoming damage is actually blockable and Guard is active. Non-blockable survival damage reports `DAMAGE TAKEN: N`.
- Added a smoke-test assertion for the starvation tick while Guard is active: full health loss remains 5 and the message must be `DAMAGE TAKEN: 5`.
- Player controller commit: `f5353b6ced11767bc8a7d8be7a40fac7b8073467`; smoke-test commit: `9663a925c716d71881bc2c74a4ecb9e269796c07`.
- Source-level change and review only. Godot parse/runtime and smoke execution remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while quota is exhausted; no manual user testing requested before the integrated MVP build.


## Guard minimum chip-damage correction — 2026-12-22

- Source review found that integer floor rounding could turn a positive 1-point blockable hit into zero damage while Guard was held, creating unintended full immunity to very small hits.
- Guard mitigation now preserves a minimum of 1 applied damage for every positive blockable hit; the existing 10-to-5 mitigation behavior remains unchanged. Zero or negative incoming values are not increased.
- Expanded `tests/smoke_test.gd` to assert that a 1-point hit during Guard reduces health by 1 and reports `BLOCKED: 1`.
- This is source-level implementation and test-authoring only. Godot parse/runtime and smoke execution remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while the account quota is exhausted; user manual testing remains deferred until the integrated MVP build is ready.


## Combat damage-input hardening — 2026-12-23

- Source review found that the zombie damage receiver clamped negative damage to zero but still entered the non-lethal hit-reaction path. Zero-damage calls could also trigger an unnecessary stagger/knockback response.
- Updated the receiver to ignore zero and negative damage before changing health or hit-reaction state; positive damage behavior is unchanged.
- Expanded the combat smoke-test source to assert that zero damage neither reduces health nor triggers/extends stagger, and negative damage cannot heal the zombie or trigger/extend stagger.
- This is source-level review and test authoring only. Godot parsing, runtime combat behavior and smoke execution remain **NOT RUN / NOT VERIFIED**. GitHub Actions remains unused while the account quota is exhausted; user testing remains deferred until the complete integrated MVP build is ready.


## Player damage feedback boundary — 2026-12-23

- Follow-up review found that a zero/negative damage call while Guard was active could still emit the misleading HUD message `BLOCKED: 0`, despite no damage being applied.
- Guard feedback is now emitted only for positive blockable incoming damage. Zero/negative calls leave health and the prior interaction message unchanged.
- Smoke-test source now covers zero and negative damage on both player and zombie receivers: no healing, no health loss, no false block message, and no zombie stagger side effect.
- Source-level checks only; Godot parsing, runtime behavior and smoke execution remain **NOT RUN / NOT VERIFIED**. CI remains unused while the account Actions quota is exhausted. No user manual test is requested before the integrated MVP build.


## Combat, defense and input consistency pass — 2026-12-23

- Completed a focused source review of melee targeting, attack reach/arc, cooldown, zombie damage/death/stagger, Guard mitigation and player-facing damage feedback.
- Hardened runtime input setup: the key-binding helper now checks for an existing physical-key binding before adding it, so repeated controller initialization cannot accumulate duplicate movement, interaction, attack or Guard bindings.
- Expanded regression-test source coverage for idempotent Guard/attack/interaction bindings, out-of-range melee targets, and targets outside the forward attack arc. Existing front-hit, behind-target rejection, cooldown, lethal/non-lethal damage, Guard mitigation and non-blockable survival-damage coverage remains in place.
- No new combat feature or balance value was introduced; the pass closes input-map duplication and explicit edge-case coverage within the approved simple combat/defense scope.


## Survival system completion pass — 2026-12-23

- Health integrity: incoming damage now clamps the current health value to the approved 0–100 range before applying damage; an already depleted health state transitions directly to the existing death state.
- Hunger and thirst: retained independent continuous decay rates and added source-level regression assertions for both configured rates.
- Depletion consequences: retained the shared non-blockable periodic damage rule when either need reaches zero; added checks for the delay before damage, timer reset after a tick, one shared tick when both needs are depleted, and cancellation/reset after recovery.
- Recovery and scavenging: `restore_stat` now returns whether a real positive restoration occurred, rejects dead players, unsupported stats, zero/negative amounts, and full stats, and clamps successful recovery to 100. A pickup is only consumed when it actually restores a need, preventing food/water waste at full capacity.
- HUD: added explicit survival state feedback (`HUNGRY`, `THIRSTY`, `STARVING`, `DEHYDRATED`, or `SURVIVAL STABLE`) alongside the numeric meters.
- Added regression-test source coverage for no-op pickup preservation, independent decay, bounded recovery, invalid restoration rejection, depletion timing, simultaneous depletion behavior, recovery before the damage tick, and HUD warning/recovery feedback.
- This closes the four Stage 5 source work packages (health, need decay, depletion consequences, and recovery/HUD integration) within the approved MVP scope. Godot parser/runtime and smoke execution remain unverified; this record describes source implementation and review only.


## Integrated MVP production closure pass — stages 5–10 — 2026-12-23

### Stage 5 — Survival (four work packages)
- Health integrity and death state; independent hunger/thirst decay; shared non-blockable depletion damage; bounded recovery and survival HUD warnings.
- Food/water pickups are only consumed when they produce a real stat increase.
- Source implementation and regression assertions recorded in the preceding Survival completion pass.

### Stage 6 — Exploration and loot (four work packages)
- Added stable-ID searchable containers for food, water and scrap to the authored neighborhood.
- Added a validated, stack-limited inventory with explicit add/remove/snapshot/restore APIs.
- Added inventory consumption controls for food and water; full survival meters do not consume items.
- Added inventory counts and contextual loot feedback to the HUD; searched containers hide and disable collision.

### Stage 7 — Shelter and progression (three work packages)
- Added a one-step safehouse upgrade requiring three scrap.
- Added a visible barricade state after the upgrade; the upgrade is capped and cannot be purchased repeatedly.
- Persisted the shelter level and consumed upgrade material in the versioned save state.

### Stage 8 — Objective and gameplay loop (three work packages)
- Added the bounded MVP supply-run objective: obtain at least one food and one water item, then return to the safehouse.
- The objective only completes through safehouse interaction; completion is surfaced in the HUD and stops further run simulation.
- Restart from the terminal state clears the run save and resets inventory/objective state.

### Stage 9 — UI and player experience (three work packages)
- Expanded the HUD with survival warnings, inventory quantities and objective state.
- Added Escape pause/resume, manual save, restart, quit and master-volume control.
- Added visible key prompts for searching, consuming resources, shelter upgrade and pause.

### Stage 10 — Integration and Windows delivery preparation (four work packages)
- Upgraded persistence to schema version 4 for inventory, searched-container state, consumed pickups, zombie health/death state, safehouse progression and objective completion; schema versions 1, 2 and 3 remain readable.
- Added validation for inventory keys/stack bounds, container/pickup state types, zombie health/death state, shelter level and objective state before applying a save.
- Added a Windows Desktop x86_64 export preset and a reproducible Windows batch build helper.
- Added release gates and build provenance instructions. **No Windows executable has been exported in this environment**; the Godot 4.8 editor/export templates and a Windows runtime are required to finish the binary release gate.

### Verification boundary
- Source changes and smoke-test coverage are committed. The Godot executable is not installed in the assistant execution environment; GitHub Actions is still not used because the account quota was previously exhausted.
- Godot parser/import, runtime integration, smoke execution, Windows export, and target-device performance remain NOT RUN / NOT VERIFIED. No exported build or runtime success is claimed.
- The MVP scope remains bounded: no full city generation, deep community simulation, generational succession, multiplayer, or large-scale horde systems were added.


### Final source consistency review — 2026-12-23

- Re-fetched all modified gameplay scripts, main/safehouse/container/pickup/zombie scenes, project configuration, smoke-test source, export preset, build helper and release documents from the production branch.
- Static scene checks passed: all six reviewed scenes have matching `load_steps` counts, all referenced SubResource IDs resolve, and every main-scene external resource path resolves to a tracked project file.
- Configuration checks passed for all three autoloads, schema-v4 persistence hooks, searchable-container and pickup state, zombie restore state, shelter visual state, objective loop, pause UI, and Windows export preset/build helper.
- `tests/smoke_test.gd` now contains 153 source assertions, including inventory capacity, loot, consumption, shelter progression, objective completion, pause/resume, save migrations v1–v3, and world-state restoration. These assertions are authored but have **NOT RUN**.
- Godot 4.8 executable is not present in the assistant execution environment. No Actions workflow was started. Runtime/parser, Windows export and performance remain **NOT VERIFIED**.

## Stage closure and remaining Godot validation gate — 2026-12-23

- Management Stage 2 (current-state audit) is complete; evidence is recorded in `docs/CURRENT_STATE_AUDIT.md`.
- Management Stage 3 (technical architecture and technology plan) is **DESIGN COMPLETE**. The approved baseline is Godot 4.8 with Compatibility / GL Compatibility as the initial validation renderer. The complete decisions and rationale are in `docs/TECHNICAL_ARCHITECTURE_PLAN.md` and `docs/STAGE_3_EXIT_REVIEW.md`.
- Production stages 4–10 are source-complete within the approved MVP scope. This is not a claim that the MVP is a tested or deliverable binary.
- The only remaining technical gate is actual Godot 4.8 validation: import/parser, main-scene launch, 205 smoke assertions, save/load and migrations, Windows x86_64 export, clean launch, and exported-build performance/stability on the minimum target.
- **Godot validation: NOT RUN / NOT VERIFIED.** The current record does not claim a passing workflow, exported executable, or 40–50 FPS performance result.


## Final-product delivery policy — 2026-12-23

The user has directed that their first personal test occur only after the final complete AFTER ZERO game is ready. The MVP described above is an internal foundation milestone, not the user's handoff target. Passing Godot validation does not close the project; it permits continued production toward the full approved product vision. No intermediate manual test is to be requested from the user. See `docs/FINAL_PRODUCT_ROADMAP.md` for the production workstreams and final release gate.

The current Godot 4.8 validation state remains **NOT RUN / NOT VERIFIED**. No EXE, runtime pass, or performance result is claimed.


## P0 execution environment audit — 2026-12-23

- A fresh environment audit is recorded in `docs/P0_EXECUTION_ENVIRONMENT_AUDIT.md`.
- No Godot 4.8 executable exists in the assistant container; the official release download attempt failed because DNS could not resolve `github.com`.
- The latest 20 GitHub Actions runs (61–80) all concluded failure. The latest job completed before runner assignment (`runner_id: 0`, no steps); its job log is unavailable (404). The precise cause is **unknown** from available evidence; quota exhaustion is not asserted as verified.
- The current integration does not expose a workflow-dispatch action. No dispatch or rerun was performed.
- Import/parser, runtime launch, all 205 smoke assertions, runtime persistence/migrations, Windows export, clean launch, and target-device performance remain **NOT RUN / NOT VERIFIED**. P0 source readiness is complete; its Godot runtime gate remains pending laptop validation.


## Source-level verification correction — 2026-12-23

- A direct count of `_check(...)` call sites in `tests/smoke_test.gd` found **153** assertion calls (one helper declaration is separate); no built-in `assert(...)` calls are present. Previous references to 154 were off by one and have been corrected in active documentation.
- Six scene files passed static consistency checks for declared `load_steps`, tracked external resource paths, and SubResource ID references. This is not a Godot import or runtime pass.
- Details and the explicit verification boundary are recorded in `docs/P0_EXECUTION_ENVIRONMENT_AUDIT.md`.


## GitHub Actions diagnostic retry — 2026-12-23

- One rerun of the latest failed job was accepted by GitHub, then failed again before any observable workflow step executed. Attempt 2 job ID: `158078963744`; steps endpoint returned an empty array.
- The blocker remains upstream of Godot project validation; exact runner/account cause is unknown. No additional reruns are planned until execution conditions change.


## P1 initiation — 2026-12-23

P1 is now active as the next production workstream. Its approved scope and implementation boundaries are recorded in `docs/P1_SURVIVAL_SYSTEM_SPEC.md`. No P1 gameplay implementation or runtime behavior is claimed complete yet. The initial P1 work package is state/simulation contracts and save-schema planning; unresolved balance/design values remain explicitly open. P0 Godot runtime validation remains blocked and separate.


## P1-A state and clock contract — 2026-12-23

Added `docs/P1_STATE_CLOCK_CONTRACT.md`. Source inspection confirmed save schema v4, no authoritative persisted simulation clock, and no injury/infection/treatment persistence models. The contract defines the proposed v5 fields, v1–v4 migration path, isolated validation before restore, and a monotonic simulation clock using absolute deadlines. The real-to-game time scale, day length, focus-loss behavior and catch-up policy remain OPEN; no gameplay time conversion has been hardcoded. P1-A is **DESIGN CONTRACT RECORDED / IMPLEMENTATION NOT STARTED**. P0 Godot runtime remains blocked and unverified.


## P1-A source audit — 2026-12-23

- Audited the current v4 `SaveManager`, `SessionController`, `PauseMenu`, `PlayerController`, and `project.godot` configuration.
- Recorded the exact legacy v1–v4 validation/restoration behavior and the required explicit ordered migration mapping in `docs/P1_STATE_CLOCK_CONTRACT.md`.
- Confirmed in source that SessionController is still objective/reset-only; PauseMenu toggles `SceneTree.paused` and runs while paused; no SimulationClock autoload exists; hunger/thirst still advance from player physics delta.
- Focus-loss, OS-suspension, long-stall/catch-up and pause-during-combat policies remain OPEN. The current pause toggle is not treated as final policy.
- Encounter-end behavior for DEC-029/030/037 has not yet been verified against the authoritative decision text and relevant AI source; no safe-interval duration is inferred.
- This is documentation/source audit only. v5 migration code, lifecycle/clock implementation, and runtime tests have NOT STARTED / NOT RUN. P0 remains environment-blocked.


## P1-D encounter boundary source audit — 2026-12-23

- Re-read authoritative DEC-029/030/037 from the memory decision register. An encounter starts with a direct zombie attack and ends only after the player escapes all pursuit/attack and remains safe briefly; exact safe-state criterion/duration are OPEN. Bite thresholds remain 1 suspicious, 2–4 active, 5+ critical. New bites join the same unresolved infection case until treatment/clearance, even across encounters.
- Audited `scripts/zombie_controller.gd`: current local states are idle/pursue/attack/dead; it switches to idle immediately beyond detection range and has no encounter ID/coordinator, bite event, aggregate multi-zombie threat state, or safe-duration timer.
- A local zombie switching to idle is not sufficient evidence that the player is globally safe. P1-D needs a shared encounter coordinator and explicit bite events; it must not clear an unresolved infection case when an encounter closes.
- No safe-duration value or safe-state predicate was invented. Encounter coordinator and infection integration remain NOT IMPLEMENTED; runtime tests remain NOT RUN.


## P1-A validation contract update — 2026-12-23

- Added a structural validation matrix to `docs/P1_STATE_CLOCK_CONTRACT.md` for root/legacy fields, signed-64-bit simulation timestamps, v5 domain containers, infection count/stage consistency, unique IDs, treatment references, warning/completion idempotence, migration isolation and restore mutation boundaries.
- This closes the structural validator responsibilities without inventing gameplay balance or enum details owned by P1-B through P1-E. Unresolved numeric/domain fields must remain absent until their owner contracts are approved; the normalizer must not fabricate them.
- Clock accumulation remains separable from gameplay-hour conversion. No deadline advancement/conversion policy is enabled until time-scale/day-length/pause/catch-up decisions are resolved.
- Contract commit: `81a304c2aa633064f340ade4e5d9c78367f3e337`; read-back SHA: `1835ccb07a3df150b1ee130c78e46cd3d3a25e5a`.
- Status remains design/contract work only: no P1-A code implementation and no Godot runtime verification. P0 remains OPEN / ENVIRONMENT-BLOCKED.


## P1-B — Six survival needs contract (2026-12-23)

- Added `docs/P1_NEEDS_CONTRACT.md` defining ownership, compatibility with v4 health/hunger/thirst fields, UX constraints, persistence boundaries and deterministic regression coverage.
- Source audit confirmed current health/hunger/thirst ranges and that current hunger/thirst decay and depletion-damage constants are MVP implementation values, not approved final balance.
- Fatigue rates/thresholds/rest interruption, temperature/environment model, general-illness catalog/progression/treatment, and cross-domain health-effect rules remain OPEN. DEC-015 is PROPOSED, not approved.
- This is documentation/contract work only. P1-B gameplay implementation NOT STARTED; Godot runtime NOT VERIFIED; P0 remains OPEN / ENVIRONMENT-BLOCKED.


## P1-B domain decisions approved — 2026-12-23

- User approved the P1-B fatigue/sleep baseline: fatigue 0–100 (100 fully rested, 0 exhausted); 24 in-game hours awake depletes the range; 2 hours rest restores 20; 8 hours safe sleep fully restores; unsafe sleep is prohibited; direct threat interrupts sleep; status bands 60–100 normal, 30–59 tired, 10–29 very tired with performance/stamina reduction, 0–9 exhausted.
- Corrected the temperature model to ambient/environmental Celsius, not core body temperature: below 5°C is cold danger; above 30°C is heatstroke danger; 5–30°C is the non-extreme ambient band. Environmental coefficients and exact consequences remain to be designed; no 35–38°C body-temperature thresholds are used.
- Approved one initial general illness caused by contaminated water; repeat exposure worsens an unresolved case; three severity tiers (mild/serious/critical), baseline duration targets 12/24/48 in-game hours; clean water, rest and general medicine support recovery. General medicine and special zombie anti-infection medicine do not cross-treat.
- Approved one centralized Health authority for all survival/injury/zombie-infection damage and healing requests, with single application, 0–100 bounds and ownership of death transition.
- Updated domain contract and survival spec. This is approved design/contract work only; P1-B gameplay implementation has not started. Godot runtime remains NOT VERIFIED; P0 remains OPEN / ENVIRONMENT-BLOCKED.


## P1-B — DEC-080 general illness treatment approved (2026-12-23)

- Renewed contaminated-water exposure worsens the same unresolved illness case and pauses recovery; no parallel case is created.
- Clean water and rest support gradual natural recovery; general medicine accelerates recovery in mild, serious and critical stages.
- Critical-stage treatment does not suspend ongoing Health damage until the illness is controlled; damage is routed through centralized Health.
- General medicine remains distinct from zombie anti-infection medicine.
- Exact recovery rates, medicine-use parameters, effect timing and Health damage magnitudes remain OPEN. DEC-080 is design approval only; P1-B implementation, automated tests, balance validation and Godot runtime verification remain NOT RUN. P1 remains incomplete; P0 remains OPEN / ENVIRONMENT-BLOCKED.

## P1-B — DEC-081 illness recovery rules approved (2026-12-23)

- Natural recovery starts after contaminated-water exposure stops and is supported by clean water and rest; each illness stage has its own recovery duration, with exact durations still OPEN.
- General medicine doubles recovery speed; it is not an instant cure.
- Renewed contamination pauses recovery and worsens the same unresolved case. Active medicine effect/duration is preserved/paused rather than wasted during contamination.
- Exact stage durations and medicine-use parameters remain undecided. DEC-081 is design approval only; P1-B gameplay implementation, automated tests, balance validation and Godot runtime verification remain NOT RUN. P1 remains incomplete; P0 remains OPEN / ENVIRONMENT-BLOCKED.


## P1-B — DEC-082 stage recovery durations approved (2026-12-23)

- General illness base recovery durations: mild 12, serious 24, critical 48 in-game hours.
- General medicine doubles recovery speed; effective durations during its active effect are 6, 12 and 24 in-game hours respectively.
- Renewed contaminated-water exposure pauses recovery; progress resumes from the remaining duration after exposure stops. Existing same-case worsening and medicine-effect preservation rules remain unchanged.
- DEC-082 is design approval only. P1-B gameplay implementation, automated tests, balance validation and Godot runtime verification remain NOT RUN. P1 remains incomplete; P0 remains OPEN / ENVIRONMENT-BLOCKED.


## P1-B — DEC-083 temperature exposure balance approved (2026-12-23)

- Approved the ambient-temperature exposure rates, protection/aggravation modifiers, gradual recovery rates and threshold consequences defined in DEC-083.
- Accumulation per in-game hour: 1–4°C +1; 0 to −10°C +2; below −10°C +3; 31–35°C +1; 36–40°C +2; above 40°C +3. Suitable clothing −30%, suitable shelter −50%, appropriate heat/cooling source −75%; wind/rain/wetness each +25%.
- Recovery is 2 index points per in-game hour in safe suitable conditions, or 3 with suitable shelter and suitable conditions. Index 25 warning; 50: −10% movement/activity speed; 75: 1 Health damage/hour; 90: 2 Health damage/hour, exclusively through centralized Health.
- DEC-083 is design approval only. Gameplay implementation, automated tests, balance validation and Godot runtime verification remain NOT RUN. P1 remains incomplete; P0 remains OPEN / ENVIRONMENT-BLOCKED.


## DEC-084 design status (2026-12-23)
- Approved general illness damage: mild none; serious 1 Health per 6 in-game hours; critical 1 per hour. Centralized Health only; damage stops when recovery begins; critical-stage medicine alone does not immediately stop damage—illness control is required.
- Hunger/thirst are independent 0–100 indices: 60–100 normal; 40–59 warning; 20–39 activity speed −10%; 1–19 −20%; at zero hunger deals 1 Health/hour and thirst 2 Health/hour. Food/water raises the relevant index; damage stops above zero; activity penalties stack.
- Hunger/thirst depletion rates and item recovery values remain undecided. DEC-084 is design approval only; implementation, automated tests, balance and Godot runtime verification remain NOT RUN. P1 incomplete; P0 OPEN / ENVIRONMENT-BLOCKED.


## DEC-085 design status (2026-12-23)
- Approved hunger depletion: 1 point/in-game hour; thirst: 2 points/in-game hour. One food restores 35 hunger; one safe drinking water restores 40 thirst.
- Needs cap at 100; consumption is blocked at 100. Depletion uses the authoritative clock including sleep/rest. Contaminated-water exposure remains separate.
- DEC-085 is design approval only. Implementation, automated tests, balance and Godot runtime verification remain NOT RUN. P1 incomplete; P0 OPEN / ENVIRONMENT-BLOCKED.


## P1-C — DEC-086 injury case baseline approved (2026-12-23)

- Approved independent, uniquely identified, persistable injury cases with family, severity, source event, lifecycle status and authoritative simulation creation time.
- Families and three severity tiers remain governed by DEC-020/022. Infection is tracked separately. Health changes route through the centralized authority and damage events are idempotent.
- Bleeding rates, numeric severity effects, recovery timing/conditions and critical-injury rescue windows remain open for separate decisions.
- Design approval only. P1-C implementation, automated tests, balance validation and Godot runtime verification have not started/run. P1 remains incomplete; P0 remains OPEN / ENVIRONMENT-BLOCKED.


## P1-C — DEC-087 injury effects and bleeding approved (2026-12-23)
- Approved severity effects: minor 0% direct performance penalty; serious −10%; critical −20%, restricted to functions relevant to the specific injury/location rather than all activities.
- Approved wound/bite bleeding: minor 0.25, serious 1, critical 2 Health points per in-game hour. Fractional accumulation is preserved; all damage passes through centralized Health.
- Starting valid treatment for a wound stops that wound's bleeding, but does not treat a linked zombie infection. Existing treatment eligibility, doctor/location requirements and durations in DEC-045–051 remain unchanged.
- Recovery timing/conditions, critical rescue windows and exact injury-to-function mapping remain open. Design approval only; implementation, automated tests, balance and Godot runtime verification NOT RUN. P1 remains incomplete; P0 remains OPEN / ENVIRONMENT-BLOCKED.


## P1-C — DEC-088 critical-injury rescue and death condition approved (2026-12-23)
- Critical injury immediately creates an emergency state and prominent actionable warning; it does not cause instant death.
- No fixed death timer. Where calculable, estimated time to death is current Health divided by the combined active Health-damage rate.
- Death occurs only at Health zero through centralized Health; injury cases have no independent death timers.
- DEC-087 wound/bite bleeding and valid-treatment stop rules remain unchanged. Treating the wound does not treat linked zombie infection.
- Rescue options include removing the hazard, available medical assistance, reaching shelter or survivor assistance; rescue is not guaranteed.
- Blunt-trauma and burn Health-damage rates remain undefined, so a reliable time-to-death estimate for those sources is unavailable pending separate decisions.
- Design approval only; implementation, automated tests, balance and Godot runtime verification NOT RUN. P1 remains incomplete; P0 remains OPEN / ENVIRONMENT-BLOCKED.


## P1-C تا P1-F — تصمیم‌های مصوب جدید (2026-12-23)
- DEC-089 نرخ آسیب Health برای جراحت ضربه‌ای و سوختگی را تعیین کرد: ضربه‌ای جدی ۰٫۲۵ و بحرانی ۱؛ سوختگی جدی ۰٫۵ و بحرانی ۱٫۵ واحد در ساعت درون‌بازی؛ جزئی بدون آسیب دوره‌ای.
- DEC-090 زمان درمان جراحت جزئی/جدی/بحرانی را ۴/۱۲/۲۴ ساعت تعیین کرد؛ درمان زخم فیزیکی گازگرفتگی ۶ ساعت با پزشک و سایر شروط قبلی باقی است.
- DEC-091 نگاشت عملکرد را تصویب کرد: پا→سرعت حرکت؛ دست/بازو→سلاح و فعالیت‌های وابسته به دست؛ تنه→حرکت و عملکردهای وابسته به تنه. جریمه شدت طبق DEC-087 فقط روی عملکرد مرتبط اعمال می‌شود.
- DEC-092 ضرایب درمان را تصویب کرد: سطح پایه ۱٫۰، ارتقای ۱ برابر ۰٫۷۵، ارتقای ۲ برابر ۰٫۵؛ پزشک برای درمان‌های واجد شرایط ضریب اضافه ۰٫۷۵؛ محاسبه ضربی. داروی ضدعفونت فوری مستثناست.
- DEC-093 معیارهای یکپارچه‌سازی و QA را برای Save v5، مهاجرت ۱ تا ۴، validation، backup/atomic restore، idempotency، تست‌های جامع P1، حفظ regression و منع تست دستی کاربر تصویب کرد.
- با تأیید این بسته، موارد طراحی باز C1، C2، C3، E1 و معیار F بسته شدند؛ D1 تصمیم تکراری DEC-033 بود و DEC جدید نمی‌گیرد.
- P1 هنوز از نظر پیاده‌سازی و تست کامل نیست؛ این‌ها تأیید طراحی/معیار خروج‌اند. P0 همچنان OPEN / ENVIRONMENT-BLOCKED و تا تکمیل P1 خارج از مسیر فعال است.


## P1 implementation execution — first source milestone (2026-12-23)

- Live production branch audited before changes: no P1-specific runtime systems existed; SaveManager remained schema v4; PlayerController owned Health and hunger/thirst frame-delta progression; there was no shared authoritative simulation clock.
- Added `scripts/simulation_clock.gd`: authoritative integer microsecond clock, one-second fixed simulation quantum, 12x normal and 60x sleep/rest rates, six-step per-frame cap, pause freeze, focus-loss auto-pause without auto-resume, and >500ms emergency pause/discard.
- Added `scripts/health_authority.gd`: centralized bounded 0–100 Health, fractional damage/healing, idempotent event IDs and centralized death signal.
- Registered both as autoloads. Player combat and hunger/thirst damage now route through HealthAuthority; hunger/thirst progression now subscribes to fixed simulation steps and uses DEC-085 drain rates and DEC-084 zero-need damage rates. Safe drinking water restoration changed to the approved 40 points.
- Pause-menu explicit Resume re-enables the simulation clock. Restart resets Health and simulation clock.
- Added `tests/p1_foundation_test.gd` for fixed-step/remainder, 12x/60x rates, pause freeze, emergency stall, fractional Health and idempotency; added it to the Godot 4.8 workflow ahead of the existing smoke suite.
- This is a partial P1 implementation milestone, not P1 completion. SurvivalState (fatigue/environment/general illness), injury, zombie infection/encounter, treatment, schema v5 migration/atomic restore, cross-system integration and full QA remain outstanding.
- Godot runtime tests have **NOT RUN** in this environment. The new workflow is configured but its result is not yet available. P1 remains OPEN; P0 remains OPEN / ENVIRONMENT-BLOCKED and is intentionally not being worked in this phase.


## P1 implementation milestone — 2026-12-23

The following P1 source systems have now been added on `production/first-playable-foundation`:

- **P1-A:** authoritative fixed-step SimulationClock (12x active / 60x rest-sleep, one-second simulation quantum, six-step frame cap with overflow discarded to keep the persisted remainder in 0..999999, pause freeze, focus-loss auto-pause/no-auto-resume, >500ms emergency pause); Save schema v5; deterministic v1–v4 migration with legacy simulation time/remainder reset to zero; validation-before-restore and atomic temporary-file/backup replacement.
- **P1-B:** centralized SurvivalState for hunger/thirst/fatigue/environmental exposure/general illness; approved drain/rest/sleep/recovery rates; ambient temperature exposure modifiers and thresholds; general-illness stage progression, recovery and medicine; safehouse rest/sleep actions; activity penalties and HUD warnings.
- **P1-C:** persistent independent injury cases; approved wound/bite, blunt-trauma and burn damage rates; fractional Health damage; location-specific movement/weapon-use effects; bite wounds stop bleeding when valid physical treatment begins; critical rescue ETA uses current Health divided by combined active periodic damage rate.
- **P1-D:** encounter contributor tracking with ten continuous safe in-game seconds to close; renewed pursuit during the safe-exit window re-interrupts rest; zombie attacks now emit bite events; unresolved bite count drives suspicious/active/critical infection; active and critical deadlines/warnings; special anti-infection medicine remains separate from physical bite-wound treatment; critical transition cancels doctor treatment.
- **P1-E:** independent background treatment records; approved injury and doctor-infection durations; facility/doctor multiplicative reductions; separate general medicine and zombie anti-infection medicine actions; safehouse treatment interaction.
- **P1-F:** v5 persistence includes simulation clock/remainder, SurvivalState, injuries, infection case/event IDs, active treatments and medical support state. Existing smoke tests were updated and a separate P1 foundation suite was added. The P1 foundation suite contains **98 assertions** and the smoke suite contains **185 assertions**; both are added but **NOT RUN**.

### Remaining implementation/integration gaps

- No live world-climate/weather producer currently calls `SurvivalState.set_environment_snapshot`; exposure logic is implemented but actual in-world temperature/weather inputs are not wired.
- No contaminated-water source currently calls `expose_to_contaminated_water`; the illness case API and progression are implemented.
- `doctor_present` and medical facility level are persisted/configurable, but a doctor NPC/rescue path and in-world medical-facility upgrade loop are not yet implemented.
- General medicine and zombie anti-infection medicine are accepted inventory items and have use actions, but no world loot/pickup sources have been added.
- Impact/burn injury APIs and damage rates exist; current gameplay event production creates bite wounds from zombie attacks, while blunt-trauma and burn event producers remain to be integrated.
- The current basic zombie bite creates a minor wound at the non-function-specific `other` location as a conservative prototype default; this mapping remains a balance/design assumption, not a separately approved DEC.
- Runtime import/parser, scene launch, P1 tests, full smoke suite, save/load execution, Windows export and performance/stability remain **NOT RUN / NOT VERIFIED**. No Godot binary is installed in this execution environment, and GitHub Actions has no run result for the current head; the previously reported Actions runner/quota blocker remains.
- P0 remains **OPEN / ENVIRONMENT-BLOCKED** and is intentionally not being worked before P1 completion.

P1 is **NOT COMPLETE**. The above records source implementation, not runtime acceptance or release readiness.


## P1 world-integration completion update — 2026-12-23

Implemented after the previous status snapshot:

- Added `WorldClimateController` to the main scene. It publishes configurable deterministic ambient temperature and weather/protection flags to SurvivalState; the current neutral blockout sample is 20°C. Safehouse proximity applies shelter and safe-environment flags. Dynamic weather/time-of-day simulation is not part of this producer yet.
- Added two one-shot contaminated drinking-water sources. Drinking restores 40 thirst and creates a one-shot general-illness exposure that ends immediately after the sip. Source consumption is derived from the persisted SurvivalState exposure-event ledger, so save/load does not require a separate source-save field.
- Added a doctor NPC inside the safehouse. Live doctor presence is discovered from the world and passed to TreatmentSystem.
- Expanded safehouse treatment facility progression to levels 0/1/2. Each upgrade uses the existing 3-scrap upgrade cost. Level 1/2 apply the already-approved 25%/50% duration reductions; doctor benefit remains multiplicative. Level 2 facility state is saved/restored and validated.
- Searchable loot now supports general medicine and zombie anti-infection medicine; one cache of each is present in the current blockout.
- Added one-shot impact and burn hazard producers. Their current scene instances create conservative minor injuries; severity/location remain configurable and no new damage rates or severity thresholds were invented.
- Repaired two malformed duplicate function-signature fragments in `player_controller.gd` that would have prevented parsing.
- P1 foundation suite now has **109 assertions** (previously 98); smoke suite remains **185 assertions**. Scene-load, event-idempotency and doctor/facility integration assertions were added. Both suites remain **NOT RUN**.

### Remaining P1 approval / validation
- Zombie-bite physical injury default remains **PROVISIONAL: minor / other**. It is not marked approved because no existing decision explicitly fixes the physical bite severity/location. Await user approval before changing this gameplay default.
- The current climate producer is configurable and deterministic but uses a neutral static blockout sample by default; a dynamic climate/time-of-day model is not implemented.
- Godot 4.8 parser/import, main-scene execution, automated suites, save/load runtime, export and performance remain **NOT RUN / NOT VERIFIED**. P1 remains **IN PROGRESS / NOT COMPLETE**.


## P1 design approval update — 2026-12-23

- DEC-094: the user approved the default physical injury from a basic zombie bite as `minor / other` (severity/location). This is a conservative default, not a restriction on explicitly configured event producers.
- Physical bite-wound treatment and zombie infection remain separate cases; treating the wound does not treat or suppress infection.
- This closes the remaining bite-default approval item. It does not change runtime validation status: P1 remains in progress/not complete; Godot 4.8 parser/import, main scene, automated suites, save/load, export and performance remain NOT RUN / NOT VERIFIED.


## P1 regression coverage extension — 2026-12-23

- Smoke-test source now verifies that a basic zombie bite creates the approved physical injury default (`minor / other`) for each bite, independently from infection progression.
- The v5 save/load fixture now persists an unresolved suspicious zombie-infection case, resets the live infection system, reloads the save, and asserts that the case stage is restored.
- These are source-level test additions only. The smoke suite has **187 assertions** after this change; the P1 foundation suite remains **109 assertions**. Neither suite has been executed because Godot 4.8 is unavailable in the current environment.

- Follow-up refinement: the smoke persistence fixture now saves an **active** unresolved infection case (two bites) and asserts both its active stage and exact treatment-deadline timestamp after load. Smoke suite count is now **188 assertions**; P1 foundation remains **109**. Both remain NOT RUN.


---

## P1-F integration audit update — 2026-12-23

- Re-audited the Save v5 validation/restore path, injury/infection/treatment state ownership, persistence records, and cross-system treatment references.
- Tightened SaveManager cross-reference validation in both directions: an active injury treatment must reference an existing injury marked `under_treatment`, and every injury marked `under_treatment` must have an active treatment record. Orphan treatment states are rejected before restore.
- Tightened TreatmentSystem snapshot validation to reject more than one active treatment targeting the same injury or infection case.
- Added smoke regressions for an injury incorrectly marked `under_treatment` without a treatment record and for duplicate active treatments targeting one injury. The existing orphan active-treatment regression remains intact.
- Current authored test counts: **190 smoke assertions** and **109 P1 foundation assertions**. These are source-level assertion counts only; both suites remain **NOT RUN**.
- Read-back verification completed for the three changed source/test files. Current branch head after these source/test commits: `9c548fe5a8bedabdea40fd2c54734efa10784e7d`.
- No workflow run exists for this head on either `pull_request` or `push`; no workflow-dispatch action is available through the connected GitHub tools. The local execution environment has no `godot` or `godot4` binary.
- **P1 remains IN PROGRESS / NOT COMPLETE.** Static integration coverage has improved, but Godot 4.8 parser/import, main-scene execution, both test suites, Save/Load runtime, Windows export and performance/stability remain **NOT RUN / NOT VERIFIED**. P0 remains OPEN / ENVIRONMENT-BLOCKED and is not being worked ahead of P1.


### P1-F infection-state validation refinement — 2026-12-23
- Zombie-infection snapshot validation now rejects impossible stage/bite-count combinations, insufficient bite-event ledgers, inconsistent active/critical deadline arithmetic, and missing stage-entry warning flags.
- Added regression checks for valid active snapshots, tampered active deadlines, and impossible active bite counts.
- Current authored test counts: **190 smoke assertions** and **112 P1 foundation assertions**. Both suites remain **NOT RUN**.
- This remains source-level validation; Godot 4.8 runtime is still unavailable and no runtime pass is claimed.


## P1-F non-Godot source audit — 2026-12-23

- Tightened ZombieInfectionSystem snapshot validation: persistent bite/treatment event-ledger entries must be true, and the active case bite count cannot exceed the number of distinct recorded bite events.
- Added two P1 foundation regression assertions for false ledger entries and insufficient distinct bite-event history.
- Tightened SaveManager cross-reference validation: an injury cannot be created after the saved simulation time; an active infection cannot be saved at/after its treatment deadline; a critical infection cannot be saved at/after its fatal deadline or with its expired flag set.
- Added a regression assertion rejecting an active infection save whose treatment deadline has elapsed.
- Current authored source counts: **190 smoke assertions** and **115 P1 foundation assertions**. Both suites remain **NOT RUN**; counts are authored checks, not passes.
- All four changed source/test files were read back from GitHub and their blob SHAs matched the corresponding update results.
- Latest game branch head: `5f5306deae778b48a86b14d19daa3c3ebbe17454`.
- No GitHub Actions run exists for this head on either push or pull_request. Godot 4.8 parser/import, main scene, suites and runtime persistence remain NOT RUN / NOT VERIFIED.
- P1 remains **NOT COMPLETE**; P0 remains OPEN / ENVIRONMENT-BLOCKED and deferred.


## Additional survival/save validation hardening — 2026-12-23

- SurvivalState snapshot validation now constrains all four fractional Health-damage remainders to the valid interval [0, 1), bounds general-illness recovery time by the current severity, and requires recovered illness to have completed its recovery state.
- SaveManager cross-reference validation rejects general-illness stage/critical timestamps later than the saved authoritative simulation time.
- Added six smoke assertions: four invalid fractional remainders, recovery duration beyond severity maximum, and future illness timestamp.
- Authored test counts: **196 smoke assertions** and **115 P1 foundation assertions**. Both remain **NOT RUN**; these are source-level assertions, not runtime passes.
- Updated source and test files were read back from GitHub and blob SHA values matched update results.
- Latest game head: `e70bafa114a5fe5f1b84b575e24cb10687cfc18d`.
- Godot 4.8 and current-head Actions runs remain unavailable; parser/import, main scene, both suites and runtime Save/Load remain NOT RUN / NOT VERIFIED. P1 NOT COMPLETE; P0 deferred.


## P0 pre-Godot readiness recheck — 2026-12-23

- Current production branch head verified: `b9c602df9caa405abda7686215c675120a699083`.
- Static pre-Godot checks completed: all 9 tracked scenes have matching `load_steps` counts; their `SubResource` references resolve; scene external `res://` paths resolve to tracked files.
- Windows export configuration is present: Windows Desktop x86_64, embedded PCK, output `build/AFTER_ZERO.exe`; build helper enforces Godot 4.8 and checks the output file. No executable has been exported.
- Current authored assertion counts were recounted from committed test files: Smoke **193**; P1 Foundation **115**. Both suites remain **NOT RUN**. Correction: the earlier 196 Smoke count was an overcount; 193 is the current verified source call-site count.
- Current head has no GitHub Actions run on `push` or `pull_request`. The execution container has no Godot binary or export templates and cannot resolve `github.com`; runtime validation remains **BLOCKED / NOT RUN**.
- P0 source/configuration preparation is complete. P0 runtime validation remains **OPEN / ENVIRONMENT-BLOCKED**; Godot parser/import, main scene, both suites, runtime Save/Load/migrations, Windows export, clean launch and performance/stability remain NOT RUN / NOT VERIFIED.

## Consolidated P0–P2 source-readiness checkpoint — 2026-12-24

**Verified branch:** `work/p2-b-catalog-integration`  
**Verified code/test HEAD (before this status-only documentation commit):** `df233677ad2f119ac5cc8dd10f77941cae0b8c9b`

This checkpoint supersedes earlier status snapshots in this file when they conflict with the current source tree and the later reconciliation sections.

### P0 — source/configuration readiness
- Godot 4.8 and GL Compatibility are pinned; main scene, autoloads, scenes/resources, Windows x86_64 export preset and build helper are present.
- Python source-level readiness checks cover project configuration, autoload/resource references, scene resource/subresource consistency, export configuration, Save schema/migrations, integrity/fallback, staged restore and Python syntax.
- **P0 source preparation: READY FOR GODOT VALIDATION.** Import/parser, main-scene launch, export, clean launch and performance remain NOT RUN / NOT VERIFIED.

### P1 — source integration
- Current Save schema is v7, with v1–v6 migration entry points, integrity envelope, primary/backup fallback, staged participant restore, generation-scoped rollback and readiness-gated activation.
- P1-A through P1-F source systems are integrated: authoritative clock/Health, survival needs/environment/illness, injury, zombie encounter/infection, treatment/medical support and persistence.
- Current GDScript fixtures include P1 foundation and smoke coverage. The latest source files contain 146 P1 foundation and 205 smoke calls to the shared `_check` assertion helper; these are authored source checks, not executed test counts.
- **P1 source integration: READY FOR GODOT VALIDATION.** Runtime behavior, migrations, rollback/failure injection and save/load remain NOT RUN / NOT VERIFIED.

### P2 — source integration
- The current P2-A exit review records source integration across P2-A through P2-G: persistence/coordinator, versioned authored macro catalog, district composition, chunk projection/streaming/materialization, distant simulation/event durability, time presentation and provisional scale/performance fixtures.
- P2-B uses the versioned six-family authored catalog and explicitly replaceable primitive placeholder archetypes. Startup/restore uses exact catalog version and archetype identity; existing save artifacts prevent accidental new-world fallback. Runtime readiness gates player and clock activation.
- P2 scale/density/chunk values remain provisional engineering baselines under DEC-096; DB-17 awaits Godot evidence and benchmarks.
- **P2 source integration: READY FOR GODOT VALIDATION.** SceneTree materialization/navigation, streaming seams, event delivery, restore durability and runtime performance remain NOT RUN / NOT VERIFIED.

### Python validation evidence
- The unified Python runner previously completed with `EXIT_CODE=0`, reporting all discovered Python validation tests and P2 RNG golden vectors PASS.
- This is prior execution evidence; it is not a fresh run at this checkpoint and does not certify GDScript parsing, Godot runtime, Windows export or performance.
- Current validation inventory includes P0/P1 readiness contracts, P2 macro/chunk/district/site/composition tests, startup/readiness contracts, signal-dispatch audit, chunk benchmark/streaming checks and RNG vectors.

### Godot-only acceptance gate — NOT RUN
1. Godot 4.8 project import/parser.
2. Main-scene new-world startup, existing-save restore and fail-closed recovery.
3. P1 foundation and smoke fixtures; P2 seed/RNG, macro, chunk, event queue, time presentation and save-integrity fixtures.
4. Save schema v1–v7 migration, primary/backup recovery, staged restore and rollback/failure injection.
5. Actual SceneTree materialization, chunk streaming/seam/navigation behavior and distant-event dispatch.
6. Windows x86_64 export, clean exported launch, and target-device performance/stability.

No runtime pass or deliverable executable is claimed. The first personal user test remains deferred until the integrated deliverable build is ready.

### Follow-up fixture correction — current HEAD
- A Godot smoke fixture called the v1→v6 migration helper but incorrectly expected schema version 5. The implementation correctly returns intermediate schema v6; v7 normalization is a separate subsequent step.
- Corrected the fixture expectation to v6 and added a Python source-contract regression test so the mismatch is detected by the unified pre-Godot runner.
- Both modified files were fetched after writing and exact content/blob SHA read-back was verified. The new Python test has been authored but **NOT RUN** in this environment.
- This is a test-fixture correction only; no SaveManager production behavior was changed.

### Save v1-to-v7 migration fixture extension
- Extended the Godot save-integrity fixture with an end-to-end v1→v7 normalization assertion, including current schema validation and the explicit empty P2 snapshot default.
- Extended the Python readiness suite to guard both the intermediate v6 fixture expectation and the end-to-end v1→v7 fixture/normalizer contract.
- Godot and Python test changes were read back and blob SHA verified. Both newly authored Python checks and the Godot fixture remain **NOT RUN** in this execution environment.

### Focus-loss and OS-suspension hardening
- SimulationClock now handles Godot application-paused notifications as well as application/window focus loss. Focus-in and application-resumed notifications intentionally do not auto-resume simulation.
- Added Godot foundation fixture checks for focus loss, focus regain, OS pause and OS resume; added Python source-contract regression coverage.
- Source and test changes were read back and SHA-verified. Python and Godot fixtures remain **NOT RUN**.

- Follow-up test-source hardening: lifecycle notification constants in the SceneTree fixture are explicitly qualified through `Node.NOTIFICATION_*` to avoid relying on Node constants being implicitly in scope. Read-back verified; fixture remains NOT RUN.


### Restore catalog resolution clarification — 2026-12-24
- Corrected a stale P2 exit-review statement: SaveManager's empty expected-catalog arguments do **not** make current placeholder-catalog saves fail. The registry resolves the exact version stored in the macro snapshot, obtains that version's archetype IDs, and validates landmark references. Unknown or incompatible versions/IDs remain fail-closed.
- No production-code change was required. This is a documentation correction based on direct inspection of `P2ContentCatalogRegistry.resolve_for_macro_model()`, `resolve()`, and `P2WorldSession.restore_snapshot()`.
- Verified code/test HEAD remains `df233677ad2f119ac5cc8dd10f77941cae0b8c9b`; latest branch HEAD after documentation-only corrections is `6819677c0ed0a1579d58583882b986c920d68e93`. Runtime restore and all Godot fixtures remain NOT RUN.


### P2 cross-system source-contract coverage — 2026-12-24
- Added `P2CrossSystemIntegrationContracts` to `tools/validation/test_p0_p1_project_readiness.py` with six static checks covering SaveManager → coordinator → session → exact content-catalog restore; fail-closed catalog version/archetype handling; world snapshot integrity manifest and required record restoration; chunk activation failure cleanup/token invalidation and dirty-unload protection; atomic distant-event aggregate/inbox-receipt acknowledgement; and startup restore/initial-stream readiness gating.
- The file was read back after the GitHub write and its content SHA verified. These are authored source-contract tests only; they are **NOT RUN**. The full Python runner's previous EXIT_CODE=0 is historical and does not include these six checks.
- Latest game branch HEAD (and current code/test-source baseline) is `fe549e177d36385496de9f46521e087b8f168a39`. This commit changes Python test coverage only; no production GDScript or approved design decision changed. Godot parser/runtime, Windows export and performance remain NOT RUN.


### P2 chunk projection and event-dispatch contract follow-up — 2026-12-24
- Added four further Python source-contract checks (25 readiness test methods total in the consolidated file): half-open chunk ownership plus macro provenance; district placement/local street/surface projection, scene resolution and node budget; streaming hysteresis/safety gates/load-unload/active capacity; and fixed-step-only, budgeted distant-event dispatch with redelivery.
- Test source readback verified (blob SHA `de8c9fdeef834219e0f4e5a2839920e692df92fc`). These four checks, like the six added immediately before them, are **NOT RUN**. No new Python PASS is claimed. Godot runtime remains NOT RUN.
- Current code/test-source commit: `a36ab22085aa63dfa211f96c31571a42570ed54c`; a subsequent documentation-only commit may advance branch HEAD.


### P2 deterministic composition, aggregate durability and static-test extractor audit — 2026-12-24
- A cross-session drift review found that the Python helper function_body() matched only GDScript func, while several contracts inspect static func methods. This made those source-contract tests fail during extraction before their intended assertions. Updated the helper to recognize both declaration forms and to stop at either form; regex escaping was corrected and the exact file content/blob SHA was read back.
- Added five source-contract tests for static-method extraction, deterministic/versioned district composition, candidate-world composition provenance, region-aggregate optimistic revision/integrity/order, and event-queue idempotency/quarantine/receipt restore invariants. Consolidated readiness file now contains 30 test methods.
- Independently checked the new source assertions against the current GDScript bodies using read-only source inspection: 11 function-body extractions and 31 token assertions matched. This is a targeted source audit only; it is not execution of the Python unittest suite and is not a Python PASS.
- No production GDScript, runtime behavior, product decision, or scale baseline was changed. Full Python runner and all eight Godot SceneTree fixtures remain NOT RUN for this latest source state. No merge or PR.
- Relevant Agency profile lenses applied as read-only review guidance: Codebase Archaeologist (cross-session/helper drift), Godot Gameplay Scripter and Software Architect (GDScript contracts and composition boundaries), Code Reviewer (test-helper correctness), Database Reliability Engineer (aggregate revision/recovery invariants), Evidence Collector and Reality Checker (strict evidence labels). These are Markdown specialist profiles, not independent autonomous executions.


### P2 inbox-receipt snapshot integrity hardening — 2026-12-24
- Source review found a consistency gap: event-queue restore rejected malformed inbox receipt hashes and receipt ordering/key mismatches, but snapshot creation did not validate all of those invariants. A corrupted in-memory receipt could therefore be sealed into a world snapshot that its own restore path would reject.
- Hardened GDScript and the Python reference implementation so snapshot creation validates receipt dictionary/type fields, non-empty identities, lowercase SHA-256 digest, canonical receipt key, and unique canonical consumer/event ordering before emitting a snapshot.
- Added regression coverage to the Godot event-queue fixture, Python P2 chunk/world suite, and P0/P1/P2 static source-contract suite. The readiness contract file now has 34 test methods; the P2 chunk/world Python module has 62 test methods.
- Exact GitHub readback verified for production GDScript, Python mirror, Godot fixture and Python tests. A targeted read-only source audit passed 10/10 assertions for the new receipt invariants. This does not constitute execution of the Python tests or Godot fixture; both remain NOT RUN.
- Latest game code/test HEAD: 8199f5b5d3c776158e75817831ba9cae76aa91be. The production change is limited to preventing malformed event receipts from generating unrestorable snapshots. No design decision, catalog/scale baseline, or other production subsystem changed. No merge/PR.
- Agency profile lenses applied: Codebase Archaeologist, Code Reviewer, Godot Gameplay Scripter, Database Reliability Engineer, Test Automation Engineer, Evidence Collector and Reality Checker. Profiles guided review; no autonomous parallel agent execution is claimed.


### P2 event-queue snapshot fail-closed ordering — 2026-12-24
- Continued the snapshot audit and found a second adjacent failure mode: GDScript copied and sorted live event records before validating their dictionary shape and event_id index identity. A malformed in-memory event could therefore fail inside the sort callback instead of returning a clean fail-closed snapshot result. Python reference validation already occurred before serialization.
- Reordered GDScript snapshot processing to validate every live event dictionary, its indexed event_id and full envelope before appending/sorting. Added matching Godot and Python runtime regression cases plus a static source-contract assertion that validation precedes sorting.
- Targeted read-only source inspection passed 11/11 assertions across GDScript/Python implementation and regression coverage. This is not execution of the Python unittest suite or Godot fixture; both remain NOT RUN. Readiness source-contract file remains 34 methods; P2 chunk/world suite remains 62 methods.
- Exact GitHub readback verified. Latest game code/test HEAD: 40ce56102a274ff99ddb8d184ba5a02fb3a8b8aa. This is a narrow fail-closed snapshot integrity correction; no gameplay design or scale baseline changed. No merge/PR.


### P2 aggregate and chunk-record snapshot integrity audit — 2026-12-24
- Extended the fail-closed snapshot audit beyond the event queue. Region aggregate snapshots now validate string identity keys and Dictionary record types before sorting/typed validation; the Python reference performs the equivalent precheck.
- World persistence snapshot now validates chunk descriptor/delta dictionary key types and exact key-to-record identity, rejects orphan deltas, and regenerates each immutable chunk descriptor from the authoritative macro model before sealing a world snapshot. The Python reference mirrors the same identity and macro-derivation checks. This prevents a rehashed but non-derived descriptor or mismatched in-memory index from being saved into an artifact that restore would reject or reinterpret.
- Added Godot and Python regression fixtures for malformed aggregate state and chunk descriptor index/provenance drift, plus static source-contract coverage. Readiness contract file now has 36 methods; Python P2 chunk/world module has 64 methods.
- Targeted read-only source inspection passed 23/23 assertions across GDScript, Python reference and regression coverage. This is not execution of the Python suite or Godot fixtures; both remain NOT RUN. No fresh PASS is claimed.
- Exact GitHub readback verified. Latest game code/test HEAD: ec317e16a3012383a2e6a593e49c64c0d89f7a84. Changes are persistence integrity hardening only; no product decision or final city/chunk scale was made. No merge/PR.
- Agency profile lenses applied: Database Reliability Engineer, Software Architect, Code Reviewer, Codebase Archaeologist, Godot Gameplay Scripter, GIS QA Engineer, Test Automation Engineer, Evidence Collector and Reality Checker. No autonomous parallel agent execution is claimed.


### P2 world-session distant-event coordinator reference — 2026-12-24
- Cross-system source review found a stale identifier in `P2WorldSession.process_distant_events_default`: the method checked/called `distant_coordinator`, but the session owns and initializes `distant_simulation`. Corrected the null guard and delegation to the actual owned coordinator, using the same fail-closed error convention as adjacent session methods.
- Added a static Python source contract that checks the exact owner reference and rejects the stale identifier. Both changed files were read back from GitHub and their exact content/blob hashes verified.
- This is a source correction plus an unexecuted static test. The Python runner and Godot runtime fixture have NOT RUN; no PASS is claimed. No P0/P1/P2 design or scale decision changed. No merge/PR.
- Agency profile lenses consulted for this review: Code Reviewer, Godot Gameplay Scripter, Software Architect, Test Automation Engineer, GIS QA Engineer, Performance Benchmarker and Reality Checker. They were used as specialist review guides, not autonomous background agents.
- Current branch HEAD at this checkpoint: 1e2838bac948b6e359d6a0525a6cc3ab591880d2.


### P2 region aggregate record-manifest identity — 2026-12-24
- Persistence review found that the record manifest used a nonexistent `district_id` field as the stable key for region aggregates. Aggregate identity is actually the composite `(domain_namespace, region_id)`; records from different domains could therefore receive the same empty stable key.
- Added a dedicated GDScript manifest path and matching Python-reference key derivation using canonical JSON of the composite identity. Added Python regression coverage with the same region ID in both supported domain namespaces, a Godot fixture, and static parity assertions.
- Exact GitHub readback verified for both implementations and all three test files. Python validation and Godot fixtures have NOT RUN; no PASS is claimed. At this initial correction checkpoint, no schema version had yet been changed; the subsequent compatibility review correctly introduced manifest v2 with legacy-v1 restore support (see the later record-manifest migration section). No gameplay/scale decision changed.
- Agency profile lenses applied: Database Reliability Engineer, Code Reviewer, Software Architect, Godot Gameplay Scripter, Test Automation Engineer, GIS QA Engineer and Reality Checker. Profile-guided review only.
- Code/test checkpoint before this documentation update: 45068f7fff512c4617c9edcda39a164310a425bf. No merge/PR.


### P2 concave district parcel and local-street containment — 2026-12-24
- GIS QA found that checking only parcel/corridor corners (plus a few fixed interior samples for local streets) could miss a concave district notch crossed between those samples. All corners could be inside while an edge still left the authored region.
- Replaced corner/sample-only checks with exact segment-boundary partitioning: intersect each inner edge against outer polygon edges, sort the intersection parameters, and test every interval midpoint. Applied to district parcel containment and local-street corridor containment in GDScript and the Python reference.
- Added concave U-notch regression fixtures where all four corners are inside but an edge crosses the notch, plus fully-contained positive cases for parcels and local streets. Added static GDScript/Python parity guards and a Godot fixture declaration-order guard.
- Exact GitHub readback verified for the changed GDScript, Python reference and fixture/test files. The current Python validation tree contains 10 test modules and 187 test methods. This is a source inventory, not a test execution: the Python runner and eight Godot SceneTree fixtures remain NOT RUN. No fresh PASS is claimed.
- Latest game branch HEAD: 354fadea5f011c490355b15757d190f7843149ea. No gameplay/product or city/chunk scale decision changed; no merge/PR.
- Agency profile lenses applied: Spatial Data Engineer, GIS QA Engineer, Code Reviewer, Godot Gameplay Scripter, Test Automation Engineer, Evidence Collector and Reality Checker. Profile-guided review only; no autonomous parallel execution is claimed.


### P2 record-manifest v2 and legacy v1 compatibility — 2026-12-24
- The composite region-aggregate key correction changes manifest record identity semantics, so the manifest schema is now explicitly version 2. Snapshot schema remains v5; restore accepts and validates both manifest v1 (using its exact legacy `district_id` key derivation) and v2 (using canonical `[domain_namespace, region_id]` identity). New snapshots emit v2. This avoids silently invalidating existing v5 snapshots that carry v1 manifests.
- Added Python regression coverage for same-region-ID aggregates across both domains and a legacy-v1 restore → v2 resnapshot round-trip. Added equivalent Godot fixture coverage and static cross-language/source-contract assertions. GDScript/Python implementations and all changed test files were read back and exact-content verified.
- No Python suite or Godot fixture has run in this environment; these additions remain NOT RUN, with no fresh PASS claim. No gameplay design, world scale, or save snapshot schema decision changed. No merge/PR.
- Agency profile lenses applied: Database Reliability Engineer, Codebase Archaeologist, Code Reviewer, Software Architect, Godot Gameplay Scripter, Test Automation Engineer, Evidence Collector and Reality Checker.
- Code/test checkpoint before this documentation update: 2bb1253bdaa55f8e466a1b23c2e26c512f6b24a6.


### P2 polygon topology and local-street corridor hardening — 2026-12-24
- Follow-up GIS QA extended the concave-containment work: district polygon validation now rejects non-adjacent edges that touch at repeated vertices and adjacent collinear backtracking, in both GDScript and Python. Local-street generation also validates each region dictionary and polygon before sorting/generation in both references.
- Cross-language review caught and corrected the local-street corridor construction: corridor width is perpendicular to the spur direction (the source-road tangent), not along the spur's normal. The local-street generation version was advanced to v2 so old degenerate corridor output cannot be mistaken for current output. GDScript and Python now use the same tangent-based four-corner corridor.
- Added Python and Godot fixtures for corridor width/containment, invalid local-street region geometry, repeated-vertex polygon touches and adjacent backtracking, plus static source-parity contracts. All changed files were read back from GitHub and exact content/blob hashes verified.
- These are source-level corrections and authored regression fixtures only. The full Python runner and Godot 4.8 parser/runtime fixtures remain NOT RUN; no fresh PASS claim. No city/chunk scale or gameplay decision changed; no merge/PR.
- Agency profile lenses applied: GIS QA Engineer, Spatial Data Engineer, Code Reviewer, Godot Gameplay Scripter, Software Architect, Test Automation Engineer, Evidence Collector and Reality Checker.
- Code/test checkpoint before this documentation update: 19d0b6eac865d426912eed26cb7a69a5f18a7f9d.


### P2 district polygon topology validation — 2026-12-24
- Follow-up GIS QA found the simple-polygon validator used proper crossings only and skipped adjacent edge pairs; it could accept collinear backtracking edges or non-adjacent repeated-vertex touches despite nonzero area.
- Hardened both district-site and local-street validators in GDScript/Python: validate polygon shape and finite coordinates, reject adjacent collinear backtracking, and treat non-adjacent endpoint/collinear contact as an intersection. Local-street validation now rejects malformed geometry before attempting corridor generation.
- Added Python and Godot regression cases for adjacent backtracking, non-adjacent repeated-vertex touches, malformed regions, and concave corridor/parcel containment. Static cross-language contracts cover both validators and both containment paths.
- Exact readback verified for all changed source and fixture files. Current Python validation inventory: 10 modules / 195 test methods. These tests have not been executed; Python runner and all eight Godot fixtures remain NOT RUN.
- Latest game branch HEAD: 0360153bcea95a93f247819e34de68392362290b. No city footprint, density, chunk dimension, or other product decision changed; no merge/PR.
- Agency profiles applied: GIS QA Engineer, Spatial Data Engineer, Code Reviewer, Godot Gameplay Scripter, Test Automation Engineer, Evidence Collector and Reality Checker. Profile-guided review only; no autonomous parallel agent execution.


### P2 local-street generation provenance across chunk projection — 2026-12-24
- Cross-system version audit found that the local-street generator had advanced to generation v2 for the corrected tangent-width corridor, while both chunk projection validators still hard-coded generation v1. That would reject every newly generated v2 street set at chunk projection.
- Corrected GDScript and Python chunk projection to compare against the local-street generator's current exported generation constant. Updated both chunk projection fixtures to v2 and added stale-v1 rejection cases in Python and Godot. Added static source-contract coverage for the generator-to-projection version dependency.
- Current source and fixture files were read back and exact-content verified. Tests remain authored but NOT RUN; no PASS claim. This closes a source integration mismatch, not the Godot runtime gate. No gameplay or scale decision changed; no merge/PR.
- Agency profile lenses applied: Codebase Archaeologist, Code Reviewer, Godot Gameplay Scripter, Software Architect, Test Automation Engineer, Evidence Collector and Reality Checker.
- Code/test checkpoint before this documentation update: 77eaede01b96e357bd93c92ebfe45f0f52742083.


### P2 local-street polygon validator parity and repeated-vertex coverage — 2026-12-24
- Completed the second half of polygon-topology hardening for the standalone local-street generator. Its own region validator now validates point shape/types/finiteness, rejects zero-length edges and adjacent collinear backtracking, and uses inclusive non-adjacent segment intersection checks rather than proper crossings only.
- Python reference mirrors the GDScript validator. Added direct Python and Godot cases for malformed polygons, adjacent backtracking and non-adjacent repeated-vertex touches in both district-site and local-street validators. Static contracts verify both implementations.
- Read-only source checks passed 13/13 assertions for geometry helper wiring and validator parity; equivalent geometry cases were independently checked against the expected valid/invalid outcomes. This is not a run of repository tests.
- Current Python validation inventory: 10 modules / 196 test methods. Full Python runner and all eight Godot fixtures remain NOT RUN; no PASS claim.
- Latest game branch HEAD: 6f3d366cf5b71a27c443b54c4747c5f1885dd0a5. No product/scale decisions or merge/PR. Agency profile lenses: GIS QA Engineer, Spatial Data Engineer, Code Reviewer, Godot Gameplay Scripter, Test Automation Engineer, Evidence Collector and Reality Checker.


## Latest pre-Godot source QA reconciliation — 2026-12-24

- Fixed a degenerate local-street corridor: corridor width now uses the source-road tangent (perpendicular to the generated spur), not the spur normal. The generator emits a nonzero-area corridor with the explicit road width and spur length. Local-street generation is version 2; chunk projection now requires the exact current generator version in both GDScript and Python.
- Hardened both GDScript and Python local/district polygon validators against malformed points, non-finite coordinates, repeated/zero-length edges, adjacent backtracking, collinear overlap and self-intersection. Region polygons are rejected before local-street generation.
- Fixed the GDScript local-street acceptance block indentation so each accepted corridor is registered inside its side/slot loop. Fixed two Godot fixture local-variable declaration-order defects (`first`, `catalog`, `weighted_a`) that would otherwise threaten fixture parsing/execution.
- Added Python and Godot fixtures for corridor dimensions/containment, invalid polygon rejection, exact generation-version projection, and legacy version rejection. The GDScript test-source inventory was statically scanned for suspicious re-indentation across 54 script/test files; no additional candidates were found. This is not a substitute for the Godot parser.
- P2 world record-manifest sub-schema advanced to v2 with composite region-aggregate identity `[domain_namespace, region_id]`; verified v1 manifests remain restorable and re-snapshot as v2. Python/GDScript fixtures cover identity collision avoidance and migration.
- Latest code/test-source baseline is `77eaede01b96e357bd93c92ebfe45f0f52742083`. Documentation-only reconciliation commits follow that baseline. The 196 Python methods and all eight Godot SceneTree fixtures are authored but not executed on this latest baseline.


### Independent source consistency checks — 2026-12-24

- A direct source audit passed **14/14** checks covering local-street v2 parity, tangent-axis corridor construction, accepted-corridor loop indentation, exact projection version checks, polygon backtracking validation, site-generation version parity, Godot fixture declaration order, manifest v2/v1 restore compatibility and SaveManager v7.
- A second source/runner audit passed **8/8** checks covering the Python unittest discovery entry point, Godot corridor fixture, current/stale projection fixtures, malformed-region tests, cross-system readiness guards and eight-fixture Godot runner wiring.
- An independent geometry sanity calculation passed six representative cases: valid square accepted; bow-tie, adjacent backtracking and non-adjacent repeated touch rejected; concave-notch crossing rejected; fully contained concave polygon accepted. These were independent sanity checks, not executions of repository tests.
- These checks do not replace execution of the 200 Python unittest methods or Godot 4.8 parser/SceneTree fixtures.


### P1 temperature-boundary and provisional-balance audit — 2026-12-24

- Fixed an approved-threshold boundary defect in `SurvivalState._advance_environment`: the old integer bands left fractional gaps between 4–5°C and 30–31°C. Source now applies cold exposure continuously below 5°C and heat exposure continuously above 30°C; exactly 5°C and 30°C remain outside the danger bands.
- Added Godot P1 foundation fixture assertions for 4.5°C, 0.5°C, 30.5°C, and exact 5°C/30°C boundaries. The current P1 foundation fixture now has **153 assertion call sites** (smoke fixture remains 205).
- Audited unapproved P1 tuning. Added `docs/P1_PROVISIONAL_BALANCE_PROFILE.md`, labeled current integration-only rates/coefficients/damage/treatment values as provisional in SurvivalState, InjurySystem and TreatmentSystem, and corrected fixture descriptions that had incorrectly called provisional rates or multipliers “approved”. No open balance value was promoted to a decision.
- Added one Python source-contract test for continuous approved temperature thresholds and explicit provisional-balance labeling. Current Python inventory is **200 unittest methods across 10 files** plus the RNG verifier; latest-head execution remains NOT RUN.
- Latest code/test-source baseline: `76f6c8a2bad1d7fd753e5c820e3f00cbaca1d4b3`. The latest Python suite and all eight Godot SceneTree fixtures remain NOT RUN. No balance approval, merge or PR was made.


### P1 threshold/provisional-balance source audit — 2026-12-24

- Direct source/fixture/document consistency checks passed **8/8** for continuous <5°C and >30°C thresholds, fractional/exact-boundary fixture coverage, explicit provisional markers in the three P1 owners, the provisional-balance profile, contract/spec links and Python source-contract coverage.
- Current Godot fixture source counts are **205** smoke assertions and **153** P1 foundation assertions. These are assertion call-site counts, not executed assertions.
- P1 open tuning remains explicitly provisional: current integration values are listed in `docs/P1_PROVISIONAL_BALANCE_PROFILE.md`; no unapproved rate, coefficient, injury effect or treatment duration was promoted to an approved decision.
- Current Python source inventory is **200 unittest methods across 10 files** plus RNG vectors; latest-head suite execution remains NOT RUN. Godot parser/runtime and eight SceneTree fixtures remain NOT RUN.


### Latest-head Python validation workflow provisioning check — 2026-12-24

- Added `.github/workflows/p2-python-validation.yml` on `work/p2-b-catalog-integration` to run `compileall` and the complete `tools/validation/run_project_python_validation.py` suite on the exact branch commit. Workflow file commit: `09720e8e078cbdb0ae20bbdc87602a08be1c42f2`.
- GitHub Actions created run `51555758539`. Attempt 1 failed before any job step: job `159338492853` returned `steps: null`, no logs artifact was available. A single retry was requested; attempt 2 also failed before any job step: job `159338810211` returned `steps: null`. The run conclusion is `failure`, but **no Python command ran and no test result exists**. This is runner/job provisioning failure, not a Python suite failure.
- This independently reproduces the existing Actions infrastructure issue on a Python-only workflow; it does not establish a code defect or a test pass. Latest committed Python inventory remains 10 modules / 197 methods plus RNG vectors; latest-head execution remains NOT RUN.
- P2-A through P2-G source integration remains complete for the approved connected sample. This entry does not mark any Godot parser, SceneTree, runtime, visual, Navigation, storage-durability, export or target-device performance gate as accepted.
- Agency profile lenses applied: DevOps Automator (workflow/runner isolation), Test Results Analyzer (classify no-step failure correctly), Evidence Collector and Reality Checker (no PASS without executed evidence), Senior Project Manager (scope and gate tracking), Code Reviewer and Software Architect (minimal CI addition). Profiles are review guides, not autonomous agents.


### Provisional climate producer boundary — 2026-12-24

- Marked `WorldClimateController`'s 20°C neutral sample, 1-second sampling cadence and 5-world-unit safehouse proximity as provisional integration placeholders. The controller is not a dynamic weather model or final shelter/world-scale decision.
- Extended the existing P1 readiness source contract to ensure the climate sample is explicitly labeled provisional. The 197-method Python inventory is unchanged; latest-head execution remains NOT RUN.


### P1 input-validation hardening — 2026-12-24

- `SurvivalState.set_hunger` and `set_thirst` now reject non-finite inputs before clamping, preserving canonical state and save validity. The P1 foundation fixture asserts NaN/INF inputs leave existing needs unchanged.
- `ZombieInfectionSystem.register_bite` now rejects negative encounter identities before mutating the persistent bite ledger or infection case. The P1 fixture asserts rejection is mutation-free.
- The Python readiness source contract guards both invariants. P1 foundation fixture now contains **153 assertion call sites**. Current Python inventory remains **200 unittest methods / 10 modules** plus RNG vectors; latest-head execution remains NOT RUN.
- Latest code/test-source baseline: `76f6c8a2bad1d7fd753e5c820e3f00cbaca1d4b3`. No gameplay balance value or product decision changed.


### P2 snapshot identity parity and current-head inventory — 2026-12-24

- Code review found a GDScript/Python constructor parity gap: the Python `WorldPersistenceStore` rejected a world ID that differed from the macro model, while the GDScript `P2WorldPersistence` could be instantiated with that mismatch and its snapshot writer did not reject it. Restore already rejected the resulting artifact, so the writer could emit a snapshot that its own restore path would refuse.
- Added a fail-closed equality check to GDScript `P2WorldPersistence.snapshot()`. Added a GDScript regression assertion and a Python constructor regression test.
- Recounted all 10 committed Python test modules at the latest code/test-source baseline: **200 unittest methods**, plus the separate RNG golden-vector verifier. This is an inventory only, not a test execution result.
- The isolated Python-only Actions workflow produced 11 observed runs on the P2 branch; the jobs returned `steps: null` and no usable logs. One retry also failed before the first step. **No Python compile/test command ran**, so these are runner-provisioning failures, not test failures or passes.
- P2-A through P2-G source integration remains complete for the approved six-family connected sample. Latest-head Python execution remains blocked by runner provisioning; Godot 4.8 parsing, all eight SceneTree fixtures, Navigation/collision, storage durability, export and target-device performance remain unverified.
- Agency review lenses for this pass: Code Reviewer, Software Architect, Database Reliability Engineer, Test Automation Engineer, Test Results Analyzer, Evidence Collector, Reality Checker and DevOps Automator. They were applied as role-specific review guides, not autonomous workers.


### P1 source review follow-up — 2026-12-24

- Game Designer review guidance was applied: unapproved numeric values are explicitly tagged `[PLACEHOLDER]` in the provisional profile and source-owner comments, and remain open until playtest/balance approval. The neutral climate sample is also labeled a placeholder, not a full weather system.
- Latest source commit: `76f6c8a2bad1d7fd753e5c820e3f00cbaca1d4b3`; latest test-source commit: `84fdd33c7d8d350d9828287f3d687c4aa97d2779`. No source/test changes are claimed beyond those commits; subsequent updates are documentation-only.
- Python inventory remains 197 methods across 10 files; P1 foundation fixture has 153 assertion call sites and smoke fixture 205. All latest-head Python/Godot test execution remains NOT RUN.


### Exact Python test inventory reconciliation — 2026-12-24

A fresh read-only count of the ten committed `tools/validation/test_*.py` modules at source/test baseline `76f6c8a2bad1d7fd753e5c820e3f00cbaca1d4b3` found **198 `unittest` test methods**. Older 197-method references are historical inventory snapshots and are superseded by this exact count. This is a static declaration count, not an executed test result. Documentation-only reconciliation commits follow this source/test baseline; the Python runner and eight Godot 4.8 SceneTree fixtures remain NOT RUN on that source/test baseline.


### Smoke-test save-artifact preservation hardening — 2026-12-24

- Source review found that the smoke fixture did not preserve `after_zero_save.tmp` and its cleanup could delete original primary/backup files if an initial rename failed.
- Updated `tests/smoke_test.gd` to track original existence and successful moves independently for the primary, temporary and backup artifacts; abort safely on failed moves; remove only test-generated replacements; and restore all successfully moved originals.
- Added a Python source-contract regression for all three artifacts and the non-destructive rollback guards.
- Latest code fix: `2b5d3392df23c9a615d8aab4244dc54036c06504`. Latest test-harness/source-contract update: `0b18b0649344a1811b65a815e956da00d3b0c9c7`.
- Exact static inventory: **200 Python unittest methods across 10 modules**, plus the separate RNG verifier. This is not an execution result. The Python runner and eight Godot 4.8 SceneTree fixtures remain NOT RUN.


### P2 persistence world-identity parity — 2026-12-24

- Python `WorldPersistenceStore.snapshot()` now rejects a mutated persistence-store world ID that differs from its authoritative macro model ID, before checking aggregate/event records. This matches the GDScript `P2WorldPersistence.snapshot()` guard and prevents creation of a snapshot that could only fail during later restore.
- Added a Python regression method and a readiness source-contract assertion; the Godot P2 chunk fixture already covers the mismatched-store identity case. Current `test_p2_chunk_world.py` inventory is 68 methods; the chunk benchmark fixture is 18 methods.
- Current Python inventory is **200 unittest methods across 10 files** plus RNG vectors. Latest-head Python execution remains NOT RUN; Godot 4.8 parser/SceneTree execution remains NOT RUN.
- Latest source commit: `085712c0f77384e63a0ba3beb0f5f60d40c0e3e4`; latest test-source baseline: `b3c56ce4291b54ea530c3de8d184382ff06dc711`.


### Smoke-test restoration failure reporting — 2026-12-24

The smoke fixture's restore helper now returns a success flag, checks each removal/rename operation for the primary, temporary and backup save artifacts, and causes the fixture to exit nonzero if cleanup or restoration fails. The Python source-contract test guards the three removals, three restoration renames and propagated failure status. Latest combined code/test source baseline: `2fbf09eaf58c64d8d2a89b21ef88f5ffb9803171`. The exact 200-method inventory is unchanged; no test execution is claimed.


### Smoke-test save-artifact preservation hardening — 2026-12-24

- The headless smoke harness now preserves all three user save artifacts (primary, temporary and backup) before running. If any preservation step fails, it aborts before loading the main scene and attempts to restore only files it successfully moved.
- Cleanup now removes only test-generated artifacts, restores the original files, verifies any original file that could not be moved is still present, and returns a failure result if any remove/rename/verification step fails. The smoke runner increments failures and exits nonzero instead of silently claiming success when restoration fails.
- Python readiness coverage checks the preserve/restore guards. The current smoke fixture contains **205 direct assertion call sites** and P1 foundation contains **153**; Python inventory remains **200 unittest methods across 10 files** plus RNG vectors. These are source counts only; latest-head Python and Godot execution remain NOT RUN.
- Latest smoke source commit: `2b5d3392df23c9a615d8aab4244dc54036c06504`; latest test-source baseline: `84fdd33c7d8d350d9828287f3d687c4aa97d2779`.
