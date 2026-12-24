# AFTER ZERO — Technical Architecture and Technology Plan

**Status:** Stage 3 design complete — Godot validation gate remains open.  
**Decision state:** Godot 4.8 is the approved MVP engine baseline (DEC-066); Compatibility is a provisional configured validation candidate only. Final renderer selection remains OPEN pending benchmark evidence.  
**Scope authority:** Approved product scope in `docs/PRODUCT_SCOPE.md` and decision register DEC-008–DEC-060 in the legacy repository.

## 1. Architecture objectives

The architecture must support the approved Windows PC, single-player, fully offline, stylized 3D isometric survival MVP while keeping the longer-term product direction technically assessable.

Primary constraints:
- Real project cost remains zero; no paid API, subscription, credits, cloud runtime, or mandatory paid service.
- The MVP is a compact, connected neighborhood with a short repeatable survival loop, not the full seed-generated city.
- Keep the clean 3D rebuild independent from the legacy 2D project. Historical code is reference material only.
- Preserve the approved six-need product design, but the MVP initially exposes hunger and thirst; other needs are not silently deleted.
- Under DEC-065, controlled production is authorized within the approved scope before management stages 4–8 are complete; those stages continue in parallel where useful. Unresolved decisions, review, validation and acceptance gates remain binding.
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

The Godot 4.8-specific renderer comparison and current recommendation status are maintained in Section 17. The initial hypotheses below are superseded: Forward+ is not automatically the first choice, and Mobile is not automatically low-end simply because of its name.

- Compatibility: broadest older-hardware reach through OpenGL; suitable for stylized 3D if its reduced advanced-effect set is compatible with the intended art direction.
- Mobile: reduced feature set and medium rendering cost, but requires a modern RenderingDevice-capable graphics API.
- Forward+: full rendering feature set and higher base rendering cost; use only if the visible quality gain justifies the hardware reach and performance trade-off.

No renderer is selected. All three remain in the controlled comparison until player hardware classes and representative visual/performance acceptance criteria are approved. The renderer is a project-level decision; Low/Medium/High/Ultra are quality presets within the selected renderer, not separate renderers.

Version-pinned official reference:
- https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html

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
- controlled production is authorized under DEC-065 within the approved scope; stages 4–8 remain required management work and do not form a blanket production blocker.

## 11. Current decision log

- Engine baseline: Godot 4.8 — **APPROVED for the MVP under DEC-066**.
- Final renderer: **OPEN**; Compatibility is only the provisional configured validation candidate and is not benchmark-approved as the final renderer.
- World/chunk architecture: **OPEN — MVP does not require production-scale streaming**.
- Save schema and scene/system boundaries: **PROPOSED — require further Stage 3 design**.
- Blender/glTF content pipeline: **PROPOSED — license and import validation required**.
- Runtime tests, profiling, and hardware benchmarks: **NOT RUN**.

## 12. Detailed scene ownership and runtime boundaries (proposed)

The scene tree should make ownership explicit and avoid a monolithic world controller. A candidate composition is:

```text
GameRoot
├── SessionController
├── WorldRoot
│   ├── Environment
│   ├── NavigationRoot
│   ├── DistrictBlockout
│   ├── BuildingInstances
│   ├── RuntimeWorldObjects
│   └── ZombiePopulation
├── PlayerRoot
│   ├── CharacterBody3D
│   ├── CollisionShape3D
│   ├── VisualRig
│   ├── InteractionProbe
│   └── CameraRig
├── UIRoot
└── AudioRoot
```

Ownership rules:
- SessionController owns run lifecycle, pause state, new/load/restart transitions and high-level save orchestration; it does not own individual gameplay rules.
- WorldRoot owns loaded world instances and world-level registries. It does not become the owner of player inventory or UI state.
- PlayerRoot owns movement, local health presentation and player-local interaction intent. Survival values and inventory data should live in focused components/services with explicit APIs.
- Each interactable world object owns its own runtime state and stable persistent ID. A WorldStateRegistry indexes persistable objects by ID and delegates serialization to the owning object.
- UI reads state and emits player intents; it does not directly mutate gameplay internals.
- Static definitions (item definitions, zombie archetype tuning, interaction metadata) remain separate from mutable run state.
- Avoid global singletons for ordinary gameplay objects. A small session-level service locator/autoload may be justified for save coordination or settings, but its responsibilities must remain narrow.

Candidate scene boundaries: one main session scene, one reusable player scene, one reusable zombie scene, reusable interactable scenes, and a small set of authored building/block scenes. Keep interiors as separately owned sub-scenes only where they materially simplify visibility, navigation, or persistence.

## 13. Camera, visibility, and interior readability (proposed)

- Use a perspective or orthographic camera only after a visual blockout comparison. For a stable isometric presentation, orthographic is the leading hypothesis because it avoids perspective scale changes; it is not yet approved.
- Camera rotation and zoom should be constrained to a small, deliberate range if free rotation harms spatial orientation or building readability.
- Use a camera-relative movement basis, projected onto the ground plane, so input direction remains consistent with the view.
- Do not rely on transparent roofs as the default occlusion solution. Prefer deterministic room/building visibility groups: when the player enters or is occluded by a building, hide or fade only the roof/upper wall pieces that obstruct the player and relevant threats.
- Visibility transitions must preserve gameplay readability: the player, nearby threats, doors, lootable containers and interaction targets must remain visible. Avoid hiding entire buildings if that conceals threats or breaks spatial context.
- Interior/exterior navigation should use explicit connected navigation regions/portals. Doors may control traversability; do not assume visual door state automatically updates navigation.
- Prototype one representative building with an exterior approach, door, one interior room, roof/upper-wall occlusion and one zombie path before scaling building content.
- Godot's renderer-specific occlusion and culling behavior must be verified against the chosen renderer; frustum culling alone does not solve hidden streets/buildings in dense blocks.

## 14. Zombie navigation and perception (proposed)

Baseline MVP AI should be deterministic, explainable and inexpensive:
1. Idle/patrol or dormant.
2. Detect player using bounded perception checks (distance plus field-of-view and line-of-sight where appropriate).
3. Investigate the last known stimulus position (visual or audio).
4. Pursue using navigation path queries.
5. Attack only inside a validated range/telegraph window.
6. Lose target, search briefly, then disengage/return to a low-cost state.

Implementation boundaries:
- ZombieActor owns local state machine, movement and attack execution.
- Perception logic produces observations/events; it does not directly change player health or inventory.
- A lightweight world stimulus service may publish noise events with position, radius/strength and lifetime. The zombie decides whether the event is relevant.
- Use NavigationRegion3D/NavMesh for walkable ground and NavigationAgent3D only as a helper, not as the owner of the AI state machine.
- Keep navigation regions separated by floor/interior where needed. Door/portal traversal must be explicit and tested; stairs/ramps need representative geometry tests.
- Repath on target movement thresholds or state changes, not blindly on every frame. Use staggered perception/navigation update intervals for groups.
- MVP population should be capped by a measured budget. Off-screen zombies may use simplified decision updates, but must not teleport or violate player-visible cause and effect.
- Avoid full crowd simulation, dynamic building destruction navigation rebuilds, and advanced group tactics in the MVP.

Godot documentation identifies NavigationRegion3D as the traversable region used by NavigationAgent3D and describes region connection requirements; NavigationAgent3D path updates and avoidance behavior need to be implemented according to the engine documentation and verified in a prototype.

## 15. Interaction and world-object persistence contract (proposed)

A world interactable should expose a narrow contract:
- stable_id (unique within the save namespace);
- interaction eligibility (range, visibility/line-of-sight, state);
- interaction prompt/category;
- perform_interaction(actor_context);
- capture_persistent_state() and apply_persistent_state(data).

Examples include a door, searchable container, resource node and shelter station. The player interaction probe selects a candidate; the interactable validates the request again when activated. This prevents UI focus from becoming authority over game state.

Stable ID rules:
- IDs must be authored or deterministically generated from stable scene identity; never derive them from runtime node order or transient instance IDs.
- Duplicate IDs in a loaded world are a validation error, not silently overwritten.
- Save only objects whose mutable state affects future gameplay (e.g. looted container, opened/locked door, consumed resource, destroyed/disabled MVP object).
- Static props with no mutable gameplay state do not need save records.

## 16. Save data model and recovery strategy (proposed)

Use a versioned, explicit save envelope. JSON is a reasonable initial interchange/debug format for a small offline MVP, but final serialization format should be selected after a size/robustness check.

Candidate logical schema:

```json
{
  "schema_version": 1,
  "game_build": "development",
  "save_id": "stable-save-slot-id",
  "saved_at_utc": "ISO-8601 timestamp",
  "session": {
    "world_seed": 0,
    "elapsed_game_time": 0,
    "day_index": 1
  },
  "player": {
    "world_position": [0.0, 0.0, 0.0],
    "world_rotation_y": 0.0,
    "health": 100.0,
    "needs": {"hunger": 0.0, "thirst": 0.0},
    "inventory": []
  },
  "world_objects": [
    {"stable_id": "building_a/container_01", "type": "searchable_container", "state": {}}
  ],
  "zombies": [],
  "shelter": {"progress_state": "initial"}
}
```

This is a conceptual schema, not a final field/unit definition. Before implementation, define value ranges, units, nullability, required/optional fields, maximum collection sizes and validation policy.

Save transaction:
1. Collect a consistent snapshot from session/player/world registries on the main game thread.
2. Validate IDs, numeric ranges, schema version and required fields before writing.
3. Serialize to a temporary file in the same save directory.
4. Flush/close and verify the temporary file can be read and parsed.
5. Replace the primary save using a platform-safe rename/replace strategy; do not assume rename semantics without Windows testing.
6. Preserve one previous known-good backup. Rotate backup only after the new primary is validated.
7. On load, validate primary; if invalid, try the backup and report recovery to the user. Never silently load partial or malformed state.
8. Apply loaded data in dependency order: session/world identity, world object registry, player state, zombie state, shelter progression, then UI refresh.
9. If a save schema is newer than the running build, refuse destructive downgrade and explain the incompatibility.

Migration:
- Keep one migration function per schema version transition (v1→v2 etc.).
- Migrations operate on parsed data before runtime application.
- Preserve the original file until the migrated save is successfully written and verified.
- Test missing keys, extra keys, wrong types, out-of-range numbers, duplicate IDs, truncated files, interrupted writes and backup recovery.

Save ownership:
- Session layer owns transaction lifecycle and slot metadata.
- Each domain serializes only its own data.
- World registry coordinates persistent world-object records.
- UI never writes save files directly.
- Do not copy the legacy SaveSystem implementation; reuse only general integrity principles after independent design and testing.

## 17. Renderer decision matrix and current recommendation status

The Godot 4.8 version-pinned official renderer documentation was reviewed on 2026-12-22.

| Criterion | Compatibility | Mobile | Forward+ |
|---|---|---|---|
| Graphics API | OpenGL | Vulkan / Direct3D 12 / Metal | Vulkan / Direct3D 12 / Metal |
| Hardware reach | Broadest; older/low-end hardware | Requires RenderingDevice-capable newer hardware | Requires RenderingDevice-capable newer hardware |
| 3D feature set | Core 3D | Most rendering features, with limits | Full renderer feature set |
| Base rendering cost | Low base cost; scaling cost can rise | Medium base and scaling cost | Highest base cost; scales better with many lights |
| Strengths | Broad compatibility; core 3D, SSAO, glow, MSAA 3D | Middle feature/performance balance | Advanced lighting, GI, volumetric fog, SSR, TAA/FSR2 and compute |
| Main risk | Some advanced effects unavailable; lighting cost can rise with many lights | Not a legacy-GPU solution despite its name | Highest baseline cost; excludes hardware without RenderingDevice support |

Godot 4.8 positions Compatibility for older/low-end desktop hardware and 3D projects that do not need advanced effects; Mobile for newer hardware needing a reduced-cost feature set; and Forward+ for newer desktop hardware and the complete feature set.

Project-specific assessment:
- Compatibility is the strongest candidate for broad legacy-PC reach. Its core 3D feature set can support stylized art, but lighting, shadows and baked-lighting workflow must respect its limits.
- Mobile is a legitimate middle option, not an automatic low-end choice. It still requires Vulkan/Direct3D 12/Metal support and does not provide Compatibility's broad older-GPU reach.
- Forward+ offers the richest lighting and post-processing toolkit, but those effects are not automatically necessary for an elevated stylized survival game. Its higher base cost must be justified by visible improvements in the representative scene.
- No renderer is selected or ranked as the final winner. The target player hardware class remains open.

Decision method:
1. Define minimum and recommended player hardware classes from the intended audience and quality target; do not use Godot editor requirements as game requirements.
2. After the production gate, create one controlled benchmark scene: street/building exterior, interior, roof occlusion, zombie/player encounter, representative materials, vegetation/props and intended lighting.
3. Reproduce the intended visual result on each renderer where supported. Where an effect is unavailable, document a renderer-appropriate alternative rather than silently reducing the visual target.
4. Measure exported builds on representative minimum and recommended hardware: FPS, 1% lows, frametime, CPU/GPU utilization, RAM/VRAM behavior, load time, stability and visual quality.
5. Select one project renderer by ADR. Low/Medium/High/Ultra remain settings within that renderer; do not promise runtime renderer switching.

