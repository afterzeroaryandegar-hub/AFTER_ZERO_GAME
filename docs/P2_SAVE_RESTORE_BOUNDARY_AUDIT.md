# AFTER ZERO — P2 Save/Restore Boundary Source Audit

**Status:** P2-A evidence note; source-reviewed, not implemented or runtime-validated  
**Date:** 2026-12-23  
**Scope:** Current P1 `SaveManager`, `SimulationClock`, `SessionController`, and the target P2 persistent-world boundary.

## 1. Source baseline

The following files were fetched from branch `production/p2-persistent-city` at commit `fcc64175fe66a6cc25f0f5744722da5c24a0333c`:

| File | Blob SHA | Observed responsibility |
|---|---|---|
| `scripts/save_manager.gd` | `bdd0e7972c0cefd9f4f0bc810085355d381a097e` | v1-v4 migration to v5, v5 validation, atomic file replacement, P1/MVP capture and restore |
| `scripts/simulation_clock.gd` | `9ab38b466cbaacbbe64402c2a121c8b581592d1a` | Authoritative fixed-step clock and restore/reset/progression methods |
| `scripts/session_controller.gd` | `b1d2a6492d287d7cac7affa286940ee1bc3ea275` | MVP objective and run reset; not a world lifecycle coordinator |
| `project.godot` | `f75dc5c626c66c57bd661660280808329a9ba28e` | Godot 4.8 project, main scene, autoload registration |

This is a static source review only. No Godot parser, import, runtime, test suite, save corruption test, or export was executed.

## 2. Current save format and migration boundary

- `SaveManager.SAVE_VERSION` is 5.
- The normalizer accepts versions 1, 2, 3, 4 and 5, migrates v1→v2→v3→v4→v5, then validates the normalized v5 payload.
- The v5 payload contains player vitals/position, inventory, searched containers, collected pickups, zombie state, safehouse/objective state, `simulation_time_usec`, `simulation_step_remainder_usec`, and P1 survival/injury/infection/treatment/medical snapshots.
- The v5 validator checks field types/ranges and P1 cross-references against simulation time.
- The file writer uses a temporary file, flushes it, rotates the prior save to a backup, then renames the temporary file into place; failure to finalize attempts to restore the prior save.
- Load selects a compatible primary save, otherwise a compatible backup.

P2 must not overload the existing `version` field with unrelated version axes. Keep P1 domain schema, outer save-envelope schema, world schema, generator version, content-catalog version and event-envelope/payload versions explicitly distinct. Do not select a v6 format or physical partition layout until the combined compatibility and migration policy is approved.

## 3. Restore sequence and architectural hazard

Current `load_game` performs these operations after payload validation:

1. Calls `SimulationClock.restore_clock`.
2. Calls `HealthAuthority.restore`.
3. Restores `SurvivalState`.
4. Restores `InjurySystem`.
5. Restores zombie infection.
6. Restores medical state and active treatments.
7. Mutates player hunger/thirst/position.
8. Schedules `_restore_world_state` with `call_deferred`, which later restores inventory, objective state, containers, pickups, contaminated water sources, zombies and safehouse progress.

The code validates the candidate payload before beginning, but the live restore operations are still sequential and the remaining MVP/world state is deferred. This is not a staged all-or-nothing world activation transaction. A successful return from `load_game` also precedes completion of the deferred world restoration.

P2 therefore requires a coordinator-owned staged restore barrier. Candidate data must be decoded, migrated, structurally validated, cross-reference validated and compatibility-checked before any live world mutation. The candidate world should be built/restored off to the side or in a non-simulating staging state; only after every mandatory world and P1 subsystem has acknowledged success may the coordinator atomically publish/activate the candidate and authorize the authoritative clock. On failure, the prior active world and source save/backup must remain recoverable, and a typed failure result must identify the failed stage.

Do not claim literal filesystem/database atomicity for in-memory activation; define the observable guarantee as no partially restored world becoming active or advancing simulation.

## 4. Clock ownership constraints

The current clock stores integer microseconds, advances in one-second fixed quanta, caps catch-up at six steps per frame, uses rates 12/60 for normal/sleep-rest modes, and emergency-pauses on frame stalls over 500 ms or application focus loss. It exposes direct progression, reset and restore methods.

