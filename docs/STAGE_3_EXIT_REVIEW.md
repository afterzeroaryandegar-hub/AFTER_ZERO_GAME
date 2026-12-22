# AFTER ZERO — Stage 3 Exit Review

**Date:** 2026-12-22  
**Stage:** 3 — Technical architecture and technology plan  
**Review status:** **BLOCKED — exit criteria not yet satisfied**  
**Authority:** This review audits the existing Stage 3 plan; it does not silently approve an engine, renderer, hardware specification, or production implementation.

## 1. Executive result

The logical architecture and major technical contracts are documented across Sections 1–33 of `TECHNICAL_ARCHITECTURE_PLAN.md`. The stage cannot honestly be closed yet because the engine has not been formally approved, the renderer has not been selected through a controlled comparison, the target player hardware floor and numerical performance gates remain open, and engine-specific validation has not been run.

No game implementation, scaffold, production asset, build, or export has been created. This is compliant with the project-wide 0–8 production gate.

## 2. Exit-criteria audit

| Stage 3 exit criterion | Current evidence | Status | Required closure evidence |
|---|---|---|---|
| Engine recommendation separated from final selection and accepted | Godot 4.8 is the documented preferred candidate; no final engine approval recorded | **NEEDS APPROVAL** | Explicit engine decision after compatibility/toolchain review |
| Renderer selected with evidence and recorded in an ADR | Compatibility, Mobile and Forward+ comparison protocol exists; no representative benchmark run | **BLOCKED** | Same benchmark scene and exported build on representative target hardware; measured visual/performance results; renderer ADR |
| Logical architecture, scene ownership, data flow and system boundaries documented | Sections 5, 12, 29 and 31 | **DEFINED / PROPOSED** | Resolve remaining Godot-specific mapping during implementation planning after engine approval |
| MVP world, navigation, interiors and persistence approach defined | Sections 6, 13–16 and 28–30 | **DEFINED / PROPOSED** | Confirm remaining product-facing save/time/pause semantics; validate engine APIs later |
| Graphics profiles and Auto-Detect mapped without invented thresholds | Section 18; Low/Medium/High/Ultra and user-confirmed Auto-Detect direction | **PARTIALLY DEFINED** | Actual settings, capability detection and thresholds require renderer and hardware evidence |
| Zero-cost tools and content formats selected with license checks | Godot 4.8 candidate; Blender/glTF remains a candidate, not adopted; provenance rules in Sections 19 and 32 | **PARTIALLY DEFINED** | Confirm tool versions, formats, license/commercial-use compatibility, and local import/export workflow |
| Risks, mitigations and deferred decisions recorded | Sections 9, 22–33 | **DEFINED** | Carry open items into approved ADRs and later implementation tasks |
| No implementation before full 0–8 gate and production-plan approval | Current repository remains documentation-only | **COMPLIANT** | Continue to preserve the gate |

## 3. Version and workstation evidence

The official Godot Windows download page lists Godot 4.8 dated 10 December 2026. The versioned 4.8 system-requirements documentation states that the native editor minimum for a simple project is 4 GB RAM and recommends 8 GB; exported-project requirements are separate and vary substantially with project scope, renderer, resolution and settings.

The known development laptop has 4 GB RAM (3.8 GB usable), an Intel Core i3-1005G1 and integrated Intel UHD graphics on Windows 10 Pro. It is therefore at the documented editor RAM minimum for a simple project, below the recommended editor RAM, and is not a representative mainstream player-target benchmark machine. No conclusion about shipped-game minimum specifications can be inferred from this workstation.

Official references:
- Godot 4.8 Windows release/download page: https://godotengine.org/download/windows/
- Godot 4.8 system requirements: https://docs.godotengine.org/en/4.8/about/system_requirements.html
- Godot 4.8 renderer overview and selection guidance: https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html

## 4. Renderer decision — deliberately not guessed

