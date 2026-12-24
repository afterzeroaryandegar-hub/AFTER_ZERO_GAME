# AFTER ZERO — P2 World Time Presentation Adapter Contract

**Status:** Read-only time adapter, versioned daylight profile and renderer-only presentation adapter are source-complete; visual readability/performance acceptance remains pending.  
**Date:** 2026-12-24  
**Authority:** P2 City & Dynamic World Contract; existing P1 `SimulationClock`.

## 1. Ownership

- `SimulationClock.simulation_time_usec` is the only authoritative gameplay-time source.
- P2 presentation code is read-only. It must not advance, pause, restore or otherwise mutate the clock.
- P2 does not create a wall-clock, offline progression clock or independent gameplay clock.
- Presentation sampling must not alter simulation-step cadence or gameplay outcomes.

## 2. Adapter input/output

`P2WorldTimeAdapter.sample(simulation_time_usec, day_length_usec, presentation_curve)` requires:
- non-negative authoritative simulation time in microseconds;
- an explicit positive day duration in microseconds;
- an explicit caller-owned Godot `Curve`.

It computes `phase_usec = simulation_time_usec % day_length_usec`, normalized phase in [0, 1), and samples the supplied curve. `sample_current` reads the current SimulationClock timestamp and delegates to the same function.

The base adapter remains caller-configurable. `P2WorldTimePresentationConfig` v1 supplies the selected initial 24-hour day and authored normalized curve; `P2WorldTimePresentationController` applies its scalar only to Environment ambient energy and an optional DirectionalLight3D energy.

## 3. Selected DB-15 v1 baseline and remaining boundaries

- The selected baseline is one in-game day per 86,400,000,000 simulation microseconds, with normalized intensity 0.15 at night, 0.50 at dawn/dusk phases 0.25/0.75, and 1.0 at noon phase 0.50.
- The authored Curve is presentation-only. It does not set colors, calibrated luminance, visibility modifiers or threat modifiers.
- P3/P4 own gameplay consequences and domain event consumers; P2 only exposes the authoritative phase/sample.

Night must not become a categorical travel prohibition. No gameplay threat, zombie behavior or community activity formula is implemented by this presentation adapter.

## 4. Validation

The GDScript fixture checks normalized phase, exact delegation to the supplied Curve and fail-closed handling of invalid time/duration/missing Curve. The fixture is authored/read back but NOT RUN. Godot 4.8 parser/runtime, renderer readability and frame-time measurements are NOT RUN. DB-15 v1 is selected and P2-F source implementation is complete.


## Versioned initial daylight presentation baseline — 2026-12-24

The first P2-F visual baseline is now explicit in P2WorldTimePresentationConfig v1:

- One in-game day is 86,400,000,000 simulation microseconds (24 in-game hours), derived from the approved P1 DEC-068 conversion of two real hours to one in-game day.
- The normalized presentation curve uses night ambient 0.15, dawn/dusk 0.50 at phase 0.25/0.75, and noon 1.0 at phase 0.50. The curve is continuous and wraps through the authoritative simulation timestamp.
- These values are presentation scalars only. They do not modify SimulationClock, define threat/visibility gameplay modifiers, prohibit night travel, or imply calibrated renderer luminance.

This is a versioned engineering baseline selected under the delegated P2 decision authority, not a measured art/renderer result. Renderer readability, lighting integration, performance and visual acceptance remain NOT RUN.


## Renderer adapter v1 — 2026-12-24

`P2WorldTimePresentationController.apply` maps the sampled normalized scalar to `Environment.ambient_light_energy` and optional `DirectionalLight3D.light_energy`. `apply_current` samples the authoritative `SimulationClock.simulation_time_usec`; neither function mutates the clock. This is a technical presentation bridge, not final lighting art or a measured readability result.


## Presentation update independence — 2026-12-24

The main-scene bootstrap samples/applies the renderer-only time presentation on its bounded presentation cadence independently of whether the chunk runtime is currently available. Chunk streaming is conditional on an initialized runtime/player, but a chunk activation failure no longer suppresses daylight presentation updates. This is source integration only; renderer behavior remains NOT RUN.


The immutable v1 daylight Curve resource is cached and reused by presentation sampling rather than reconstructed on every renderer update. The adapter remains read-only with respect to simulation time; the cached Curve is an authored presentation resource, not mutable gameplay state.