Godot 4.8 system-requirement documentation gives editor and simple exported-project baselines, but explicitly warns that actual requirements vary with project scope, renderer, resolution and settings. Those figures are not AFTER ZERO's hardware specification.

**Current status:** Renderer OPEN. Controlled comparison PLANNED. Runtime benchmarks NOT RUN.

Official version-pinned sources:
- https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html
- https://docs.godotengine.org/en/4.8/about/system_requirements.html

## 18. Graphics profiles and Auto-Detect mapping (proposed)

Quality profiles change visual cost only; they must not change simulation, zombie population, gameplay rules, survival rates or world persistence.

Candidate mapping:
- Low: reduced shadow quality/distance, lower texture filtering/scale where supported, restrained effects, reduced foliage/decoration visibility, minimal post-processing.
- Medium: balanced shadows and effects, moderate texture settings and visibility ranges.
- High: higher shadow quality/distance, full intended foliage/prop visibility and selected post-processing.
- Ultra: maximum validated visual settings within the tested hardware envelope; never an unbounded "everything on" mode.

Auto-Detect should:
1. Read available hardware/driver information and current renderer compatibility.
2. Select a conservative recommended profile using benchmark-derived thresholds, not guessed GPU model lists.
3. Display the recommendation and key trade-offs.
4. Apply only after user confirmation.
5. Allow manual override and reset.
6. Never claim to know stable performance before a representative gameplay benchmark exists.

## 19. Zero-cost content pipeline and provenance controls (proposed)

- Blender is the leading free/open-source authoring candidate for modeling, UVs, rigging and animation; verify the current official license and supported version at tool adoption time.
- Prefer glTF 2.0 binary (.glb) as the handoff/import format for models, materials, rigs and animation. Keep source .blend files in source control where file size permits; generated/imported engine artifacts are reproducible outputs, not the only source of truth.
- Avoid a mixed-format pipeline unless a concrete asset requirement justifies it. FBX/OBJ may be accepted as exceptions after import/feature review, not as default.
- Every external asset requires a provenance record: asset name, author/source URL, exact license/version, attribution obligations, modifications and date acquired.
- "Free download" is not proof of commercial-use permission. Reject assets with unclear rights or restrictions incompatible with the project.
- Keep original art and simple procedural modeling as preferred MVP sources. Do not depend on paid credits, hosted generation, subscription tools or cloud processing.
- Audio: use original recordings/synthesis or assets with explicit compatible licenses; store source and license evidence. No legacy prototype WAV is approved for production.
- Fonts: record exact font license and redistribution/embedding terms. Vazirmatn remains a candidate only, not yet selected.
- Establish naming, scale, unit, axis, pivot, collision, texture-size, polygon and LOD conventions before asset production. These numeric budgets remain open until representative content and target hardware are known.

## 20. Architecture validation plan (design-only; not run)

Before Stage 3 closure, the following evidence must be specified and later collected after the production gate:
- Camera/readability: player and zombie remain legible outdoors, beside walls, under roof overhangs and inside a representative building.
- Roof/occlusion: transitions do not hide the player, nearby threats, interactables or escape routes; no visual flicker at room boundaries.
- Navigation: zombie reaches player through a door/portal when traversable, does not cross closed barriers, handles a ramp/stair, and recovers from a blocked path.
- Perception: line-of-sight obstruction, hearing radius, last-known-position investigation and disengage are repeatable.
- Persistence: save/load round trip preserves player, needs, inventory, consumed containers, door state, zombie state and shelter outcome.
- Recovery: corrupted primary save recovers from backup; interrupted save does not destroy last known-good data.
- Renderer: same benchmark scene exported and run on representative low/mid target hardware; record FPS, 1% lows, frametime, CPU/GPU utilization, memory and visual differences.
- Asset pipeline: Blender-to-GLB-to-Godot round trip preserves scale, transforms, materials, skeleton and animation as required.
All these are planned validation cases. They have NOT been run; no runtime or performance PASS is claimed.

## 21. Updated technical references (Godot 4.8 official documentation)

- Renderer overview and feature comparison: https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html
- Godot 4.8 system requirements (editor guidance, not game minimums): https://docs.godotengine.org/en/4.8/about/system_requirements.html
- 3D performance and culling: https://docs.godotengine.org/en/4.8/tutorials/performance/optimizing_3d_performance.html
- Navigation regions: https://docs.godotengine.org/en/4.8/tutorials/navigation/navigation_using_navigationregions.html
- Navigation agents: https://docs.godotengine.org/en/4.8/tutorials/navigation/navigation_using_navigationagents.html
- NavigationRegion3D API: https://docs.godotengine.org/en/4.8/classes/class_navigationregion3d.html
- 3D scene formats: https://docs.godotengine.org/en/4.8/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html
- Blender scene importer: https://docs.godotengine.org/en/4.8/classes/class_editorsceneformatimporterblend.html
- Godot file formats and FileAccess: https://docs.godotengine.org/en/4.8/about/list_of_features.html

## 22. Stage 3 decision status after this review

- Engine: Godot 4.8 is **APPROVED as the MVP baseline under DEC-066**.
- Renderer: **OPEN**; Compatibility / Mobile / Forward+ require a controlled comparison against the approved target player hardware and visual benchmark.
- Camera projection: orthographic is a hypothesis, **OPEN**.
- Scene ownership and subsystem boundaries: **PROPOSED**.
- MVP world: one bounded connected authored/controlled neighborhood; production-scale chunk streaming excluded from MVP, **PROPOSED ARCHITECTURE**.
- Navigation: authored NavigationRegion3D meshes and explicit door/portal connectivity, **PROPOSED**.
- Save schema: versioned logical envelope, JSON candidate, transaction/backup/recovery requirements, **PROPOSED**.
- Blender/glTF: preferred zero-cost pipeline candidate, **NOT YET ADOPTED**.
- Hardware minimums, FPS targets, renderer, asset budgets: **OPEN; NO BENCHMARKS RUN**.
- No engine scaffold, production code, or production assets created.



## 23. Confirmed fixed development hardware baseline — 2026-12-22

The user confirmed that the available development laptop cannot be upgraded. Treat the following as a fixed development-workstation constraint unless the user explicitly reports a replacement machine. It is not the minimum player-hardware specification:

| Component | Confirmed specification | Architecture/production implication |
|---|---|---|
| CPU | Intel Core i3-1005G1, 10th generation, 2 cores / 4 threads | Keep editor and runtime workloads modest; avoid CPU-heavy background processing and large concurrent simulation workloads. |
| RAM | 4 GB installed; 3.8 GB usable | Critical constraint. Windows, editor, browser, and content tools compete for a very small memory budget; editor/runtime concurrency may cause paging, stalls, or out-of-memory failures. |
| GPU | Integrated Intel UHD Graphics; no discrete GPU identified | Shared system memory and limited graphics headroom. Renderer support and real scene performance must be tested; do not infer support or performance from the GPU name alone. |
| OS | Windows 10 Pro, build 19044.1288 | Record exact OS/driver state during compatibility testing; do not assume current driver/API support without checking the actual machine. |
| Upgrade path | User states the laptop cannot be upgraded | Do not plan around adding RAM or a discrete GPU. Treat this as the fixed development-workstation baseline only; do not infer player hardware requirements from it. |

### Consequences for Stage 3

- This machine is the known development workstation and, under DEC-062, the weakest required product target. Local runtime tests are product-feasibility evidence, not optional workstation-only checks.
- Four gigabytes of RAM is the primary risk. Running the game editor, exported game, Blender, browser research, and other tools simultaneously must not be assumed feasible.
- Prefer a low-overhead workflow: one major application at a time, small project files, compact textures, limited geometry/material complexity, restrained shadows and post-processing, small authored test scenes, and conservative background processes.
- Blender remains a proposed tool, but complex modeling, sculpting, simulations, and large scenes are unsuitable assumptions for this machine. Asset work may need to be split into small tasks and performed with other genuinely free resources only if their licensing and access are verified.
- Godot 4.8 remains a candidate, not an approved choice. Its editor launch, import workload, Compatibility/Forward+/Mobile renderer availability, and exported-game performance must be verified on this exact laptop before the engine and renderer can be approved.
- Compatibility is now a higher-priority renderer candidate to evaluate because older/integrated graphics support is important; this is a test priority, not a renderer decision. Forward+ must not be presumed viable, and Mobile must not be presumed lightweight enough.
- No numerical FPS promise, minimum playable settings, or claim of successful 3D production is justified yet.
- Stage 3 must include a feasibility checkpoint on this machine: editor opens and remains stable; a minimal representative 3D scene imports/runs; memory use and paging are observed; exported build launches; a small gameplay loop is measured. Record exact OS build, GPU driver, renderer, scene contents, RAM/commit usage, FPS/frametime and failures.
- If the editor cannot run, record the editor/tooling limitation separately. If an exported game build cannot operate acceptably on this laptop, record a product-target failure against DEC-062/063 and conduct an evidence-based feasibility review. Do not silently downgrade the approved target; any material scope/quality change requires user approval.
- The 4 GB constraint may require a reduced MVP presentation and production workflow, but any material reduction to approved game scope or visual identity requires the user's approval.

**Status:** Hardware specifications are user-confirmed. No benchmark, engine launch, renderer test, editor stability test, or gameplay performance test has been run. All remain **NOT RUN**.


## 24. Product-quality priority and development-machine separation — 2026-12-22

The user clarified that the primary objective is to build a very good game; it is not a requirement that AFTER ZERO run on the user's current laptop. This clarification supersedes any earlier interpretation in this document that treated the laptop as the mandatory minimum runtime target or the ceiling for game quality.

- The recorded Intel Core i3-1005G1 / 4 GB RAM / integrated Intel UHD / Windows 10 Pro laptop remains the known development workstation and one available test environment. It is not automatically the product's minimum-spec PC or the final target platform.
- Failure to run the editor or game on this laptop, by itself, is not a reason to cancel the project, reduce approved visual identity, cut important gameplay, or select a technically inferior architecture.
- Define the intended player hardware class and minimum/recommended PC specifications from product quality, market expectations, performance goals, and representative testing. These targets remain OPEN until researched and approved; do not invent specifications.
- Evaluate development workflow separately from shipped-game requirements. If the local workstation cannot handle a task, assess zero-cost alternatives such as lightweight editors, staged workflows, remote collaboration by handoff, or other available machines only when genuinely accessible and cost-compliant. Do not assume cloud compute or paid services.
- Performance optimization remains necessary for the declared player hardware range. The goal is not unrestricted hardware demand; it is a deliberate quality/performance target for the intended audience.
- Do not downgrade the game's quality target merely to make the current laptop run it. Any major scope or visual-identity change still requires user approval.
- Existing hardware benchmark/test status remains NOT RUN. Stage 3 must distinguish workstation feasibility from player-platform feasibility and define separate evidence for each.


## 25. Version-pinned renderer evidence review and hardware-target correction — 2026-12-22

The official Godot 4.8 documentation was checked directly.

Findings:
- Compatibility uses OpenGL and is explicitly positioned for older/low-end desktop hardware; it supports core 3D but lacks several advanced rendering features.
- Mobile and Forward+ use the RenderingDevice backend with Vulkan, Direct3D 12 or Metal. Both require newer API-capable hardware; Mobile offers a reduced feature set and medium rendering cost, while Forward+ provides the full feature set with the highest base rendering cost.
- Godot 4.8's documented minimum for the editor is 4 GB RAM and its recommended editor configuration is 8 GB. The exported-project baseline is for simple projects and varies with scope, renderer, resolution and settings. These are engine guidance figures, not AFTER ZERO player requirements.
- The renderer documentation does not justify selecting a renderer without first defining the intended player hardware class and comparing representative exported builds.

Corrections:
- Any earlier wording that described the laptop as a fixed minimum player/runtime target is superseded. It is the known non-upgradeable development workstation and a possible local test device; it does not cap the game's visual quality.
- A prior assistant-written reference to a "2010–2011-era" Low quality target is not present as an approved item in DEC-059 or the retrieved confirmed-decision register. It is NOT an approved requirement and must not be used to derive hardware specifications unless the user explicitly confirms it.
- DEC-059 remains authoritative: Low / Medium / High / Ultra profiles; numerical values and benchmark thresholds remain open. Profile settings must not change simulation or gameplay behavior.

Current conclusions:
- Godot 4.8 is the APPROVED MVP engine baseline under DEC-066.
- Renderer remains OPEN. No benchmark, editor test or exported-build test has been run.
- Remaining Stage 3 validation work: verify Godot 4.8 and measure exported builds against DEC-062/063 on the required laptop, then compare supported renderers and scalable quality profiles with repeatable scenes. Exact acceptance conditions remain evidence-driven and open.


## 26. Player hardware audience and provisional target classes — 2026-12-22

### 26.1 Market evidence (context, not a specification)

Valve's November 2026 Steam Hardware & Software Survey is an optional, anonymous sample of Steam users, not the whole PC market and not a genre-specific survey. Its Windows results show:
- 16 GB system RAM: 41.23% (most common individual capacity).
- 32 GB system RAM: 38.46%.
- 8 GB system RAM: 6.81%.
- 1080p is the most common primary display resolution in the combined survey (49.92%).

