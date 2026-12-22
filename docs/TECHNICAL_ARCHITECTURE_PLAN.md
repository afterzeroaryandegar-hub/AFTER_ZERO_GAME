# AFTER ZERO — Technical Architecture and Technology Plan

**Status:** Draft — Stage 3 in progress.  
**Decision state:** Godot 4.8 is the preferred engine candidate, not yet a final approved engine decision. Renderer is deliberately unselected.  
**Scope authority:** Approved product scope in `docs/PRODUCT_SCOPE.md` and decision register DEC-008–DEC-060 in the legacy repository.

## 1. Architecture objectives

The architecture must support the approved Windows PC, single-player, fully offline, stylized 3D isometric survival MVP while keeping the longer-term product direction technically assessable.

Primary constraints:
- Real project cost remains zero; no paid API, subscription, credits, cloud runtime, or mandatory paid service.
- The MVP is a compact, connected neighborhood with a short repeatable survival loop, not the full seed-generated city.
- Keep the clean 3D rebuild independent from the legacy 2D project. Historical code is reference material only.
- Preserve the approved six-need product design, but the MVP initially exposes hunger and thirst; other needs are not silently deleted.
- No implementation, engine scaffold, or production asset creation until all management stages 0–8 are complete and the production plan is approved.
- Renderer, minimum hardware, FPS targets, and final asset pipeline remain open pending evidence.

## 2. Engine candidates

### 2.1 Godot 4.8 — preferred candidate

Evidence:
- Godot 4.8 is listed by the official project as the latest stable release, published 2026-12-10.
- Godot is MIT-licensed, free for commercial use, and does not impose engine royalties.
- Godot supports both 2D and 3D development and offers three renderer paths: Forward+, Mobile, and Compatibility.

Advantages for AFTER ZERO:
- Strong fit for a zero-cost, source-available, small-team workflow.
- No engine revenue royalty or per-seat subscription.
- Integrated scene/node system, scripting, physics, animation, UI, resource system, and export pipeline.
- A prior Godot project exists in Git history, which provides familiarity and historical design context; it is not a reason to reuse its 2D code.
- The Windows-only MVP avoids requiring a mobile renderer or mobile input stack in the first delivery.

Risks to validate:
- 3D building interiors, roof cutaway/visibility, large prop density, zombie navigation, and shadow/lighting cost need a focused architecture review.
- Renderer choice must be based on the actual target hardware and visual requirements, not assumptions.
- The engine's 3D feature set and performance must be proven against the approved art direction with a representative test scene after the production gate.

Official references:
- https://godotengine.org/
- https://docs.godotengine.org/en/stable/about/introduction.html
- https://docs.godotengine.org/en/stable/about/faq.html
- https://docs.godotengine.org/en/stable/about/release_policy.html
- https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html

### 2.2 Unreal Engine 5.9 — technically capable, not preferred

Advantages:
- Mature high-end 3D rendering, animation, environment, and profiling toolchain.
- Access to source code and no upfront engine seat fee for game developers under the standard game license.

Cost/licensing risk:
- The current standard game license applies a 5% royalty to lifetime gross revenue attributable to the product above the first USD 1 million; Epic Games Store revenue is royalty-free under the published terms.
- This does not create an immediate development charge, but it introduces a future revenue-linked cost and reporting obligation. That is less aligned with the project's strict cost-zero preference than MIT-licensed Godot.

Production risk:
- Larger editor/toolchain footprint and higher content/technical complexity than the MVP requires.
- Higher risk of spending the one-month MVP window on pipeline and optimization work rather than validating the core loop.

Official reference:
- https://www.unrealengine.com/license
- https://www.unrealengine.com/news/whats-changing-in-the-unreal-engine-eula-with-5-9

### 2.3 Unity 6 — viable but less aligned

Advantages:
- Mature 3D engine and broad ecosystem.
- Unity Personal is currently free for eligible individuals and organizations under the published USD 200,000 revenue/funding threshold over the relevant 12-month period.

Risks:
- Proprietary license and eligibility conditions; the project must continuously remain within the applicable Personal tier.
- Third-party package, service, and asset licensing must be checked individually.
- No clear advantage over Godot for this constrained offline MVP that offsets the licensing and ecosystem dependency.

Official references:
- https://unity.com/products
- https://unity.com/legal/editor-terms-of-service/software

