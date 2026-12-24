---
name: afz-performance-evidence
description: Plan and evaluate controlled AFTER ZERO performance investigations without inventing targets or changing gameplay quality to improve measurements.
---

# AFTER ZERO Performance Evidence

## Before measuring

- Identify the concrete suspected bottleneck and the affected subsystem.
- Record Godot build, platform, hardware, renderer, resolution, settings, seed, workload, warm/cold state and sample count when available.
- Use identical workloads and comparable environments for before/after measurements.
- Keep import time, first-load time, generation, streaming, simulation, rendering submission and GPU time distinct.
- Do not claim whole-game FPS improvement from a narrow subsystem timer.

## Intervention rules

- Optimize only after evidence identifies a bottleneck.
- Preserve gameplay rules, authored content, visual quality and persistence behavior.
- Do not lower draw distance, density, fidelity or simulation quality without explicit user intent and an approved decision.
- Record memory, latency and tail-cost trade-offs, not just averages.
- Keep raw samples and reproducible fixture metadata with the report.

## Project guardrails

- DB-17 fixture multipliers are comparative test inputs, not production density or world-scale decisions.
- Do not use unapproved world dimensions, density targets or hardware assumptions.
- If the required engine or target-device measurement was not run, report the result as unmeasured rather than estimated.