P2 consumers must treat it as the sole authoritative simulation-time source. Event due checks, distant simulation and day/night derivation must consume its time/step signals; they must not maintain competing clocks or wall-clock progression. A single lifecycle coordinator must own permission to reset, restore, pause/unpause and authorize progression. This ownership is not enforced by the current public API and must be enforced by architecture plus automated integration tests.

## 5. Required additional automated fixtures

The following are P2 integration requirements, not tests claimed to exist or to have run:

- **SR-001:** Load a valid v5 save and verify every P1/MVP subsystem reaches the expected state before world activation.
- **SR-002:** Inject failure at each restore stage; verify no partially restored candidate becomes active and the prior active world remains unchanged.
- **SR-003:** Verify `load_game`/restore completion cannot be reported before deferred or staged world restoration has completed.
- **SR-004:** Corrupt the primary save; verify backup selection and preservation of both source artifacts.
- **SR-005:** Interrupt each save replacement step; verify either the previous valid save or the new complete save remains recoverable.
- **SR-006:** Migrate representative v1, v2, v3, v4 and v5 fixtures and compare expected normalized state.
- **SR-007:** Reject unknown required world/generator/content/event versions without silently regenerating or discarding persistent data.
- **SR-008:** Restore clock, world events and entity deadlines together; verify due events do not dispatch before the complete world activation barrier.
- **SR-009:** Verify a failed restore cannot advance the clock or emit simulation steps.
- **SR-010:** Verify repeated restore/activation requests are idempotent and stale async completions cannot activate an obsolete world generation.

## 6. P2-A disposition

This audit strengthens the existing architecture and interface matrix. It does not close P2-A. Remaining decisions include the combined snapshot boundary, migration/compatibility policy, durable event inbox/outbox layout, macro-model persistence, entity ownership transfer, seed/RNG, chunk geometry and city scale. Those decisions remain OPEN until evidence and any required product approval exist.

P0 runtime validation remains OPEN / ENVIRONMENT-BLOCKED. P1 runtime acceptance remains OPEN / NOT ACCEPTED. Godot 4.8 execution and all runtime fixtures remain unverified in this environment.


## Version compatibility policy reference — 2026-12-23

See `docs/P2_VERSION_COMPATIBILITY_POLICY.md` for the proposed fail-closed compatibility matrix, independent version axes, staged migration ordering, generator/catalog compatibility rules, downgrade/backup safeguards and VC-001..VC-012 required fixtures. This is a technical proposal; version retention, old-generator support, quarantine UX and destructive recovery behavior remain open. No runtime validation is claimed.


## Staged coordinator contract — 2026-12-23

See `docs/P2_RESTORE_COORDINATOR_CONTRACT.md` for the implementable lifecycle state machine, participant validate/prepare/commit contract, restore generation tokens, clock/event activation barrier, snapshot protocol, typed failure semantics and RC-001..RC-014 fixtures. This resolves the logical snapshot/restore barrier design for DB-18; it does not claim implementation or runtime validation.


## Current implementation reconciliation — 2026-12-24

This section supersedes the 2026-12-23 source findings in Sections 1–6 where they describe the old sequential/deferred SaveManager path.

- SaveManager now writes schema v7 and embeds the canonical P2 world snapshot. P2WorldPersistence snapshot schema is v5 with required record manifest and integrity validation.
- Load normalizes/migrates and validates the complete payload, begins a generation-scoped coordinator restore, prepares P2 world restore and every P1 participant, resolves current scene-node adapters, and captures a prior-state checkpoint before entering COMMITTING.
- Candidate world state and P1 participants commit synchronously while simulation/world activation are gated. A failed participant invokes reverse-order rollback; failed rollback leaves the world inactive and clock disabled. Successful restore only returns after coordinator completion; startup then composes/streams the initial chunk set and separately marks runtime readiness.
- The prior statement that SaveManager reports success before deferred world restoration is historical and no longer describes the current branch.
- Static/source tests now cover migration versions, restore participant preparation/commit, coordinator lifecycle, rollback, catalog resolution, snapshot manifests, chunk/event durability and startup readiness. The latest Python suite has 199 test methods across 10 files, but has NOT been executed on the current head. Godot fault-injection fixtures and runtime behavior remain NOT RUN.