The combined survey lists 16 GB and 32 GB as the dominant RAM capacities. These figures support treating 16 GB as a plausible mainstream planning baseline, but they do not prove that it should be the minimum requirement for AFTER ZERO. Nor do they determine CPU/GPU requirements, which must be based on representative builds and the actual target audience.

Source: https://store.steampowered.com/hwsurvey/?platform=pc (November 2026; retrieved 2026-12-22).

### 26.2 Provisional audience assumption

For architecture planning only, the recommended audience hypothesis is **mainstream Windows PC gaming hardware**, with 1080p as the primary baseline display and a meaningful Low preset for less capable supported PCs. This audience direction is CONFIRMED by the user (DEC-061). It is not a published minimum specification.

The current evidence is insufficient to set exact minimum/recommended CPU models, GPU models, VRAM, RAM floor, storage, FPS, or OS support policy. Do not copy the user's development-laptop specifications into player requirements.

### 26.3 Hardware classes to use in planning

| Class | Intended role | Planning status | Required evidence before numerical spec |
|---|---|---|---|
| Minimum supported | Lowest declared configuration on which the exported game remains stable and playable at Low | OPEN | Worst-case representative scene; CPU/GPU/RAM/VRAM and frametime; sustained play; driver/API compatibility |
| Mainstream / recommended | Expected experience at the default quality preset and primary resolution | CONFIRMED audience class; numerical specification OPEN | Representative build with target visual quality, stable frametime, load/memory headroom |
| High-end | Higher visual settings/resolution for stronger PCs | OPEN | Verify High/Ultra visual deltas and scaling without changing simulation/gameplay |

### 26.4 Provisional acceptance framework (not yet numerical approval)

- Primary display baseline: 1920×1080 for the first performance matrix, informed by the current Steam survey; other resolutions remain additional test cases.
- Low preset must preserve the approved art direction and all gameplay/simulation behavior. It may reduce rendering fidelity, not gameplay systems or population.
- Mainstream preset should be the intended default visual experience, subject to measured stability and visual review.
- High/Ultra should add measurable visual fidelity, not merely consume resources without a perceptible benefit.
- Minimum and recommended frame-rate/frametime thresholds are OPEN. A 30 FPS minimum and 60 FPS recommended target may be evaluated as candidate targets during the acceptance-matrix review, but neither is approved or promised yet.
- RAM/VRAM headroom, loading time, shader compilation stutter, long-session stability, and 1% low frametime must be measured in exported builds, not inferred from editor behavior.

### 26.5 Renderer implications

- Evaluate Compatibility, Mobile and Forward+ against the confirmed mainstream / mid-range target and the representative 1080p visual benchmark. Compatibility remains a candidate only if it can deliver the approved art direction at the intended quality; its broader legacy reach is a secondary benefit, not the primary selection criterion.
- Mobile or Forward+ may be preferable if the measured visual benefit justifies their hardware/API requirements for the confirmed audience.
- Do not select Forward+ solely because it has the most features, or Compatibility solely because it has the broadest reach.
- A single renderer will be selected for the project. User-facing quality presets will tune settings inside that renderer.

### 26.6 Confirmed audience trade-off and remaining technical decisions

The user confirmed DEC-061: AFTER ZERO's primary audience target is mainstream / mid-range Windows PC gaming hardware, with 1920×1080 as the primary visual and performance baseline. The product should prioritize the intended visual quality for this class rather than optimize first for broad legacy/low-end PC coverage.

- Lower-end PCs remain a desirable supported tier where technically feasible; Low must preserve the approved art direction and all gameplay/simulation behavior. Broad legacy-PC compatibility is not the dominant product constraint.
- Mainstream / recommended is now the CONFIRMED audience class, but its numerical CPU/GPU/RAM/VRAM specification remains OPEN.
- Minimum supported hardware remains OPEN and must be established through representative exported-build testing. It may be below the mainstream class if stability and playability are demonstrated.
- High-end remains an additional scaling tier, not the primary optimization target.
- Renderer remains OPEN. Re-evaluate Compatibility, Mobile and Forward+ against the confirmed mainstream target and the representative visual benchmark; do not select one by assumption.
- Exact FPS/frametime thresholds, minimum OS, memory headroom and preset mappings remain OPEN pending evidence and benchmark.

**Status:** DEC-061's mid-range/1080p priority is superseded by DEC-062/064. The user's laptop is the weakest required product target; resolution is flexible on that target. Exact player specs beyond the known laptop, benchmark conditions and final renderer remain OPEN; no runtime benchmark has run.


## 27. Renderer-neutral visual and performance acceptance matrix — 2026-12-22

**Purpose:** establish a repeatable, renderer-neutral evaluation protocol for Compatibility, Mobile and Forward+ against both the DEC-062 minimum laptop target and a stronger representative Windows PC for scalable quality comparison. 1080p is not mandatory on the minimum target under DEC-064. This section defines what must be measured; it does not approve a renderer, numerical hardware specification, FPS target, or production implementation.

### 27.1 Comparison rules

- Compare exported Windows builds, not editor viewport performance.
- Use the same Godot 4.8 build, project content, camera path, scene state, asset quality, resolution (1920×1080), window mode, and test duration for each renderer.
- Record the exact GPU, CPU, system RAM, GPU/VRAM reporting method, OS build, graphics driver, renderer, rendering driver/API, and relevant project settings for every run.
- Record the actual driver selected at runtime. For RenderingDevice renderers, distinguish Vulkan from Direct3D 12; record any fallback to Compatibility. Do not treat a fallback run as a successful test of the originally requested renderer.
- Use release/export builds for acceptance measurements. Run a separate diagnostic build only when profiling tools require it; do not mix its timings into release results.
- Warm up shader compilation and asset caches before steady-state measurement, but separately record first-launch and first-encounter shader-compilation stutter.
- Run each steady-state scenario at least three times after warm-up and report median plus worst observed result. A single best run is not evidence.
- Disable VSync and frame caps for raw throughput measurements; then repeat a capped/cadence test at the eventual approved target once a numerical frame target is selected. Record both configurations.
- Do not change gameplay simulation, zombie count, world state, or object visibility rules to make one renderer appear faster. Visual settings may be adjusted only through a documented equivalent-quality mapping.

### 27.2 Representative benchmark scene and camera path

The benchmark content must be one fixed, reproducible slice of the approved MVP neighborhood, not an artificial empty test scene. It must include:

1. **Exterior street view:** player, several buildings, opaque walls, roof/upper-wall visibility behavior, vegetation, clutter, and the longest intended street sightline.
2. **Interior view:** a representative room with furniture/props, player and zombie visibility, one or more openings, and the approved interior/exterior lighting transition.
3. **Mixed transition:** a fixed camera/player path moving from street to building interior and back, exercising occlusion, roof hiding, visibility changes, and loading/streaming if present in the MVP.
4. **Gameplay load:** the maximum intended MVP simultaneous visible zombie and interactable counts, with the same AI/simulation state in each run. This is a rendering comparison, not permission to increase MVP scope.
5. **Visual stress view:** the densest approved composition of foliage, props, geometry, shadows and overlapping objects, chosen to expose overdraw, draw-call and shadow costs.

The benchmark scene, object counts, camera coordinates/path, lighting state, and run duration must be frozen and documented before measurements begin. If final production assets are not yet available, clearly label placeholder content and repeat the comparison when representative art replaces it.

### 27.3 Required measurements

| Area | Required record | Evaluation intent |
|---|---|---|
| Frame delivery | Average FPS; 1% low; frame-time p50/p95/p99; count and duration of visible spikes | Stable delivery matters more than peak FPS |
| CPU/GPU | CPU frame time and relevant main/render-thread timings; GPU frame time where measurable; utilization where trustworthy | Identify CPU-bound vs GPU-bound behavior |
| Memory | Process working set/peak RAM; committed memory; VRAM usage or best available estimate; load-time peak | Detect memory pressure and headroom risks |
| Loading/stutter | Initial launch, scene entry/exit, first shader/material use, asset import/load, transition spikes | Separate cold-start costs from steady-state performance |
| Stability | Crashes, hangs, device loss, rendering corruption, driver fallback, errors/warnings | Any reproducible stability failure blocks acceptance |
| Visual fidelity | Side-by-side captures at identical camera/time; shadow quality, lighting, material response, color/tonal consistency, foliage/prop readability, aliasing and artifacts | Confirm the renderer can deliver the approved stylized 3D identity |
| Occlusion/readability | Player, zombies, interactables, escape routes and room boundaries remain legible during roof/wall visibility changes | Prevent visual quality from obscuring gameplay-critical information |
| Compatibility | Launch success, API/driver support, fallback behavior and repeatability on the representative target machine | Establish actual supported hardware envelope |

If a metric cannot be measured reliably on a device, mark it unavailable and explain the limitation; do not fabricate or silently substitute a value.

### 27.4 Visual acceptance gates

A renderer is eligible only if all of the following are true on the representative mainstream target:

- The approved stylized 3D/isometric direction remains visually coherent at 1080p.
- Player and zombie silhouettes, interaction targets, navigation-relevant geometry and escape routes remain readable.
- Exterior/interior transitions and roof/upper-wall visibility do not produce flicker, accidental concealment or confusing depth ordering.
- Shadows and lighting communicate form and danger without unacceptable artifacts or distracting instability.
- Materials, vegetation and environment clutter remain legible; visual reductions used for performance do not turn the scene into a materially different art direction.
- Any feature unavailable in a renderer has a tested, acceptable alternative or is explicitly excluded from the MVP visual requirement. Do not assume volumetric fog, advanced GI, screen-space effects or other renderer-specific features are mandatory unless the art direction actually requires them.

A renderer that cannot satisfy a gameplay-readability gate is not acceptable merely because its FPS is higher.

### 27.5 Performance and stability gates

- Numerical FPS, 1% low, frame-time, RAM and VRAM pass thresholds remain **OPEN** until the team defines the intended mainstream test configuration and approves explicit targets.
- No 30 FPS minimum or 60 FPS recommended target is implied by this matrix; those remain candidates only.
- Once thresholds are approved, each required scenario must pass on the declared mainstream target and the declared minimum supported target. Report the worst scenario, not only the average scene.
- No reproducible crash, device loss, corrupted rendering, save/data corruption, or uncontrolled memory growth is acceptable.
- A renderer that meets average FPS but exhibits unacceptable p95/p99 frame-time spikes, shader stutter or memory pressure does not pass.
- The minimum supported tier may use Low settings and a lower approved performance target, but must preserve the same simulation, gameplay rules, zombie population and essential visual readability.

### 27.6 Decision record and weighting

For each renderer, publish a side-by-side evidence table containing:
- feature/API eligibility and any fallback;
- visual gate results (Pass / Fail / Not Run) with annotated captures;
- performance and memory measurements for every scenario;
- stability and repeatability results;
- renderer-specific workarounds and their maintenance cost;
- unresolved risks and the hardware range actually tested.

**Decision order:** (1) hard compatibility and stability gates, (2) gameplay readability and art-direction gates, (3) sustained frame-time and memory headroom on the mainstream target, (4) quality headroom/scaling toward High and Ultra, and (5) secondary benefit of supporting weaker PCs. Do not select by feature count, average FPS alone, or theoretical compatibility.

### 27.7 Current status and prerequisites

- Matrix and protocol: **DEFINED / PLANNED**.
- Representative benchmark scene: **NOT BUILT**.
- Representative mainstream and minimum test PCs: **NOT YET SPECIFIED/BOOKED**.
- Exported renderer builds, captures, profiling and measurements: **NOT RUN**.
- Renderer selection: **OPEN**.
- Numerical performance and player hardware specifications: **OPEN**.

This is a Stage 3 planning artifact only. It does not authorize a Godot project scaffold, production code, production assets, or runtime implementation before the Stage 0–8 production gate and user approval.

### 27.8 Godot 4.8 evidence

The official renderer comparison documents materially different API requirements, feature availability and rendering cost profiles: Compatibility uses OpenGL and supports the broadest hardware range; Mobile and Forward+ require RenderingDevice-capable modern APIs, with Mobile offering a reduced feature set and Forward+ the full feature set. The official 3D optimization guidance also identifies occlusion, transparency, instancing and lighting as important performance considerations. These engine-level facts inform the test dimensions but do not predict AFTER ZERO's measured performance.

- https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html
- https://docs.godotengine.org/en/4.8/tutorials/performance/optimizing_3d_performance.html
- https://docs.godotengine.org/en/4.8/about/system_requirements.html


## 28. Save/load architecture and recovery model (proposed) — 2026-12-22

**Status:** Architecture proposal for Stage 3 review. This section does not finalize player-facing save rules, slot count, autosave frequency, save restrictions, or death/continuation behavior. Those remain product decisions and must not be inferred from this technical design.

### 28.1 Design goals and boundaries

The persistence layer must:
- Preserve only the state required to resume the approved MVP, without serializing the entire live scene tree.
- Separate persistent gameplay state from transient presentation/runtime state.
- Reject malformed, incompatible, or semantically invalid data before it mutates the active game session.
- Avoid silent data loss: interrupted writes should leave either the previous valid save or a newly committed valid save recoverable.
- Support explicit schema evolution through ordered migrations.
- Work fully offline using local storage; no account, server, cloud sync, paid service, or network dependency.
- Remain independent of the legacy 2D SaveSystem implementation. Historical integrity patterns may inform review, but its code and schema are not to be copied.