### 2.4 Open 3D Engine (O3DE) — open-source but high setup risk

Advantages:
- Apache 2.0 default licensing with an optional MIT license path.
- Modular 3D engine with renderer, editor, animation, physics, and native build tooling.

Risks:
- CMake/native toolchain and editor setup add substantial onboarding and build complexity.
- Its capabilities are broader than the current MVP needs; the integration/maintenance cost is not justified without a demonstrated technical requirement Godot cannot meet.
- Third-party component licenses still require review.

Official references:
- https://o3df.org/about/faq/
- https://docs.o3de.org/docs/welcome-guide/features-intro/
- https://github.com/o3de/o3de/blob/development/LICENSE.txt

## 3. Current engine recommendation

**Preferred candidate: Godot 4.8.**

Rationale:
1. It best satisfies the zero-cost requirement with a permissive MIT license and no engine royalty.
2. It is a current stable release and supports 3D Windows PC development.
3. It has sufficient integrated systems to build the proposed compact MVP without introducing a large external toolchain.
4. The MVP does not require photorealistic rendering or the full high-end feature set that would justify the cost/complexity trade-offs of Unreal.
5. Unity Personal and O3DE remain technically viable alternatives, but their current licensing/toolchain trade-offs are less favorable for this project.

This is a technical recommendation, not yet a final engine approval. The engine choice must be recorded as a formal decision only after the remaining Stage 3 feasibility review and user acceptance. No project scaffold or code has been created.

## 4. Renderer evaluation — intentionally open

Godot 4.8 provides:
- **Forward+:** most advanced renderer, aimed primarily at desktop hardware; supports advanced 3D rendering features.
- **Mobile:** reduced feature set, designed for efficient rendering on newer mobile and desktop hardware.
- **Compatibility:** broadest support for older hardware, using the OpenGL path, with a more limited feature set.

Initial evaluation hypotheses:
- Forward+ is the first renderer to assess for the approved stylized 3D Windows PC target.
- Compatibility should be included in the feasibility comparison if low-end hardware reach is a priority.
- Mobile is not automatically required because Android is outside the approved current production scope.

No renderer is selected in this document. Compare the three against the target visual scene, roof/interior visibility, shadow needs, vegetation/prop density, GPU compatibility, memory use, and frametime on representative hardware. The final renderer must be selected before production implementation and recorded as an ADR.

Official reference:
- https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html

## 5. Proposed logical game architecture

The following is a proposed separation of responsibilities, not an implementation specification yet.

| Domain | Responsibility | MVP boundary |
|---|---|---|
| Game bootstrap/session | Start, pause, resume, restart, session state | Required |
| Player controller | 3D movement, camera-relative input, interaction intent, health feedback | One playable character |
| Camera/presentation | Elevated oblique/isometric view, camera bounds, occlusion/readability rules | One stable camera configuration |
| World sample | Compact connected neighborhood, navigation surfaces, buildings and readable interiors | Small authored or controlled sample; no full city generator |
| Interaction system | Focus/selection, range/visibility checks, interactable contract | Doors/containers/resource points |
| Resource/inventory | Small resource catalog, search/collect/consume, capacity if required by approved design | Limited item set |
| Zombie AI | Perception, investigate, pursue, attack, disengage/death | One baseline archetype |
| Survival | Need state, thresholds, warnings, consumption | Hunger and thirst exposed first |
| Shelter/community proof | Safe return point and one minimal progression outcome | No full settlement simulation |
| Persistence | Versioned save data, validation, atomic write, backup and recovery | Save the MVP's required state only |
| UI/localization | HUD, interaction prompts, warnings, pause/settings, Persian/English support | Minimal clear interface |
| Audio | Event-driven SFX and ambient layers | Small licensed/original prototype set |
| Settings/performance | Graphics profiles and user-confirmed recommendations | Design hooks; values require benchmarks |

Architecture principles:
- Keep gameplay rules independent from scene presentation and UI.
- Prefer small, cohesive systems with explicit ownership and stable interfaces over a single large world/player script.
- Use data-driven Resources/configuration for static definitions where it improves iteration; do not introduce abstraction without a current MVP need.
- Use signals/events for cross-system notifications where direct references would create unnecessary coupling.
- Keep runtime state separate from static definitions and from save serialization.
- Keep persistent IDs stable for any world object whose state must survive save/load.
- Avoid network, server, cloud, multiplayer, and cross-platform input infrastructure in the MVP.

