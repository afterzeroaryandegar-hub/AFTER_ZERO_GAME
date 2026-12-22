# AFTER ZERO — Stage 3 Exit Review

**Date:** 2026-12-22  
**Stage:** 3 — Technical architecture and technology plan  
**Review status:** **DESIGN COMPLETE — Godot 4.8 validation gate remains open**  
**Authority:** This review audits the existing Stage 3 plan; it does not silently approve an engine, renderer, hardware specification, or production implementation.

## 1. Executive result

The logical architecture and major technical contracts are documented across Sections 1–33 of `TECHNICAL_ARCHITECTURE_PLAN.md`. Godot 4.8 is the approved engine baseline. Compatibility / GL Compatibility is selected as the initial MVP validation renderer. The architecture, MVP boundaries, persistence, content pipeline, graphics-profile policy, performance targets and risk mitigations are now documented. Runtime and benchmark evidence is intentionally separated into the remaining Godot validation gate.

Production is authorized under DEC-065 and proceeds in the approved bounded MVP scope. This review's remaining Stage 3 evidence is a parallel technical workstream, not a blocker that reverses production authorization. Existing implementation and source artifacts are present in `AFTER_ZERO_GAME`; their runtime correctness is not implied by their presence.

## 2. Exit-criteria audit

| Stage 3 exit criterion | Current evidence | Status | Required closure evidence |
|---|---|---|---|
| Engine recommendation separated from final selection and accepted | Godot 4.8 is the approved MVP engine baseline under the current production decisions | **APPROVED FOR MVP** | Keep the exact 4.8 baseline and validate the toolchain; any engine change requires a new decision |
| Renderer baseline selected and recorded | Compatibility / GL Compatibility selected for the initial MVP validation baseline; not represented as benchmark-proven | **DESIGN DECISION COMPLETE** | Godot validation must confirm suitability; change only if measured evidence requires it |
| Logical architecture, scene ownership, data flow and system boundaries documented | Sections 5, 12, 29 and 31 plus final baseline addendum | **COMPLETE FOR MVP** | Runtime behavior is verified in the Godot gate |
| MVP world, navigation, interiors and persistence approach defined | Sections 6, 13–16 and 28–30 | **DEFINED / PROPOSED** | Confirm remaining product-facing save/time/pause semantics; validate engine APIs later |
| Graphics profiles and Auto-Detect mapped without invented thresholds | Four tiers, scalable setting groups, user-confirmed conservative Auto-Detect; numeric thresholds explicitly deferred to measurements | **DESIGN COMPLETE** | Measure and tune during Godot exported-build validation |
| Zero-cost tools and content formats selected with license checks | Godot 4.8, Blender and glTF/GLB adopted as the MVP baseline; per-asset provenance/license check mandatory | **DESIGN COMPLETE** | Verify imports and individual asset rights as assets enter production |
| Risks, mitigations and deferred decisions recorded | Sections 9, 22–33 | **DEFINED** | Carry open items into approved ADRs and later implementation tasks |
| Production authorization and scope control | DEC-065 and `docs/PRODUCT_SCOPE.md` authorize bounded MVP production while remaining management/technical work continues | **AUTHORIZED** | Keep implementation within approved MVP; no scope expansion without approval |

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
2. Preserve Godot 4.8 as the approved MVP engine baseline; validate the installed build and toolchain when the development environment is available.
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

**Stage 3 design is COMPLETE.** Godot 4.8 and Compatibility are the selected MVP validation baseline. No performance pass is claimed. The only remaining technical gate is actual Godot 4.8 import/parser, runtime, smoke, Windows export and exported-build performance validation. This is a verification gate, not an open architecture-planning stage.



## Addendum — DEC-064 resolution flexibility (2026-12-22)

The minimum laptop does not have a mandatory 1080p requirement. A lower output resolution and/or render scale is acceptable if required to meet the unchanged 40 FPS floor / 50 FPS preferred target with acceptable visual quality. The exact resolution is deliberately left open until representative exported-build benchmarks can compare candidates. This does not close Stage 3, select a renderer, approve an engine, or authorize production implementation.




## Addendum — production authorization and Godot baseline — 2026-12-22

The user explicitly authorized production to begin from the current state, without waiting for remaining management stages. This supersedes the earlier blanket restriction against implementation before all stages are complete. The bounded MVP production workstream is active.

Godot 4.8 is the approved engine baseline for the MVP. The project is configured for Godot 4.8 and uses Compatibility rendering provisionally. This does not close Stage 3: local import/launch, final renderer suitability, exported build, laptop performance, and the 40–50 FPS acceptance target remain unverified. No benchmark pass is claimed.

## Final closure addendum — 2026-12-23

Stage 3's non-runtime exit criteria are closed by the final baseline recorded in `TECHNICAL_ARCHITECTURE_PLAN.md`: Godot 4.8 engine, Compatibility validation renderer, bounded MVP architecture, schema-v4 persistence boundary, Blender/glTF content pipeline, four graphics profiles with user-confirmed Auto-Detect, DEC-062/063/064 hardware and performance policy, and documented risks/mitigations.

**Stage 3: DESIGN COMPLETE.** The only remaining technical work is Godot 4.8 validation. Import/parser, scene launch, 154 smoke assertions, save/migration runtime, Windows export and minimum-target performance remain **NOT RUN / NOT VERIFIED**. No result is presumed.