### 28.2 Proposed ownership and data flow

- **SessionController:** coordinates save/load requests and session transitions; it does not serialize arbitrary nodes directly.
- **SaveCoordinator (proposed service):** captures a consistent snapshot, builds the save envelope, validates load candidates, coordinates writes, backups and migrations.
- **Domain owners:** PlayerState, SurvivalState, InventoryState, WorldStateRegistry, ZombieState owners and ShelterProgression expose narrow snapshot/restore contracts for data they own.
- **WorldStateRegistry:** indexes only persistable world entities by stable ID and delegates state capture/application to the owning entity or domain service.
- **Static definitions:** item definitions, archetype configuration, scene/resource references and tuning data are loaded from the installed game build; save files store stable identifiers and mutable values, not duplicated copies of static content.
- **UI:** requests save/load through session-facing APIs and displays success/failure; it does not write files or mutate serialized data itself.

Proposed flow:
1. A save request is accepted only at a consistent session boundary selected by the eventual game rules.
2. The coordinator asks each persistence owner for a data-only snapshot.
3. The snapshot is assembled into a versioned envelope and validated.
4. The new candidate is written to a temporary file, flushed/closed, and checked for basic readability/integrity.
5. The previous valid file is retained as a backup before the candidate is promoted to the primary save, using the safest replacement operation supported by the target platform.
6. A load request reads into temporary data structures, checks envelope and schema, applies migrations in memory, validates cross-references and ranges, and only then creates/restores the runtime session.
7. If the primary save fails validation, recovery may inspect the backup and report which source was used. Recovery must never silently overwrite the only remaining valid copy.

### 28.3 Candidate save envelope

The exact serialization format and field names remain open. A conceptual envelope should carry:

| Field group | Purpose |
|---|---|
| Format identifier | Distinguishes AFTER ZERO save data from unrelated files |
| Schema version | Selects the exact migration path |
| Game/build compatibility metadata | Helps detect saves from incompatible builds; exact policy remains open |
| Save identity and timestamps | Distinguishes save records and supports diagnostics; timestamp policy remains open |
| World/session identity | Identifies the authored MVP world/run without embedding the full scene |
| Player state | Stable player identity plus required mutable player values |
| Survival state | MVP-exposed hunger and thirst values; other approved needs are not automatically part of MVP save scope |
| Inventory/resources | Stable item definition IDs, quantities and any approved mutable item state |
| Persistent world state | Stable world-object IDs plus compact state for searched/consumed/changed objects that must persist |
| Zombie state | Only the MVP-required subset of persistent zombie state; exact persistence policy remains open |
| Shelter outcome | The minimal approved MVP progression result |
| Integrity metadata | Detects accidental truncation/corruption; algorithm and compatibility policy remain open |

Do not serialize transient UI focus, hover state, camera smoothing, particles, temporary audio playback, pathfinding caches, navigation internals, or other reconstructible runtime details unless a demonstrated gameplay requirement justifies them.

### 28.4 Stable identity and reference integrity

- Every world object whose mutable state must survive a load needs a deterministic, unique persistent ID within the save's world identity.
- IDs must not depend on scene-tree path, node instance ID, memory address, load order, or display name.
- Authored objects should receive IDs through a controlled authoring/validation process; runtime-spawned persistent objects need a deterministic identity strategy before they can be included in a save.
- Duplicate, empty, unknown or conflicting IDs must fail validation or enter an explicitly designed recovery path; they must not be silently merged.
- Save references between inventory definitions, world objects, doors/portals and other persistent entities must be checked against the definitions/entities available in the current build.
- If a content change removes or renames a referenced definition, migration must explicitly map, replace, compensate or reject it. Never guess a replacement item or world object.

### 28.5 Validation and safe restoration

Validation should occur in layers:
1. **File/envelope:** readable data, expected format identifier, supported schema version, integrity metadata.
2. **Structural:** required fields present, correct data types, collection-size limits, no duplicate keys/IDs where uniqueness is required.
3. **Domain ranges:** finite numeric values and approved bounds; valid quantities and enum/state values.
4. **Reference integrity:** all required definition IDs and persistent entity references resolve.
5. **World consistency:** player/world/session identifiers match the intended world; dependent state is coherent.
6. **Migration compatibility:** every required migration step exists and completes without ambiguous data loss.

Load into a temporary model first. Do not partially mutate the active session while validation is still in progress. On failure, return a typed diagnostic (for example: unsupported version, malformed file, missing definition, failed migration, or integrity mismatch) and preserve the original save files.

The exact numeric ranges and domain invariants must come from approved gameplay rules, not invented by the persistence layer.

### 28.6 Atomic write, backup and recovery

- Write the candidate to a sibling temporary file on the same storage volume where possible; this reduces cross-volume replacement risk.
- Close and flush the candidate before attempting promotion. Use the platform's documented replace/rename semantics and verify the result rather than assuming every filesystem behaves identically.
- Retain at least one prior known-good recovery copy as an architecture recommendation; final backup count, retention and user-facing management remain open.
- Never delete the prior valid save before the replacement has been successfully written and verified.
- On startup/load, distinguish primary-valid, primary-invalid-with-valid-backup, and no-valid-copy outcomes.
- A recovered backup should be reported to the player and should not silently erase the damaged primary; preserve evidence until a safe subsequent save or an explicit user-facing cleanup policy is defined.
- Disk-full, permission-denied, interrupted-write and unexpected shutdown cases require explicit error handling and test coverage.

### 28.7 Schema migration and build compatibility

- Use an explicit integer schema version and ordered, deterministic migrations (for example, version N to N+1); avoid a single opaque migration that attempts to infer every historical format.
- Migrations operate on data-only structures before runtime restoration.
- Each migration must define required inputs, outputs, defaults/compensation, and conditions under which the save must be rejected.
- Preserve unknown optional fields only if forward-compatibility behavior is deliberately specified; do not silently reinterpret unknown required fields.
- Keep representative fixture saves for each supported schema and test migration, validation and recovery against them.
- The number of backward-compatible game versions and whether older builds may open newer saves remain product/release policy decisions.

### 28.8 Save triggers and player-facing policy — OPEN

This architecture deliberately does not decide:
- manual save availability or save-slot count;
- autosave triggers, interval or frequency;
- whether saving is allowed during combat, movement, interior transitions or other gameplay states;
- whether the MVP uses checkpoint, single-run, persistent-world or other save semantics;
- behavior on player death, restart, quit or application crash;
- whether the player can copy, export, delete or roll back save files through the UI.

Once product rules are approved, map each trigger to a consistent snapshot boundary and test that no half-applied gameplay transaction can be persisted.

### 28.9 Offline storage, privacy and operational constraints

- Store saves locally in the platform-appropriate per-user application data location, not inside the installation directory by default; confirm the final Godot/Windows path policy during implementation planning.
- No telemetry, account identity, network calls or cloud synchronization are required.
- Do not store credentials or unnecessary personal information in save data.
- Treat local save files as untrusted input: users can edit them, files can be corrupted, and paths can be replaced. Validation is required even for files created by the game itself.
- Save format and backup behavior must remain documented and diagnosable without requiring a network connection.

### 28.10 Verification plan and current status

Before persistence can be considered production-ready, test at minimum:
- new save and successful round-trip load;
- repeated save replacement while preserving the prior valid copy;
- interrupted/partial write and disk-full behavior;
- malformed, truncated and unsupported-version files;
- duplicate/unknown persistent IDs and missing content references;
- each schema migration using a fixture from the prior version;
- primary-save corruption with valid-backup recovery;
- no valid save available;
- long-session repeated save/load without state drift or memory/resource leaks.

**Current status:**
- Ownership and data-flow proposal: **DEFINED / PROPOSED**.
- Conceptual envelope and validation layers: **DEFINED / PROPOSED**.
- Stable-ID, atomic-write, backup and migration strategy: **DEFINED / PROPOSED**.
- Save format, exact schema, save triggers and player-facing semantics: **OPEN**.
- Godot API/platform behavior validation: **NOT RUN**.
- Implementation, corruption tests and runtime round-trip tests: **NOT RUN**.
- This section authorizes no project scaffold, production code, production assets or runtime work before the Stage 0–8 gate and explicit production-plan approval.


## 29. Runtime system boundaries and data/event flow (proposed) — 2026-12-22

**Purpose:** connect the existing scene-ownership, zombie, interaction and persistence proposals into one coherent runtime model. This section defines technical responsibility and communication boundaries; it does not add or approve new gameplay features, balance values, or player-facing rules.

### 29.1 Authority and ownership map

| System/domain | Owns and may change | Must not own |
|---|---|---|
| SessionController | Session lifecycle, pause/resume transitions, high-level orchestration and controlled system startup/shutdown | Individual survival, inventory, combat or AI rules |
| WorldRoot / WorldStateRegistry | Active world instances, world identity, spatial registries and references to persistent world entities | Player inventory, UI presentation or global gameplay rules |
| PlayerActor | Movement, physical collision, facing/orientation and player-local action requests | Authoritative item definitions, world loot state or save-file operations |
| SurvivalState | The authoritative mutable values and rules for the MVP-exposed hunger/thirst needs; emits threshold/state changes | HUD widgets, input handling or direct world-object mutation |
| Health/Damage domain | Health state, damage acceptance, recovery/death transition requests, and damage-source validation according to approved rules | Zombie perception, UI layout or persistence file operations |
| InventoryState | Owned item quantities and approved inventory constraints; accepts validated add/remove/consume commands | World search decisions, item UI layout or direct file writes |
| InteractionCoordinator | Candidate selection, request routing and shared interaction validation policy | Owning the mutable state of every door/container/resource object |
| Interactable entity | Its own interaction conditions and mutable local state; exposes a narrow interaction and persistence contract | Player input polling, HUD control or global session lifecycle |
| ZombieActor / AI | Its local state machine, perception result handling, navigation intent, movement and attack request | Direct mutation of player health/inventory or save data |
| WorldStimulus service (proposed) | Short-lived world stimuli such as noise observations, with position, strength/category and expiry | Deciding how every zombie reacts or changing zombie state directly |
| ShelterProgression | The approved minimal MVP shelter/community outcome and its transition rules | Full settlement simulation or UI widget state |
| UI / Audio presentation | Rendered feedback from state and events; player intent emission | Authoritative gameplay state or persistence |
| SaveCoordinator | Snapshot orchestration, schema validation, file transaction, backup, migration and recovery | Deciding gameplay rules or silently repairing ambiguous domain data |

A domain is the single authority for its mutable state. Other systems submit commands or consume read-only snapshots/events rather than writing into its internal fields.

### 29.2 Command, event and query separation

Use three distinct communication concepts:
- **Command:** a request to perform an action that may be rejected (for example, interact, consume item, apply damage, open door, save session). The receiving domain validates it and returns an explicit result.
- **Event:** a fact that has already occurred (for example, item added, door opened, need threshold crossed, zombie detected stimulus, player damaged, shelter outcome changed). Events notify interested systems; they are not requests and should not be used as an implicit permission to mutate unrelated domains.
- **Query/snapshot:** read-only information needed for presentation or decision-making (for example, current hunger/thirst display values, interaction candidate metadata, world registry lookup, save snapshot). Queries must not mutate gameplay state.

Prefer direct typed calls for tightly owned local operations and signals/events for cross-domain notifications. Do not introduce a general-purpose message bus unless the concrete number of producers/consumers justifies it. Event payloads should be small, typed, version-independent runtime data; do not pass scene-node references into the save schema.

### 29.3 Representative gameplay data flows

**Player interaction**
1. Player input emits an interaction intent.
2. InteractionProbe identifies a candidate using current range/visibility rules.
3. InteractionCoordinator routes the request to that candidate.
4. The interactable revalidates range, line of sight, availability and its current state at activation time.
5. The interactable performs only its owned state transition and returns a result.
6. If successful, it emits a domain event; InventoryState or another owner receives an explicit validated command if the interaction grants or consumes a resource.
7. UI/audio react to the result/event. They do not decide whether the interaction succeeded.

**Zombie perception and attack**
1. Zombie perception evaluates bounded visual/audio observations.
2. A relevant observation changes the ZombieActor's local AI state (for example, investigate or pursue).
3. Navigation produces movement intent; the actor applies movement through its physical controller.
4. When attack conditions are met, the zombie submits a damage request with source identity and attack context.
5. Health/Damage validates target, range, timing and applicable approved combat rules, then changes health if accepted.
6. Damage/health events notify UI/audio and any relevant survival/death orchestration.
7. Zombie AI never writes player health directly.

**Survival and resource consumption**
1. SurvivalState advances only the MVP-exposed need simulation using the approved time model.
2. It emits a threshold/state-change event when a relevant boundary is crossed, not an unbounded per-frame stream.
3. HUD displays the read-only values and warnings.
4. A consume request is validated by InventoryState and the relevant gameplay domain; inventory quantity and need state must be changed through a controlled transaction so one cannot update while the other fails.
5. SaveCoordinator captures a consistent snapshot only after any in-progress gameplay transaction has reached a defined safe boundary.