## 6. MVP world and persistence strategy

Recommended product-level implementation direction:
- One compact, connected neighborhood, deliberately bounded and authored/controlled for the first playable sample.
- A single active world scene or a small number of explicit sub-scenes; do not build production-scale chunk streaming for the MVP.
- Use modular building pieces and reusable props, but do not promise full building destruction.
- Keep exterior/interior transitions and roof visibility as explicit UX/technical design questions; prove readability before expanding content.
- Store only state required by the MVP: player state, relevant need values, inventory/resources, consumed/searchable world objects, zombie state needed for persistence, and the minimal shelter progression outcome.
- Design a versioned save schema from the beginning. Validate data before applying it to runtime state; use atomic writes and a recoverable backup. Do not copy the legacy SaveSystem implementation.

Detailed coordinate system, scene boundaries, indoor navigation, save schema, and whether any small local streaming is necessary remain to be decided after architecture decomposition.

## 7. Rendering, performance, and scalability strategy

- The four approved quality profiles remain Low / Medium / High / Ultra, with Auto-Detect recommending a conservative profile and requiring user confirmation before applying.
- The profile must scale rendering fidelity and cost only; it must not change gameplay rules, zombie/NPC simulation counts, or survival behavior.
- Candidate scalable settings: render scale, texture quality, shadows, lighting/AO, geometry/LOD, vegetation/environment clutter, particles/effects, post-processing, and filtering.
- Use occlusion/frustum culling, LOD, visibility ranges, and restrained material/shader complexity where appropriate.
- Do not set numerical FPS, hardware minimum, draw-call, memory, or scene-density budgets until the representative test scene and target hardware class are defined.
- Benchmark FPS, 1% lows, frametime, CPU/GPU load, and memory; stable frametime and no crashes/out-of-memory take priority over peak FPS.

## 8. Content and toolchain direction

Proposed tools for later evaluation:
- Godot 4.8 as preferred engine candidate.
- Blender for original 3D modeling, UVs, rigging, and animation if required.
- glTF/GLB as the preferred interchange format for 3D scene/asset handoff, subject to Godot import validation.
- Git/GitHub for source control and review.
- Image/audio assets must have a documented source and license; original assets are preferred.

Do not carry over the old MPFB2-to-pixel-art pipeline as the production pipeline. Its output direction and validation target conflict with the approved stylized 3D target. Any asset-generation tool must be reviewed for cost, license, export quality, and reproducibility before adoption.

## 9. Technical risks requiring closure in Stage 3

1. 3D camera readability across streets, roofs, interiors, and close combat.
2. Roof hiding/cutaway strategy and indoor/outdoor occlusion.
3. Zombie navigation and perception in dense urban spaces.
4. Save/load ownership for persistent world objects and interior state.
5. Renderer compatibility and performance on the intended Windows hardware range.
6. Modular building construction and the limited, approved MVP interaction scope.
7. Zero-cost 3D asset pipeline and license provenance.
8. Performance consequences of shadows, vegetation, props, and post-processing.

## 10. Stage 3 exit criteria

Stage 3 can close only when:
- engine recommendation and final engine selection are clearly separated and accepted;
- renderer is selected with evidence and recorded in an ADR;
- logical architecture, scene ownership, data flow, and system boundaries are documented;
- MVP world representation, navigation, interiors, and persistence approach are defined;
- graphics profile and Auto-Detect strategy are mapped to measurable settings without inventing unsupported hardware thresholds;
- zero-cost tools and content formats are selected with license checks;
- technical risks, mitigations, and any deferred decisions are recorded;
- no implementation has started before the full 0–8 stage gate and production-plan approval.

## 11. Current decision log

- Preferred engine candidate: Godot 4.8 — **RECOMMENDED, NOT YET APPROVED**.
- Renderer: **OPEN — no selection made**.
- World/chunk architecture: **OPEN — MVP does not require production-scale streaming**.
- Save schema and scene/system boundaries: **PROPOSED — require further Stage 3 design**.
- Blender/glTF content pipeline: **PROPOSED — license and import validation required**.
- Runtime tests, profiling, and hardware benchmarks: **NOT RUN**.
