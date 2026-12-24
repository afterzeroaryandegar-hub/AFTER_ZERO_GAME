# AFTER ZERO — P2 World Time Presentation Adapter Contract

**Status:** Read-only adapter implemented at source level; DB-15 presentation policy and P2-F integration remain OPEN.  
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

The adapter selects no duration, curve shape, dawn/dusk timing, brightness range, lighting color, visibility modifier or threat modifier. The caller must provide those decisions/resources.

## 3. Explicitly open DB-15 choices

- authored Curve resource versus deterministic formula;
- day duration and phase interpretation;
- lighting/visibility readability targets and renderer cost;
- whether presentation-only phase bands are needed by other systems;
- event scheduling integration and gameplay consequences, which remain owned by the relevant P2/P3/P4 contracts.

Night must not become a categorical travel prohibition. No gameplay threat, zombie behavior or community activity formula is implemented by this presentation adapter.

## 4. Validation

The GDScript fixture checks normalized phase, exact delegation to the supplied Curve and fail-closed handling of invalid time/duration/missing Curve. The fixture is authored/read back but NOT RUN. Godot 4.8 parser/runtime, renderer readability and frame-time measurements are NOT RUN. DB-15 and P2-F remain OPEN.