The time model, update rates, numerical need rates and exact thresholds remain governed by product decisions and are not specified here.

### 29.4 Update cadence and performance boundaries

- Separate frame-sensitive presentation/physics work from lower-frequency decision work. Player movement and collision follow the engine's appropriate physics cadence; UI presentation follows the rendered frame or change notifications.
- Zombie perception and path refresh should be budgeted and staggered rather than recomputed indiscriminately every rendered frame. Exact cadence and population limits require profiling.
- Survival simulation should use a controlled elapsed-time accumulator or equivalent deterministic time source, not frame count, so results do not vary with rendering FPS. Exact tick size and offline/pause behavior remain open.
- World stimuli should have bounded lifetime and should be discarded after expiry; consumers should avoid scanning every stimulus every frame.
- Do not let quality presets change simulation cadence, zombie population, need progression or gameplay outcomes.
- Any deferred/off-screen update optimization must preserve causality when the player can observe the result. It must not teleport actors, skip required attacks or create state changes that contradict visible elapsed time.
- Avoid unbounded per-frame allocations, repeated full-world searches and per-frame path recomputation. Measure before selecting optimization complexity.

### 29.5 State transition and transaction integrity

- A state transition should have one authoritative owner and an explicit accepted/rejected result.
- Multi-domain actions (such as consuming a resource to change a need) require a defined transaction order and failure behavior; do not perform half of the action if the other half is rejected.
- Event publication should occur after the authoritative state change succeeds. A rejected command must not emit a success event.
- Events that may be triggered repeatedly should define idempotency or duplicate suppression where needed.
- Pause, resume, load, restart and shutdown transitions should be orchestrated by SessionController so systems do not continue advancing while the session is in a non-running state. The exact pause policy is a product rule and remains open.
- Save snapshots must be captured at a consistent boundary and must not serialize a half-completed cross-domain transaction.

### 29.6 Dependency direction and cycle prevention

Recommended dependency direction:
- Input/UI -> command or intent -> owning gameplay domain.
- Gameplay domain -> typed event -> UI/audio/other interested domains.
- AI -> observation/command -> damage/interaction domains; never direct mutation of player state.
- SessionController -> lifecycle orchestration -> domains.
- SaveCoordinator -> read-only snapshot requests and validated restore contracts -> domains.
- Static definitions -> runtime domains as read-only configuration.

Avoid circular ownership (for example, SurvivalState calling HUD methods, ZombieActor reaching into PlayerActor health fields, or an interactable directly editing inventory internals). Where two domains need to coordinate, introduce a narrow coordinator or explicit command/result contract rather than a broad global singleton.

### 29.7 Failure handling and diagnostics

- Every command that can fail should return a reason category suitable for logs and, where relevant, a player-facing message.
- Distinguish expected rejection (out of range, unavailable, insufficient quantity, invalid state) from technical failure (missing definition, invalid reference, unexpected exception/error).
- Do not convert technical errors into silent success or silently discard required state.
- Diagnostics should include relevant stable IDs and system/domain context, but avoid unnecessary personal data.
- Repeated failures should be rate-limited in logs where appropriate; do not hide the first actionable failure.
- Runtime error handling must not claim a save, interaction, damage or state transition succeeded unless the owning domain confirms success.

### 29.8 Architecture verification plan

Before implementation approval, prepare design-level sequence diagrams or equivalent test cases for:
- successful and rejected interaction with a searchable container;
- resource consumption where inventory and survival state must update together;
- zombie stimulus -> investigate/pursue -> attack request -> accepted/rejected damage;
- pause/resume and session shutdown without background simulation drift;
- save snapshot during/after a cross-domain action;
- missing or duplicate stable ID and unresolved static definition;
- high zombie count with staggered perception/path updates and no player-visible causality violation.

At implementation time, add unit/integration tests around command validation, state ownership, event order, transaction rollback/failure, and deterministic time progression. These are planned tests, not completed tests.

### 29.9 Current status and open items

- Domain ownership and dependency direction: **DEFINED / PROPOSED**.
- Command/event/query distinction and representative flows: **DEFINED / PROPOSED**.
- Update cadence principles and transaction integrity: **DEFINED / PROPOSED**.
- Exact tick rates, simulation values, AI cadence, population limits and combat rules: **OPEN / governed by product decisions and profiling**.
- Godot-specific implementation/API validation: **NOT RUN**.
- Unit, integration, performance and runtime tests: **NOT RUN**.
- Production is authorized within the approved scope under DEC-065 while management stages 4–8 continue. This does not authorize unresolved decisions or waive validation and acceptance gates.

## 30. World/session lifecycle, time model and simulation consistency (proposed) — 2026-12-22

**Purpose:** define how an MVP run is created, advanced, paused, saved, restored and closed, and how world identity/time remain coherent across those transitions. This is a technical proposal only. It does not decide gameplay time scale, pause policy, survival rates, save triggers, world-generation rules or other player-facing behavior.

### 30.1 Session lifecycle and transition ownership

SessionController should own the high-level lifecycle through explicit states. A candidate state model is:

- **Booting:** load static configuration and validate required content; no gameplay simulation advances.
- **Menu/Ready:** no active run simulation; a new-run or load request may be accepted.
- **CreatingRun:** construct the selected MVP world instance, initialize run-owned domains and validate required identities before exposing control.
- **Running:** gameplay simulation advances according to the approved time and pause policy.
- **Paused:** simulation advancement is suspended according to the eventual product pause rule; presentation may continue for menus and settings.
- **Saving:** capture a consistent snapshot and complete the persistence transaction; gameplay advancement during this state must follow one explicit policy rather than an accidental mixture.
- **Loading:** validate and migrate save data in an isolated model, construct/restore the target session, then activate it only after restoration succeeds.
- **RunEnded:** the run has reached an approved terminal outcome; no ordinary gameplay simulation continues.
- **ShuttingDown:** stop producers, resolve or reject pending operations safely, release session-owned resources and return to a non-running state.

Only SessionController may authorize transitions between these lifecycle states. Each transition should have:
1. a defined source and destination state;
2. preconditions and validation;
3. an explicit success/failure result;
4. a policy for pending interactions, transactions and save operations;
5. a rollback or safe fallback when activation fails.

A failed load must not leave a partially restored world active. A failed new-run construction must not be reported as a playable session. Repeated or out-of-order transition requests should be rejected or safely coalesced according to a documented rule.

### 30.2 Separate clocks and time domains

Do not use one ambiguous "time" value for every system. Keep these concepts distinct:

- **Render time:** presentation cadence controlled by rendered frames; never authoritative for survival progression or world simulation.
- **Physics time:** fixed engine physics-step cadence for movement and collision.
- **Simulation/game time:** authoritative elapsed time used by gameplay systems such as needs, timed effects and AI scheduling.
- **Session elapsed time:** duration measured for the active run/session; whether it includes paused/menu periods is a product/analytics decision and should not be conflated with game time.
- **Calendar/world time:** optional in-world clock/calendar representation derived from authoritative simulation time if the approved design requires it.
- **Monotonic real time:** a non-wall-clock source for measuring elapsed real duration inside a running process. It must not be replaced by local date/time, which can jump due to clock edits or time-zone changes.

The MVP should initially implement only the time domains required by approved features. Do not add a calendar, seasons, offline progression or elaborate time service solely for hypothetical future systems.

### 30.3 Simulation advancement and frame-rate independence

- Gameplay progression must be based on elapsed simulation time or a controlled fixed-step accumulator, never on "amount per rendered frame".
- Physics-sensitive movement and collision should use the engine's fixed physics process. Systems that need a stable simulation step should consume a controlled simulation delta rather than independently reading render delta.
- For lower-frequency systems (for example, survival needs or scheduled AI decisions), use explicit elapsed-time accumulation and bounded catch-up work.
- Define a maximum catch-up policy to prevent a long stall or debugger pause from causing an unbounded burst of simulation steps. The chosen behavior must not silently invent elapsed gameplay time.
- Do not promise bit-for-bit deterministic replay from a fixed timestep alone. Physics, navigation, floating-point behavior, engine/platform differences and update ordering may still affect outcomes.
- If reproducible world construction is later required, isolate deterministic generation inputs and versioned generation rules from runtime simulation; do not treat that as proof that the entire simulation is deterministic.
- Numerical step sizes, accumulator limits, AI update cadence and survival update intervals remain OPEN pending implementation constraints, profiling and approved gameplay tuning.

### 30.4 Pause, stall, focus loss and process suspension

The product must explicitly choose what happens when the player pauses, opens settings, loses window focus, minimizes the application, the OS suspends the process, or the application is closed. These cases are not interchangeable.

Technical requirements:
- Route pause/resume through SessionController; individual gameplay systems must not independently infer pause state from UI visibility.
- A paused session must not continue advancing gameplay time unless a deliberately approved feature requires a limited exception.
- UI animation/audio behavior during pause is presentation policy and must not accidentally advance gameplay state.
- On resume after a long process stall, apply the documented catch-up/clamp policy; do not convert the entire wall-clock gap into survival damage or AI movement by accident.
- Offline progression while the application is closed is not part of the MVP architecture unless separately approved. Do not calculate it from the system clock by default.
- Focus-loss auto-pause, pause availability during combat and save-on-quit behavior remain product decisions.

### 30.5 World identity, authored MVP and future generation boundary

For the MVP:
- Treat the compact connected neighborhood as a deliberately authored or controlled world sample.
- Give the run a stable world identity and each persistent authored entity a stable ID consistent with Section 28.
- Keep world identity, run identity, content/build version and save-schema version as distinct fields; they answer different compatibility questions.
- A new run creates a new run identity. Loading restores the identity recorded in the save rather than silently generating a different world.
- Do not introduce production-scale chunk streaming, procedural city generation or seed-based district assembly as an MVP dependency.

For the longer-term product direction:
- A future generated city may require a world seed, generator version, content catalog version and deterministic mapping from generated coordinates/regions to persistent IDs.
- Seed alone is not sufficient for compatibility if generation algorithms, content definitions or placement rules change.
- Any future generator must define how authored exceptions, player modifications, removed content and persistent entities reconcile across versions.
- Keep these future concerns behind a documented world-construction boundary so the authored MVP does not carry a speculative procedural-generation framework.

Whether a seed is user-visible, fixed, random or selected per run remains OPEN for the full-product design and is not required for the authored MVP sample.

### 30.6 Save/load consistency across lifecycle transitions

- SaveCoordinator requests a snapshot only from a stable lifecycle state and at a defined transaction boundary.
- A snapshot must identify the world/run it belongs to and include the relevant content/build compatibility metadata defined by the eventual save contract.
- Loading should validate the envelope and references before mutating the active session; construct/restore into an isolated target session where practical.
- Do not permit two overlapping save/load operations to race over the same active session or file set. Serialize or explicitly reject conflicting lifecycle operations.
- If save is allowed during gameplay, define whether simulation is paused or continues while the snapshot is captured. The snapshot must still represent one coherent logical point in time.
- A successful file write is not equivalent to a successful session transition; report save completion and load activation as separate confirmed outcomes.
- Exact save triggers and player-facing behavior remain governed by Section 28.8 and future product decisions.

### 30.7 Verification scenarios

Design and later test the following cases:
- create a new authored MVP run and verify its world/run identities are unique and internally consistent;
- pause and resume repeatedly without simulation-time drift;
- compare survival progression across different render frame rates while holding simulation elapsed time constant;
- simulate a long frame stall and verify the bounded catch-up policy;
- lose focus/minimize/resume under each approved focus policy;
- request save during a multi-domain transaction and verify a coherent snapshot boundary;
- reject overlapping save/load requests without corrupting the active session;
- load a save for the same authored world and verify identity/reference integrity;
- reject or recover from a save whose world/content compatibility metadata is unsupported;
- verify that application closure does not create unintended offline progression;
- confirm that the MVP world path does not invoke or depend on a future procedural city generator.

These are planned verification scenarios, not completed tests.

### 30.8 Current status and open items

- Session lifecycle ownership and candidate states: **DEFINED / PROPOSED**.
- Separation of render, physics, simulation, session and real-time clocks: **DEFINED / PROPOSED**.
- Frame-rate-independent progression and bounded catch-up principles: **DEFINED / PROPOSED**.
- MVP authored-world versus future procedural-generation boundary: **DEFINED / PROPOSED**.
- Exact pause/focus-loss/quit policy, game-time scale, calendar semantics and offline progression: **OPEN / product decisions**.
- Fixed-step size, catch-up limits, time accumulation implementation and deterministic guarantees: **OPEN / implementation and profiling**.
- World/run identity fields and compatibility metadata: **PROPOSED / to be reconciled with the final save schema**.
- Godot-specific lifecycle/time API validation: **NOT RUN**.
- Runtime, frame-rate variance, stall, save/load and identity tests: **NOT RUN**.
- This section authorizes no project scaffold, production code, production assets or runtime work before the Stage 0–8 gate and explicit production-plan approval.

## 31. Module dependency graph, interface contracts and composition boundaries (proposed) — 2026-12-22

**Purpose:** turn the ownership and data-flow rules in Sections 12 and 29 into a practical module-boundary proposal. This section is a design aid, not a finalized Godot project structure or authorization to create files/scenes.

### 31.1 Dependency rules