Official Godot guidance distinguishes:
- **Forward+:** broadest advanced desktop rendering feature set; intended for newer hardware and 3D.
- **Mobile:** reduced feature set and simpler-scene performance orientation; supports desktop as well as mobile.
- **Compatibility:** broadest support for older/low-end hardware, with a different feature and scaling trade-off.

These descriptions are not a performance benchmark for AFTER ZERO. The primary audience is mainstream/mid-range Windows PC at 1080p, but numerical minimum/recommended CPU, GPU, RAM, VRAM and frame-time targets are still open. The developer laptop is not a substitute for that target class.

Therefore:
- Renderer remains **OPEN**.
- No renderer ADR is approved.
- No FPS, 1% low, frametime, RAM or VRAM pass threshold is invented.
- The existing controlled comparison protocol in Section 27 remains the required evidence path.
- If representative target hardware cannot be made available at zero cost, that constraint must be recorded; it must not be hidden by claiming a benchmark passed.

## 5. Remaining Stage 3 closure actions

1. Confirm the exact Godot 4.8 build already installed on the development laptop and verify that the editor launches reliably under the available memory conditions. This is a workstation-feasibility check, not a player-target benchmark.
2. Confirm whether the user approves Godot 4.8 as the project engine after reviewing its trade-offs and the local workstation constraint.
3. Identify a zero-cost way to access at least one representative mainstream 1080p Windows PC for renderer comparison; do not assume cloud hardware or paid services.
4. Run the same representative benchmark scene and exported build across candidate renderers on that hardware; record drivers, API, settings, warm-up, repeated measurements, memory and visual captures.
5. Approve numerical player hardware and performance acceptance targets from measured evidence.
6. Close remaining technical choices: save trigger/player-facing policy, pause/focus/quit behavior, exact engine mapping, graphics settings, content toolchain and diagnostics retention defaults.
7. Record final engine and renderer decisions in explicit ADRs, then perform a complete Stage 3 exit review.

## 6. Validation status

| Validation | Status |
|---|---|
| Official Godot 4.8 version/system-requirements/renderer documentation reviewed | **REVIEWED** |
| Local installed Godot version confirmed | **NOT RUN** |
| Editor launch/stability on the development laptop | **NOT RUN** |
| Vulkan/OpenGL driver capability on the development laptop | **NOT RUN** |
| Benchmark scene built | **NOT BUILT** |
| Representative mainstream target hardware identified/available | **NOT IDENTIFIED** |
| Renderer exports and controlled comparison | **NOT RUN** |
| Runtime, save/load, import/export, performance and memory tests | **NOT RUN** |

## 7. Gate decision

**Stage 3 remains IN PROGRESS / BLOCKED.** This review does not authorize Stages 4–8 to start out of order, and it does not authorize implementation. Once the listed technical evidence and approvals are available, Stage 3 can be closed with a defensible decision record. Stages 4–8 then proceed sequentially.



## Addendum — DEC-064 resolution flexibility (2026-12-22)

The minimum laptop does not have a mandatory 1080p requirement. A lower output resolution and/or render scale is acceptable if required to meet the unchanged 40 FPS floor / 50 FPS preferred target with acceptable visual quality. The exact resolution is deliberately left open until representative exported-build benchmarks can compare candidates. This does not close Stage 3, select a renderer, approve an engine, or authorize production implementation.




## Addendum — production authorization and Godot baseline — 2026-12-22

The user explicitly authorized production to begin from the current state, without waiting for Stages 4–8 to be completed. This supersedes the earlier blanket restriction against implementation before all stages are complete. Stages 4–8 remain outstanding and may continue in parallel.

The user confirmed Godot 4.8 is installed. The first prototype project is configured for Godot 4.8 and uses Compatibility rendering provisionally. This does not close Stage 3: local import/launch, renderer suitability, exported build, laptop performance, and the 40–50 FPS acceptance target remain unverified. No benchmark pass is claimed.