Use a directed dependency model. A module may depend on a narrower contract exposed by another module, but must not reach into its private mutable state.

| Consumer | May depend on | Must not depend on |
|---|---|---|
| Input adapters | Player action interfaces, UI navigation interfaces | Inventory internals, health fields, world persistence implementation |
| Player controller | Movement configuration, physics/world query interfaces, interaction request interface | HUD nodes, save files, zombie internal state |
| Interaction coordinator | Interactable contract, player/world query interfaces, validated command results | Concrete container/door internals or inventory storage fields |
| Interactable implementations | Static definitions and narrow inventory/resource command interfaces | UI nodes, session lifecycle internals, direct save-file APIs |
| Survival domain | Approved need definitions, simulation-time input, validated consume effects | HUD widgets, input devices, render frame timing |
| Inventory domain | Item definitions, capacity/quantity rules, validated domain commands | Container scene internals, UI controls, persistence file paths |
| Zombie AI | Perception observations, navigation interface, attack request contract | Player health/inventory internals, HUD, save serializer |
| Health/damage domain | Damage request data, approved combat rules, target identity/validation interface | Zombie decision state, animation nodes, UI layout |
| Shelter progression | Approved progression inputs and owned state | Full settlement simulation, presentation nodes |
| UI/audio | Read-only view models and domain events; intent/request interfaces | Authoritative gameplay mutation and persistence internals |
| Save coordinator | Snapshot/restore contracts and lifecycle authorization | Private domain fields or scene-tree traversal as the source of truth |
| Session controller | Narrow lifecycle interfaces for owned runtime domains | Private gameplay algorithms and per-frame implementation details |

Dependency direction should remain inward toward stable domain contracts and outward toward presentation adapters. Avoid cyclic module references. If two modules need to coordinate, use a narrow application-level coordinator or a typed command/result boundary.

### 31.2 Suggested module layers

A candidate logical layering is:

1. **Foundation/configuration:** static definitions, IDs, typed result/error categories, shared value types and version metadata. Must remain small; it is not a dumping ground for global helpers.
2. **Domain logic:** survival, inventory, health/damage, interaction rules, zombie decision state and shelter progression. Owns authoritative mutable state and rules.
3. **World/actor adapters:** player and zombie actors, interactable scene adapters, navigation and world-query adapters. Translate engine/scene behavior into domain requests and observations.
4. **Application orchestration:** SessionController, interaction routing where cross-domain coordination is required, save lifecycle coordination and run construction.
5. **Presentation:** UI, audio, camera feedback, animation presentation and input mapping. Reads view data and emits intents.
6. **Persistence boundary:** serialization, schema validation, migration and local file transactions. It depends on domain snapshot/restore contracts, not on arbitrary scene nodes.

These are logical responsibilities, not a requirement to create six folders or assemblies. A small MVP may combine closely related modules while preserving ownership and dependency direction.

### 31.3 Interface contract shape

Prefer small, explicit contracts. Each contract should define:
- request/input data and its validation responsibility;
- success result and expected rejection categories;
- emitted event(s), and the point at which publication is valid;
- read-only query/snapshot shape where needed;
- lifecycle availability (which session states permit the operation);
- persistence participation (whether the owned state is saved and restored);
- stable identity requirements and versioning implications.

Avoid exposing mutable dictionaries, scene-node references or unrestricted setters across module boundaries. Use typed data transfer values or immutable snapshots for cross-domain reads. Engine-specific objects should remain at adapter boundaries unless a concrete requirement makes that impossible.

### 31.4 Composition and scene-tree boundary

The Godot scene tree should compose runtime objects and engine adapters, not become the only representation of game state.

- Scene nodes may own physical/presentation components such as collision shapes, meshes, animation players, cameras, navigation agents and audio emitters.
- Domain state may live in focused RefCounted/Node-based objects or other suitable structures after the engine decision and API review; the final representation is not selected here.
- A node's path, instance ID or parent chain must not be used as a persistent domain identity.
- Scene instantiation should receive validated configuration/identity explicitly rather than searching globally for arbitrary nodes.
- Runtime registration/unregistration should be explicit for persistent entities and world-query participants.
- Scene teardown must unregister owned participants before releasing references; stale registry entries must be detectable.
- Avoid both extremes: a monolithic scene with all logic in one script, and a speculative micro-module architecture with excessive indirection for a compact MVP.

### 31.5 Godot-specific implementation mapping — deferred

Potential Godot mechanisms include scenes/nodes for composition, Resources for static definitions, signals for notifications, typed GDScript or another approved scripting boundary for contracts, and autoloads only for genuinely application-wide services.

No mechanism is adopted solely because it exists in the engine. Before implementation, validate in the selected Godot version:
- lifetime and ownership semantics of candidate domain objects;
- typed signal and callable behavior needed by contracts;
- resource loading and reference behavior;
- scene instantiation and teardown ordering;
- testability of domain logic outside a full rendered scene;
- serialization boundaries and stable-ID validation.

The final folder layout, class names, autoload list, script language, and exact node composition remain OPEN until engine approval and detailed implementation planning.

### 31.6 Boundary violation examples

Reject or flag these patterns during review:
- HUD directly setting hunger, thirst, health or inventory quantity;
- ZombieActor directly writing PlayerActor health;
- a container directly modifying InventoryState's private collection;
- SaveCoordinator serializing every node by walking the scene tree;
- SurvivalState reading render delta or querying a HUD node;
- gameplay domains depending on concrete audio/animation nodes;
- persistent identity derived from a scene path or transient instance ID;
- two modules importing each other's private implementation to complete one action.

Preferred alternatives are validated commands, read-only snapshots, domain events and narrow coordinator contracts.

### 31.7 Verification plan and current status

Design-time review should trace each MVP action across the dependency graph and verify there is one authoritative state owner. Later implementation tests should cover:
- domain logic execution without rendering or scene-tree dependencies where practical;
- rejected commands leaving all authoritative state unchanged;
- event emission only after successful state transitions;
- scene registration/unregistration without stale persistent references;
- save snapshot/restore through contracts rather than arbitrary node traversal;
- static dependency checks or code review for prohibited cycles and private-state access;
- scene teardown and failed run construction without leaked active participants.

**Current status:**
- Logical dependency direction and layer proposal: **DEFINED / PROPOSED**.
- Cross-module contract checklist and scene/domain boundary: **DEFINED / PROPOSED**.
- Final Godot class/folder/node mapping and scripting choice: **OPEN**.
- Godot-specific API/lifetime validation: **NOT RUN**.
- Dependency, unit, integration and teardown tests: **NOT RUN**.
- This section authorizes no scaffold, code, production assets or runtime work before the Stage 0–8 gate and explicit production-plan approval.

## 32. Reproducible build, asset-import and release pipeline (proposed) — 2026-12-22

**Purpose:** define how source content becomes an importable engine project and a verifiable test/release artifact, while preserving zero-cost operation and clear source-of-truth ownership. This is a pipeline design proposal; no CI workflow, build script, export preset, asset batch or release has been created.

### 32.1 Source-of-truth and generated-output policy

Keep editable source and generated output distinct:

- **Project source:** version-controlled game code, project configuration, authored scenes, source data, import settings, export configuration and documentation.
- **Art source:** editable source files such as .blend, original texture/audio source and provenance/license records, where applicable.
- **Interchange files:** approved engine-neutral handoff formats such as .glb for 3D content; these are derived deliverables and should not silently replace editable originals.
- **Engine-generated/import cache:** reproducible imported resources, shader caches, editor metadata and temporary build products. Exclude regenerable caches from version control unless a documented engine-specific reason requires otherwise.
- **Test/export artifacts:** versioned outputs produced by a known source revision and export configuration. Keep them separate from editable source and identify the exact source commit.

A generated file must never become the only surviving copy of valuable authored work. Before excluding any path, verify that it is genuinely reproducible and not the sole source of an asset, setting or identity.

### 32.2 Asset import contract

Each production asset should pass a controlled intake path:

1. Identify the asset's intended runtime role and owning content domain.
2. Verify source ownership, exact license/version, attribution and modification permissions under Section 19.
3. Preserve the editable original and provenance record.
4. Convert/export to the approved interchange format using recorded tool/version settings.
5. Import into the selected engine version and inspect scale, axis/orientation, pivots, materials, texture references, skeleton/animation, collision intent and naming.
6. Validate runtime readability and performance in a representative scene before approval.
7. Record the accepted asset revision and any required re-export/import steps.

For the MVP, prefer a small, controlled set of formats and explicit exceptions. Do not add converters, plugins or automated asset services without a demonstrated need, license review and zero-cost verification.

### 32.3 Version and compatibility manifest

Every testable build should be traceable to a compact manifest containing, as applicable:

- repository and exact source commit;
- engine version and build identifier;
- renderer and graphics/API configuration;
- export preset/platform/architecture;
- import-tool versions and relevant conversion settings;
- asset/content revision or manifest hash;
- save-schema compatibility version;
- build configuration (debug/release and relevant feature flags);
- build timestamp as metadata only, not as a compatibility key;
- known limitations and test status.

Do not rely on a human-readable version label alone. The exact source revision and toolchain identity are the minimum reproducibility anchors.

### 32.4 Local build and export workflow

The candidate workflow is:

1. Start from a clean, identified source revision.
2. Open/import with the pinned engine version and capture import errors/warnings.
3. Run available static validation and project-level checks.
4. Export using a named, reviewed preset.
5. Launch the exported artifact in a clean test location rather than relying only on editor play mode.
6. Execute the approved smoke/regression scenarios and record machine, driver, renderer and result metadata.
7. Archive the artifact and its manifest only when the test result and source revision are known.

Editor success is not equivalent to export success. A successful export is not equivalent to a passed runtime test. A local test result is not a claim of compatibility with all player hardware.

### 32.5 Zero-cost automation and CI boundary

- Local, deterministic validation is the default baseline and must remain usable without a hosted runner.
- Hosted CI may be considered only after checking the current plan's included quotas, runner availability, storage/artifact limits, repository visibility requirements and whether the workflow can complete without paid minutes or services.
- Do not assume GitHub Actions, remote build machines, cloud storage, remote asset processing or third-party CI are unlimited or free for this project.
- No workflow may silently trigger paid usage, require a paid secret/service, or upload proprietary/unlicensed assets to an external service.
- If a hosted workflow is not verifiably zero-cost, keep it disabled and use documented local checks.
- Automation should initially validate source consistency and build/test steps; it must not merge PRs, publish releases or distribute artifacts without the required explicit approval.

### 32.6 Artifact integrity and release traceability

For every candidate release artifact:
- record the exact source commit and build manifest;
- calculate and store a cryptographic hash for the produced file;
- retain the test report and known-issues record alongside the artifact;
- distinguish internal QA builds, review builds and public releases;
- verify that included third-party content has compatible redistribution rights;
- never label an artifact "Passed", "Release Candidate" or "Released" unless the corresponding gate was actually completed.

Public release, publication, signing, distribution and any paid store/service interaction remain subject to explicit user approval and the governance rules.

### 32.7 Repository hygiene and large-file handling

- Keep source code, configuration, documentation and reasonably sized editable assets in the repository using a documented directory policy.
- Before adopting Git LFS or another large-file mechanism, verify account limits, bandwidth/storage quotas, collaborator access and long-term retrieval costs. Do not assume it is free at the required scale.
- Avoid committing regenerable caches, temporary exports, crash dumps and duplicate intermediate assets.
- Do not delete or rewrite existing project history or assets as part of pipeline setup without explicit approval and a verified backup.
- Establish size and provenance review before accepting large binary assets; exact thresholds remain OPEN until the actual asset profile is known.

### 32.8 Verification plan and current status

Later pipeline validation should cover:
- clean checkout/import on the pinned engine version;
- repeat import producing equivalent runtime content from unchanged source;
- missing or invalid source assets failing with actionable diagnostics;
- asset provenance and license records being complete;
- export from a clean revision and launch outside the editor;
- manifest identifying the exact source/toolchain/configuration;
- artifact hash matching the archived artifact;
- local validation working with network access disabled where practical;
- CI remaining disabled unless its complete cost and permission model is verified;
- release packaging excluding caches and including required license/attribution notices.

**Current status:**
- Source/interchange/cache/artifact separation: **DEFINED / PROPOSED**.
- Asset intake and provenance gate: **DEFINED / PROPOSED**, aligned with Section 19.
- Build manifest and local export workflow: **DEFINED / PROPOSED**.
- Hosted CI, Git LFS and large-file service adoption: **NOT APPROVED / cost and quota verification required**.
- Exact folder policy, asset-size limits, export presets and artifact retention: **OPEN**.
- Engine-specific import/export behavior and reproducibility: **NOT VALIDATED**.
- Clean build, export, offline and artifact-integrity tests: **NOT RUN**.
- No CI workflow, build script, export preset, production asset or release artifact has been created.
- This section authorizes no scaffold, production code, production assets or runtime work before the Stage 0–8 gate and explicit production-plan approval.




## 33. Offline diagnostics, structured logging and failure observability (proposed) — 2026-12-22

**Purpose:** make failures in the offline Windows MVP understandable, reproducible and supportable without telemetry, accounts, network services or paid monitoring. This section extends the failure categories in Section 29.7 and the build/test traceability in Section 32; it does not authorize implementation.

### 33.1 Diagnostic objectives and constraints

Diagnostics should answer, with minimal overhead:
- What operation was attempted, and which subsystem owned it?
- Did it succeed, get rejected by a valid gameplay rule, or fail technically?
- Which run/build/content revision was active?
- Can the failure be reproduced from a concise local report without exposing unnecessary user data?

Non-negotiable constraints:
- The game remains fully offline; no telemetry, automatic upload, remote crash reporting, account identity or network dependency.
- Diagnostics must not change gameplay outcomes or turn an expected rejection into a technical error.
- Logging must be bounded so a long session cannot grow files without limit or materially degrade frame time.
- A diagnostic failure must never prevent safe startup, valid gameplay, or preservation of a known-good save.

### 33.2 Severity and event taxonomy

Use a small, consistent severity vocabulary:
- **DEBUG:** high-volume development detail; disabled or heavily restricted in normal release builds.
- **INFO:** meaningful lifecycle milestones such as run creation, save completion, load recovery and clean shutdown.
- **WARNING:** recoverable unexpected condition or degraded behavior that merits review but does not invalidate the current operation.
- **ERROR:** an operation failed and its intended state transition did not complete.
- **FATAL:** the application cannot safely continue; capture best-effort diagnostics and terminate through the safest available path.

Keep gameplay outcomes distinct from technical failures:
- **Expected rejection:** insufficient item quantity, out-of-range interaction, unavailable target, invalid gameplay state. Return a typed result; do not flood error logs.
- **Recoverable technical failure:** missing content reference, failed optional asset load, failed save attempt with the previous valid save preserved.
- **Integrity-critical failure:** invalid required configuration, incompatible/corrupt save with no valid recovery, broken required runtime invariant.
- **Fatal process failure:** unrecoverable engine/application failure or corrupted state where continued execution is unsafe.

The owning domain decides whether a command succeeded. The diagnostics layer records the returned result; it must not infer success from the absence of an exception.

### 33.3 Structured record contract

A diagnostic record should use a stable, versioned field set where applicable:
- timestamp and monotonic sequence number;
- severity and event/category code;
- subsystem and operation name;
- concise human-readable message;
- run/session ID and relevant stable entity ID, when available;
- build/source commit, engine version and content-manifest identity;
- result classification (success, expected rejection, recoverable failure, fatal);
- causal error code and a bounded technical detail/stack trace when available.

Use stable event codes for automated filtering and human-readable messages for inspection. Do not make message text the only machine-readable identifier. Avoid dumping full object graphs, arbitrary scene trees, inventory contents or entire save payloads into logs.

### 33.4 Correlation and failure boundaries

- Assign a run/session correlation ID at run creation; retain it across events for that run.
- Where one player action crosses multiple systems, propagate a correlation/operation ID through the command, domain result and emitted events.
- Record the final outcome at the owning transaction boundary; lower-level diagnostic entries may provide context but must not imply the overall operation committed.
- For save/load, record slot identifier, schema version, stage reached and recovery outcome, but never copy the complete save contents into the log.
- For asset/import/runtime content failures, record the stable asset/content ID and build manifest identity, not machine-specific absolute paths unless a local diagnostic explicitly needs the path.

### 33.5 Local storage, rotation and privacy

- Store logs and crash-adjacent reports in an appropriate per-user writable application-data location, separate from the installation directory and save transaction files.
- Use bounded file size and a small rolling retention count; exact limits remain OPEN until real log volume and platform behavior are measured.
- Keep the current session log and a limited number of prior logs. Rotate only after safely closing or validating the next log file.
- Do not delete or overwrite save data when rotating diagnostics.
- Exclude passwords, credentials, personal identifiers, unnecessary file contents and unrelated machine/user data.
- Any user-initiated support bundle should show its contents and require explicit confirmation before export or sharing. No automatic upload is permitted.

### 33.6 Crash and abnormal-shutdown handling

- Capture best-effort last-known lifecycle state, active operation/correlation ID and build identity when the engine/application exposes a safe shutdown or crash hook.
- Do not assume a crash handler can run after every native crash, driver reset, power loss or forced termination.
- A startup recovery check may identify an unclean previous exit and preserve the preceding log for inspection; it must not claim the cause is known without evidence.
- Save integrity and recovery remain governed by Section 28. Diagnostics must not replace atomic save/backup guarantees.
- Never attempt complex file writes, scene traversal or save mutation from an unsafe crash callback.

### 33.7 Performance and failure-noise controls

- Logging on hot gameplay paths must be sampled, aggregated or disabled by default in release builds; never emit one record per frame or per perception poll.
- Rate-limit repeated equivalent warnings while preserving the first occurrence, a repeat count and the latest occurrence time.
- Do not suppress distinct error codes or the first actionable diagnostic.
- Measure logging overhead and disk growth during representative long-session tests before setting final release defaults.
- Diagnostic collection must not allocate large transient payloads or synchronously block critical gameplay operations without a justified integrity requirement.

### 33.8 Verification plan and current status

Later verification should include:
- each severity and result category maps to the expected record shape;
- expected gameplay rejection does not create an ERROR/FATAL record;
- a failed save is reported as failed and the previous known-good save remains intact;
- correlation IDs link a cross-domain operation without conflating separate actions;
- log rotation respects configured size/count and never touches save files;
- malformed/unwritable diagnostic storage degrades safely without blocking gameplay;
- release diagnostics contain no prohibited personal or save-payload data;
- repeated warnings are rate-limited while the first actionable failure remains visible;
- abnormal shutdown/startup recovery reports only what can be established from evidence;
- logging overhead and storage growth remain within later approved budgets.

**Current status:**
- Severity taxonomy, structured record fields and correlation principles: **DEFINED / PROPOSED**.
- Offline/privacy/retention and crash-handling policy: **DEFINED / PROPOSED**.
- Exact log path, format, size limits, retention count and release verbosity: **OPEN**.
- Godot 4.8 logging/crash-hook behavior and Windows storage semantics: **NOT VALIDATED**.
- Logging, rotation, privacy, crash-recovery and performance tests: **NOT RUN**.
- No telemetry, logger implementation, crash handler, support-bundle exporter or runtime code has been created.
- This section authorizes no scaffold, production code, production assets or runtime work before the Stage 0–8 gate and explicit production-plan approval.



## 34. Minimum supported development laptop and scalable quality envelope

### 34.1 Confirmed product direction

The user confirmed that AFTER ZERO must run on the user's current fixed laptop with acceptable visual quality and performance, while stronger PCs should provide better visual quality and/or performance. This changes the laptop from a development-only constraint into the weakest required player-hardware target as well.

Known baseline:
- CPU: Intel Core i3-1005G1, 2 cores / 4 threads.
- Memory: 4 GB RAM (3.8 GB usable).
- GPU: integrated Intel UHD; no discrete GPU.
- OS: Windows 10 Pro build 19044.1288.
- The laptop is non-upgradeable.

### 34.2 Architectural consequences

- Treat this laptop as the minimum target for feasibility and product acceptance, not merely as an editor workstation.
- Keep core gameplay, simulation rules, interaction, save integrity and essential visual communication available on the minimum configuration. Stronger hardware may improve presentation and throughput but must not unlock mandatory gameplay systems.
- Use scalable rendering and content budgets. The lowest profile must be intentionally designed and measured on the baseline laptop; higher profiles may increase render scale, shadow quality, lighting effects, geometry/LOD detail, vegetation density, particles and post-processing only where those costs are bounded.
- Avoid unbounded per-frame work, excessive dynamic lights/shadows, high-overdraw effects, unnecessary transparency, dense simultaneous AI updates and memory-heavy asset duplication. Prefer authored limits, LOD/culling, staggered non-critical simulation and compact reusable assets; validate each choice in the actual project.
- Keep editor workflow and runtime budget separate: the editor may be memory-constrained even when an exported build performs acceptably. Conversely, successful editor launch does not prove the exported game meets its target.
- Stronger-PC profiles are a quality uplift, not a reason to increase the baseline game's essential CPU/RAM/GPU requirements.

### 34.3 Evidence gates — no invented performance promises

The phrase “acceptable performance” is confirmed as a product requirement, but numerical acceptance criteria are not yet approved. Do not invent FPS, 1% low, frametime, resolution, RAM or VRAM thresholds. Once a minimal representative playable build exists and production is authorized:
1. Confirm installed Godot version and editor stability on the laptop.
2. Build and export a reproducible test build with pinned settings.
3. Profile representative worst-case gameplay, including camera view, scene complexity, AI population and effects at the intended low profile.
4. Record resolution, renderer/API, driver, build commit, settings, warm-up, repeated frame-time distributions, CPU/GPU load where available, peak process memory, load times, stutter and crash behavior.
5. Define pass/fail gates with the user based on observed usability and repeatable measurements; do not substitute editor FPS for exported-build performance.
6. Compare stronger-PC profiles only after the minimum target is stable.

### 34.4 Current status and restrictions

- Product direction: **CONFIRMED**.
- Exact resolution, FPS/frametime, RAM/VRAM budgets and Low-profile values: **OPEN**.
- Godot engine approval and renderer selection: **OPEN**.
- Editor launch, exported build, runtime profiling and benchmark on the laptop: **NOT RUN**.
- No project scaffold, benchmark scene, game code or production assets are authorized by this section. Existing Stage 0–8 gate and explicit production-plan approval remain in force.



## 35. Quantified laptop performance target — 40 to 50 FPS

### 35.1 Confirmed target

The user requests AFTER ZERO to achieve at least the 40–50 FPS range on the fixed baseline laptop. Operational interpretation:
- **40 FPS:** minimum target floor in ordinary representative gameplay scenes.
- **50 FPS:** preferred target for a smoother experience.
- These are design/acceptance targets, not measured results or a performance guarantee.

Baseline remains Intel Core i3-1005G1 (2C/4T), 4 GB RAM (3.8 GB usable), integrated Intel UHD Graphics, Windows 10 Pro. The low graphics profile must preserve acceptable visual quality while pursuing this target. Stronger PCs should scale upward in quality and frame rate.

### 35.2 Frame-time interpretation

- 40 FPS corresponds to approximately 25 ms per frame.
- 50 FPS corresponds to approximately 20 ms per frame.
- Average FPS alone is insufficient. Benchmark reports must include frame-time distribution, sustained behavior, stutter/spikes and, when the measurement method supports it, 1% low.

### 35.3 Still-open benchmark contract

The following are not yet specified and must not be guessed: output resolution, exact representative/worst-case scene, duration/warm-up, acceptable 1% low, permitted frame-time spikes, peak process memory and thermal/power conditions. Define these before final acceptance testing. Test exported builds, not editor FPS alone.

### 35.4 Validation and contingency

No project build or benchmark has been run; target attainment is **NOT VERIFIED**. Once production is authorized, create repeatable benchmark scenes, profile the exported low preset on the laptop, record hardware/driver/renderer/build/settings and memory/frame-time data, then assess the 40 FPS floor and 50 FPS preferred target. If evidence shows a shortfall, optimize scene budgets, simulation scheduling, asset memory and rendering costs; do not silently lower the approved target. Revisit scope or the target only through an explicit user-approved decision.

**Status:** 40–50 FPS target **CONFIRMED**; resolution and detailed pass/fail contract **OPEN**; implementation and tests **NOT RUN**.



## 36. Resolution flexibility under the confirmed laptop performance target

### 36.1 Confirmed direction

The user confirmed that 1080p is not a mandatory requirement on the minimum target laptop. If 1080p prevents acceptable visual quality while meeting the confirmed 40 FPS floor / 50 FPS preferred target, a lower output resolution and/or render scale is acceptable. The performance target itself is not reduced by this decision.

### 36.2 Design and validation rules

- Do not hard-code 1080p as the minimum-device acceptance resolution.
- Keep output resolution, internal render scale and UI scaling as distinct settings; preserve readable UI and correct aspect ratio when render scale changes.
- Evaluate native 1080p and reasonable lower-resolution/render-scale candidates on the actual exported Low-profile build. Do not choose a lower value in advance without evidence.
- Report visual quality, frame-time distribution, stutter, 1% low where measurable, peak process memory and sustained behavior for each candidate.
- Stronger systems may offer higher output resolution and/or render scale through scalable profiles, without changing gameplay rules or required functionality.

### 36.3 Status

- 1080p mandatory on baseline laptop: **REJECTED**.
- Flexible output resolution / render scale: **CONFIRMED**.
- Exact output resolution, render scale and UI scaling rules: **OPEN**.
- 40 FPS floor / 50 FPS preferred target: **UNCHANGED / CONFIRMED**.
- Exported-build measurements: **NOT RUN**.




## 37. Godot 4.8 baseline and first executable foundation

### 37.1 Engine baseline

The user confirmed that Godot **4.8** is installed on the Windows development laptop. The initial project is configured for Godot 4.8. This confirms the installed engine baseline; it does not by itself validate editor stability, imports, scene parsing, export templates or runtime behavior.

### 37.2 Initial renderer choice

The first project configuration uses Godot's **Compatibility** rendering method as a provisional low-overhead starting point for the integrated Intel UHD GPU. This is not a final renderer ADR and is not a claim that Compatibility has been benchmarked or proven to meet the target. Revisit only with measured evidence if required.

### 37.3 First foundation scope

The initial source foundation contains a main 3D scene, simple collidable ground, primitive player placeholder, orthographic isometric-style camera and camera-relative WASD/arrow-key movement. Dynamic shadows are disabled in the initial scene to keep the first test deliberately inexpensive. No production art, zombie AI, survival systems, save system or final UI is implemented in this milestone.

### 37.4 Verification state

- Godot version reported by user: **4.8**.
- Project files committed to a dedicated production branch.
- Local import, parse, scene launch and movement: **PENDING USER-SIDE VERIFICATION**.
- Renderer benchmark, exported Windows build and 40 FPS / 50 FPS performance targets: **NOT VERIFIED**.
- The user has explicitly authorized production to begin before Stages 4–8 are complete. Those planning stages remain outstanding and should proceed in parallel where appropriate; they are no longer a blanket prohibition on implementation.


## 38. Automated smoke-test baseline

A GitHub Actions workflow has been added at `.github/workflows/godot-smoke-test.yml`. It is intended to download the Godot 4.8 Linux headless binary, import/parse the project in editor headless mode, and launch the main scene headlessly for a short smoke run. This provides unattended regression detection without requiring the user to test intermediate builds.

The workflow file has been committed and read back exactly. At the time of this record, no workflow run result has been returned; its operational success remains **PENDING**. A passing Linux headless smoke test would not prove Windows export correctness, target-laptop performance, visual quality, or the 40–50 FPS goal. Those require separate validation and evidence before the first deliverable release.


## 39. First zombie encounter slice

The prototype now includes one zombie placeholder and a deliberately bounded AI state loop: idle outside detection range, direct pursuit within detection range, and periodic damage while inside attack range. The player exposes a bounded health value and damage receiver; a minimal HUD reads and displays that value. This is intentionally a low-cost first encounter, not the final zombie architecture: navigation/pathfinding, obstacle avoidance, patrol/investigation, animation, death/respawn, crowd behavior and performance profiling remain out of scope or open.

The scene and scripts were committed and read back from GitHub. Runtime behavior is not verified because no Godot executable is available in the current execution environment and the user has deferred manual testing until the first deliverable release. The headless GitHub Actions workflow has been configured, but no run result has been returned yet.


## 40. CI runner provisioning limitation

The workflow is recognized as active by GitHub, but observed job attempts terminate before the first step. Job metadata shows `runner_id: 0`, no step records, and no downloadable job log. This is recorded as a CI runner/provisioning or account-level Actions execution block, not as a project-code failure. Workflow triggers were narrowed to relevant pull-request paths and manual dispatch to reduce duplicate runs. Godot import/parse and headless scene launch therefore remain **NOT RUN** until a runner actually executes the workflow.


## 41. First survival and scavenging prototype

The player now tracks health, hunger and thirst. Hunger and thirst decrease at provisional prototype rates; pressing E collects the nearest resource pickup within the interaction radius. The main scene contains one food pickup and one water pickup, each restoring its associated stat. The HUD displays all three values. Rates, amounts and interaction distance remain tuning placeholders and are not final balance decisions. These systems are source-complete for the initial slice but have not been runtime-verified.


## 42. Safehouse and local persistence slice

A simple three-sided safehouse has been added as a low-cost static scene with colliding walls and an open entrance. The E interaction checks for a nearby safehouse before checking scavenging pickups. Interacting with the safehouse calls the SaveManager autoload and reports success/failure through the HUD.

The initial local save format is versioned JSON under `user://after_zero_save.json`. Version 1 stores player health, hunger, thirst and world position. Writes go to a temporary file, rotate the previous primary save to a backup, then rename the temporary file into place; if finalization fails, the prior save is restored. Loading validates the version and position array, clamps numeric survival values, and attempts the backup when the primary file cannot be parsed. The player loads a compatible save during startup.

This is an initial single-slot persistence implementation, not a final save architecture. Schema migrations, multiple slots, world/entity persistence, corruption recovery UX and release-level durability testing remain open. Runtime behavior is not verified; no Godot executable is available in the current environment and GitHub Actions runners have not started.


## 43. Survival consequence, death state and automated smoke tests

The initial survival loop now has a consequence: if hunger or thirst reaches zero, the player takes 5 health damage every 5 seconds until the depleted meter is restored or health reaches zero. This is a prototype tuning value, not a final balance decision. At zero health the player enters a terminal death state, movement and interaction stop, and R reloads the main scene. The zombie stops pursuing/attacking a dead target. Dead player state cannot be saved.

A headless integration script at `tests/smoke_test.gd` is intended to validate main-scene instantiation, required scene objects and groups, save/load value round-trip, backup rotation and corrupt-primary fallback, rejection of dead saves, and starvation damage. It protects pre-existing user save files by moving them aside and restoring them after the test; it aborts if preservation cannot be guaranteed. GitHub Actions now runs this suite after import and scene launch and watches the `tests/**` path. The test suite is committed but has not run. Godot parse/runtime correctness is still unverified until the workflow actually executes on a runner.


---

## Production implementation status addendum — 2026-12-23

The earlier draft statements in this document that prohibit implementation before management stages 0–8 are superseded by the approved production authorization in `docs/PRODUCT_SCOPE.md` and DEC-065. They are retained as historical draft text, not an active production gate.

The current production branch has a bounded MVP implementation in progress. Source systems now cover the first survival loop, searchable resource containers, a limited inventory, a one-step safehouse progression outcome, a supply-run objective, pause/save controls, and a Windows export configuration. This does not mean the long-term product architecture is fully implemented: city streaming, full community simulation, succession, advanced zombie perception, and other deferred systems remain outside the MVP.

The architecture remains a draft where its open decisions are explicitly marked. The current renderer is still a provisional Compatibility choice, not a benchmark-approved final selection. The Windows export preset is committed, but no exported binary or runtime verification is claimed.


## Persistence implementation addendum — schema v4 — 2026-12-23

The production save contract now captures player health/needs/position, inventory, searchable-container state, consumed loose pickups, baseline zombie health/death state, safehouse progression, and objective completion. The loader validates the schema before applying it and retains migration paths for schema versions 1–3. This is an MVP persistence boundary; it is not full world/chunk persistence.


---

## Stage 3 final architecture baseline — DESIGN COMPLETE (2026-12-23)

**Authority:** This addendum is the current controlling Stage 3 decision record for the approved AFTER ZERO MVP. It supersedes earlier draft statements in this document that described Godot 4.8 as merely a candidate, prohibited implementation, or left every baseline choice undecided. It does not claim that any Godot runtime test or performance benchmark has passed.

### 1. Engine and renderer baseline

- **Engine:** Godot 4.8 — CONFIRMED as the MVP engine baseline in the approved Stage 3 technical baseline. (DEC-066 refers to the later final-game personal playtest policy, not the engine choice.)
- **Renderer:** Godot Compatibility / GL Compatibility — provisionally configured as the initial validation candidate. It is not a final renderer selection; suitability must be confirmed by import/runtime and exported-build comparison on the DEC-062 target and stronger representative hardware.
- The Compatibility choice is a selected baseline for the first integrated build, not a benchmark pass. The Godot validation gate must check import, scene launch, rendering correctness, exported build and performance. Change renderer only if measured failure or a material visual requirement justifies it; record any change as a decision.
- No parallel engine migration or renderer experimentation is authorized while the current baseline is being validated.

### 2. Product and world architecture

- Windows PC, single-player, fully offline; stylized 3D elevated oblique/isometric presentation.
- MVP is a compact, connected, controlled/authored neighborhood, not a production-scale procedural city or chunk-streaming system.
- One player, one baseline zombie archetype, bounded searchable containers and loot, limited inventory, hunger/thirst survival loop, one safehouse progression outcome, supply-run objective, pause/restart and local persistence.
- Full community simulation, generational succession, multiplayer, large hordes, full medical simulation, vehicles, broad destruction and production-scale city generation remain outside MVP.
- Keep gameplay state, static definitions, scene presentation, UI and persistence responsibilities separated. Persistent world objects use stable IDs and validate state before applying saves.
- Current schema-v4 implementation is the approved MVP persistence boundary; schema migrations 1–3 are retained. It is not a commitment to full-world/chunk persistence.

### 3. Content and toolchain baseline

- **3D authoring:** Blender, using original project assets.
- **Interchange:** glTF 2.0 / GLB for model, material and animation handoff into Godot.
- **Runtime and project integration:** Godot-native scenes, resources, scripts and import settings.
- Git/GitHub remains the source-control and review system.
- Every adopted asset must have its source, license, permitted commercial use and any attribution/redistribution conditions recorded before inclusion. No old 2D pixel-art, 2.5D pipeline or unverified legacy asset is implicitly approved.
- No paid service, paid plugin, paid asset, API credit or cloud runtime may become a required dependency.

### 4. Graphics and performance policy

- Four user-facing quality tiers: Low, Medium, High and Ultra.
- Auto-Detect may recommend a conservative profile, but application requires user confirmation; manual control remains available.
- Profiles may scale render resolution/scale, texture quality, shadows, lighting/AO, geometry/LOD, vegetation/clutter, effects and post-processing. They must not alter gameplay rules or simulation requirements.
- The minimum known target remains the user's fixed Intel Core i3-1005G1 / 4 GB RAM / Intel UHD / Windows 10 Pro laptop (DEC-062). Stronger PCs should scale quality upward.
- Performance target remains 40 FPS floor and 50 FPS preferred (DEC-063). Resolution is flexible; 1080p is not mandatory on the minimum target (DEC-064).
- These are acceptance targets, not measured results. Exact resolution, frametime distribution, 1% low, memory ceiling and scene stress cases are determined and recorded during the Godot exported-build validation. No target is silently lowered.

### 5. Technical risk and mitigation disposition

| Risk | Current mitigation / disposition |
|---|---|
| 3D camera readability and interior occlusion | Fixed elevated oblique/isometric camera direction; use deterministic roof/upper-wall visibility rules and validate a representative building in Godot |
| Zombie navigation and perception | Keep MVP to one baseline archetype and bounded neighborhood; validate collision/navigation and encounter behavior in Godot |
| Persistence integrity | Versioned schema v4, validation-before-apply, backup/recovery path and migration coverage; execute the authored smoke suite in Godot |
| Renderer and integrated-GPU performance | Compatibility baseline, scalable quality tiers and flexible render scale; measure exported Low profile on the minimum target |
| Asset licensing and provenance | Blender/glTF baseline; per-asset provenance/license record; reject unverified legacy assets |
| Scope growth | Approved MVP inclusions/exclusions in PRODUCT_SCOPE.md remain controlling; scope change requires explicit review and approval |

### 6. Stage 3 exit decision

**Stage 3 — Technical Architecture and Technology Plan: DESIGN COMPLETE.**

All non-runtime planning decisions required to implement and validate the approved MVP are now recorded: engine baseline, renderer baseline, product/world boundaries, scene/system ownership principles, persistence boundary, content pipeline, graphics-profile policy, performance targets, risks and mitigations.

The sole remaining technical gate is **Godot 4.8 validation**. It includes project import/parser, main-scene launch, the committed 153-assertion smoke suite, save/load and migration behavior, Windows x86_64 export, clean launch, and exported-build performance/stability on the minimum target. These checks are NOT RUN / NOT VERIFIED until actual execution evidence exists.

This design closure does not claim a deliverable build, does not waive QA, and does not request manual testing from the user before the first deliverable is ready.


## P1-A implementation contract addendum — 2026-12-23

P1 persistence and clock details are specified in `docs/P1_STATE_CLOCK_CONTRACT.md`. This addendum narrows the proposed architecture for the P1 workstream: SessionController is the sole authority for simulation advancement and lifecycle; a monotonic integer simulation clock is the only time base for gameplay deadlines; no wall-clock/offline progression is allowed; P1 save schema v5 preserves v1–v4 compatibility through explicit ordered migrations and validates a fully normalized payload before mutating live state. The conversion from process seconds to in-game time, in-game day length, pause/focus-loss and catch-up policies remain unresolved product/technical decisions. The contract is design documentation, not evidence of code implementation or runtime validation.

## Current decision reconciliation — 2026-12-24

This addendum supersedes older status snapshots in this document where they conflict with the current approved decision register and governance:

- DEC-065 authorizes controlled production within approved scope before management stages 4–8 are complete. Any older blanket prohibition tied to completion of stages 0–8 is superseded. The stages remain required management work.
- Godot 4.8 is the approved MVP engine baseline under DEC-066.
- Compatibility is a provisional configured validation candidate only. Final renderer selection remains OPEN until representative exported-build comparisons and a recorded decision exist.
- DEC-062 makes the user's fixed Intel Core i3-1005G1 / 4 GB RAM / Intel UHD / Windows 10 Pro laptop the weakest required product target, not merely a development workstation. DEC-063 sets 40 FPS as the ordinary-scene floor target and 50 FPS as the preferred target. These are targets, not measured results; exact resolution, 1% lows, frametime and memory criteria remain open.
- DB-04 physical chunk dimensions and DB-17 final city footprint/density remain OPEN. Sample geometry and experimental chunk candidates must not be presented as approved production scale.
- The current P2-A exit review and P2-B authored-catalog gate supersede earlier P2 source-status snapshots. Source integration does not imply runtime acceptance.
