# AFTER ZERO — Current-State Audit

**Status:** COMPLETED — Stage 2 audit exit evidence recorded. Runtime validation remains NOT RUN and is not claimed by this audit.  
**Audit date:** 2026-12-22  
**Authority:** This is an evidence-based audit of the repositories and historical Git objects. It does not authorize migration, merging, deletion, engine selection, or implementation.

## 1. Executive summary

- The new development repository remains a clean documentation-only workspace. At Stage 2 audit closure its `main` tree contained four files; the subsequent Stage 3 planning update added `docs/TECHNICAL_ARCHITECTURE_PLAN.md`, so the current tree contains five files: `README.md` and four documentation files. It contains no Godot project, gameplay code, or production assets.
- The legacy repository's current `main` tree contains only `STUDIO_MEMORY/CONVERSATION_ARCHIVE/2026-12-22-memory-protocol.md`. The old 2D game source and project assets are absent from the current branch.
- The old 2D source is still reachable in Git history (for example commit `0da486f52a3909c3ac8cfefd670d0c311b05fd87` and the initial backup `01dec8df023b18c9dfdd6d773aff0dc576dfe1db`). This is historical evidence, not an active project or a migration source.
- The legacy memory branch `chore/studio-memory-system` contains the three active root reference files plus older/historical material under `STUDIO_MEMORY/` and `حافظه.md`. The project's declared active references remain `حافظه دائمی.md`, `حافظه شخصی.md`, and `تصمیم های نهایی.md`; extra historical files are not promoted to active authority by this audit.
- No game implementation is authorized. No files or code have been migrated, and no PR or branch has been merged or modified as part of this audit.

## 2. Repository state

### 2.1 New development repository

Repository: `afterzeroaryandegar-hub/AFTER_ZERO_GAME`  
Visibility: Private  
Default branch: `main`  
Current head at audit: `e86bcb184a7f7f04b81b059961650aa0d1fd74a4`  
Current branches: `main` only (unprotected).

Tracked files observed at the current post-Stage-3-planning head:
- `README.md`
- `docs/PROJECT_GOVERNANCE.md`
- `docs/PRODUCT_SCOPE.md`
- `docs/CURRENT_STATE_AUDIT.md` (this report)
- `docs/TECHNICAL_ARCHITECTURE_PLAN.md` (initial Stage 3 draft; added after Stage 2 closure)

Pull requests: none found.

Assessment: clean documentation baseline; no engine/runtime baseline exists yet. This is consistent with the pre-production gate.

### 2.2 Legacy memory/decision repository

Repository: `afterzeroaryandegar-hub/AFTER_ZERO`  
Visibility: Private  
Default branch: `main`  
Current `main` head at audit: `2fba0cd3fe2c1981a7306e61349179d24352727c`  
Current branches observed: `main` and `chore/studio-memory-system`; neither is protected.

Current `main` tree contains only:
- `STUDIO_MEMORY/CONVERSATION_ARCHIVE/2026-12-22-memory-protocol.md`

The `chore/studio-memory-system` branch contains the three active root references:
- `حافظه دائمی.md`
- `حافظه شخصی.md`
- `تصمیم های نهایی.md`

It also contains older/historical material under `STUDIO_MEMORY/` and the root `حافظه.md`. Those additional paths are recorded as repository contents only; they are not treated as active sources of truth under the current project arrangement.

### 2.3 Legacy source cleanup and recoverability

The current legacy `main` no longer contains the 2D game project. The cleanup is visible in the commit history on 2026-12-22, including commits titled:
- `Remove obsolete legacy 2D project file: ...`
- `Remove obsolete 2D implementation and raw legacy transcript`
- `chore: clear legacy project files; retain studio decisions separately`

The current tree is therefore not a usable game project. Historical Git commits still expose the prior source tree, including the original project at `0da486f...` and initial backup `01dec8d...`. Recovery from history is technically possible through Git, but no restore action is proposed or performed. Any future retrieval must be selective and treated as read-only reference until a specific design/logic candidate is approved for re-authoring.

## 3. Historical 2D prototype — static source review

Reference snapshot: `0da486f52a3909c3ac8cfefd670d0c311b05fd87`  
Initial backup: `01dec8df023b18c9dfdd6d773aff0dc576dfe1db`  
Tree size at both snapshots: 49 paths.  
Engine recorded by `project.godot`: Godot 4.8, GL Compatibility renderer.  
Presentation/architecture: 2D `Node2D` / `CharacterBody2D`, isometric tile drawing, 2D collision and simple vector/rectangle character drawings; not a 3D project.

### 3.1 Systems present in the historical baseline

| Area | Observed implementation | Audit assessment for approved 3D MVP |
|---|---|---|
| Player | 2D movement, sprint/crouch, facing, basic melee, health/death, noise emission | Design concepts may inform controls and threat readability; code is 2D-specific and should be re-authored |
| Zombies | 2D patrol/chase, detection area, raycast visibility, weather/crouch visibility modifiers, noise investigation, group alerts | AI state concepts are potentially reusable as design references; no 3D navigation, animation, or runtime proof |
| Survival | Hunger, thirst, fatigue, simple inventory, resource collection, crafting and consumption | Only hunger/thirst overlap the approved MVP proposal; the historical implementation is rudimentary and not the six-need design |
| Combat | Directional 2D melee range checks and weapon definitions/durability | Not suitable as 3D combat code; high-level weapon data concepts only |
| World | Small deterministic isometric tile field and fixed obstacles | Not a city generator, chunk system, or 3D world |
| Save | JSON save schema v3, player/needs/inventory/resources/structures/zombies/time/weapons/weather | Serialization concepts are references only; schema and validation are insufficient as a production baseline |
| Time/weather | 2D light modulation and rain/fog/storm overlays; weather modifies visibility | High-level atmosphere concepts only; 3D lighting/render implementation must be redesigned |
| Building | 2D grid placement for barricade-like structures with resource costs | Not a modular 3D building/destruction system |
| UI/localization | Runtime-created HUD, Persian/English strings, RTL helper and bundled font | Localization intent and text data may be reference material; UI must be redesigned for the new camera and interaction model |

The baseline contains no evidence of the approved 3D camera, 3D character controller, 3D building/interior presentation, full six-need model, large persistent city, generational succession, or approved medical workflow.

### 3.2 Historical asset/license observation

- The old project includes Vazirmatn font files and a bundled SIL Open Font License 1.1 text. The font license permits bundling/redistribution with software when the license notice and conditions are preserved.
- Historical advanced branch trees also contain four-direction pixel-art SVG character sheets and ten prototype WAV audio files. Their presence does not establish suitability for the approved 3D art direction or complete third-party rights clearance.
- The Blender/MPFB2 and pixel-art pipeline artifacts described below are historical branch artifacts, not approved production dependencies.
- No historical art/audio asset is approved for use in the new project by this audit.

## 4. Historical development branches and pull requests

### 4.1 Current branch state

- Legacy repository: `main`, `chore/studio-memory-system`.
- New repository: `main` only.
- Historical feature/integration branch names are no longer listed as live branches. Some commits and PR records remain reachable.
- Branch protection was reported as disabled for the observed current branches.

### 4.2 Pull request inventory

The legacy repository has 22 PR records in the available search result:
- **Merged: 5** — #1, #2, #3, #9, #19. Important distinction: #1–#3 targeted `main`; #9 merged into an art-pipeline feature branch; #19 merged into an integration branch, not the current `main`.
- **Closed, not merged: 16** — #4–#8, #10–#18, #20, #22.
- **Open Draft: 1** — #21, the GitHub-backed memory-system PR targeting `main`.

Selected historical PR scope:
- #4: gameplay expansion packages (combat/defense, loot/inventory, firearms, buildings/interiors, survivor/shelter framework).
- #5: technical architecture and pipeline documentation.
- #6: shared input, world streaming, data resources, and safer saves.
- #7: vertical-slice foundation (opening flow, generated city, interiors, audio/UI, chunk streaming, save/load, smoke tests).
- #8–#11: 2.5D/pixel-art Blender pipeline and quality/readiness work.
- #13–#16: Android touch-control initialization and layout changes.
- #17: survival/shelter/zombie AI/save smoke-test expansion.
- #18: save validation, backup recovery, migrations, settings validation, and local validation procedure.
- #19: integration of gameplay-core-loop work into a non-main integration branch.
- #20: closed unmerged integration/hardening PR.
- #22: closed unmerged chunk restore, zombie ownership, build placement, and save schema 9 migration changes.

PR #21 remains open and Draft; no merge is authorized. PR #22 is closed and `merged=false`; its non-null merge_commit_sha field is not treated as proof of merge because the PR metadata explicitly reports `merged=false`. No PR was modified during this audit.

### 4.3 Historical integration snapshots

- PR #19 integration commit `af6f54f71515c04c6bb2289b6d6ec15c5f2978b2`: 116 tracked paths, including 33 GDScript files, 10 WAV files, 3 SVG sheets, 10 Resource files, 5 scenes, docs, and smoke-test files.
- PR #22 head commit `4062df04479e2153883fb40bd9f82e89161b21f0`: 118 tracked paths; includes additional local validation and stability-audit documents.
- PR #9 art-pipeline integration commit `26ae8efe7a3bc147c03f1a76ebee54673e8ada27`: 127 tracked paths, including Python Blender/art QA scripts and JSON catalogs.
- These are historical commit trees, not live branches and not the new repository's baseline.

## 5. Validation evidence and limitations

- The historical PR descriptions report some earlier successful Godot 4.8 import/parse runs on earlier branch heads. Those results cannot be carried forward to later heads or the current repository.
- PR #17/#18 descriptions report GitHub Actions runner allocation failures before test steps; these are infrastructure failures, not code-test passes or code-test failures.
- PR #22 explicitly records Godot 4.8 import/parse and smoke tests as **NOT RUN** on its head.
- The historical local validation guide requires Godot 4.8 import/parse and a vertical-slice smoke scene; the latest stability audit explicitly marks both as NOT RUN in the available environment.
- Static inspection of files and PR diffs is not runtime validation.
- The new repository has no game build to execute. Runtime, visual, performance, input, save/load, and platform QA are all **NOT RUN**.

## 6. Candidate concepts for deliberate re-authoring — not code migration

Potentially useful concepts to evaluate against the approved MVP:
1. **Zombie threat readability:** patrol, line-of-sight checks, sound investigation, last-known-position search, and simple group alert. Re-author for 3D navigation, animation, perception, and performance.
2. **Resource discovery loop:** searchable containers, limited resource classes, and a return-to-safe-location loop. Re-author with the approved MVP item model and UI.
3. **Survival feedback:** hunger/thirst as the MVP's first candidate needs, with warnings and low-friction consumption. Do not reuse the old constant rates or imply it implements the six approved needs.
4. **Save integrity patterns:** schema versioning, validation-before-mutation, atomic writes, backup recovery, and migration tests from historical branches. Design a new 3D save contract from scratch.
5. **Data-driven definitions:** weapon/building Resources and stable IDs in historical branches may inform future data design if needed by MVP.
6. **Localization:** Persian/English strings and RTL intent may be useful references; all new UI layouts and accessibility behavior require fresh design.

Not MVP-critical unless later evidence changes the scope: full city generation, production-scale chunk streaming, deep survivor simulation, complete firearms catalogue, broad Android support, full medical simulation, and a large Blender character pipeline.

No source file, asset, Resource, scene, or workflow from the old repository has been copied into `AFTER_ZERO_GAME`.



### 6.1 Focused review of advanced historical branch code

The later historical snapshot `4062df04479e2153883fb40bd9f82e89161b21f0` was inspected for the main MVP-relevant systems:

- `WorldGenerator` generates a 50–70 district 2D city layout with deterministic seeds and landmark records. This is outside the approved MVP footprint and is based on 2D coordinates/data; classify as **reference only for future world-generation design**, not code reuse.
- `WorldStreamer` uses `Node2D`, `Vector2`, and 2D chunk coordinates. A focused static read found an apparent unresolved identifier in `_refresh_chunks()`: it declares `coordinate` but calls `_chunk_id(record_coordinate)` on the next line, where `record_coordinate` is not declared in that function scope. The comparison snapshot from PR #19 uses `_chunk_id(coordinate)` at the same location; the unresolved identifier appears in the later PR #22 head. This is a likely GDScript compile blocker. No Godot import/parse was run, so this is a static finding, not a reported runtime test result. The file is **not reusable as-is**.
- The advanced `SaveSystem` uses schema 9, type/range validation, temporary-file writes, backup recovery, and migration hooks. These are useful **design references for re-authoring** a new save contract, but the code is tied to the old 2D scene model and was not runtime-tested on PR #22's head.
- The advanced `SurvivalSystem` still exposes hunger, thirst, and fatigue plus inventory/loot interactions. It does not implement the approved six-need system or the approved treatment/infection decisions. Only the basic hunger/thirst interaction concept is **reference-only** for the MVP.
- The advanced `Zombie` retains 2D raycast perception, noise investigation, group alerts, sprite animation, and 2D navigation/door behavior. Perception-state concepts may be **re-authored** for a 3D navigation stack; the source code is not transferable as-is.
- The graphics settings snapshot has only Low/Medium/High and does not implement the approved Low/Medium/High/Ultra plus user-confirmed Auto-Detect design. It is **reference-only**, not an implementation of DEC-058/059.

### 6.2 Historical art/audio pipeline disposition

- The historical Blender/MPFB2 pipeline is explicitly a **2.5D source-art pipeline for isometric pixel-art output**, with pixel-art conversion as a required stage. That direction conflicts with the approved stylized 3D visual target; classify the pipeline as **discard for the current MVP**, unless a future, separately reviewed component proves useful.
- Its own documentation describes the generated clothing/equipment and gait as provisional blockouts requiring visual review; the recorded art review found silhouette, garment, and animation-quality deficiencies. It is not production-ready art.
- The MPFB2 documentation identifies MPFB2 code as GPL-3.0-or-later and its bundled core assets as CC0; third-party clothing/hair/equipment packs are not assumed to share CC0. Any future use requires a separate licensing and packaging review.
- The old asset manifest calls the WAVs original generated prototype samples, not final sound design. Their quality/provenance/licensing is not independently established by this audit; **do not import them as production audio**.
- The Vazirmatn font is accompanied by SIL OFL 1.1 terms and is the only directly inspected old asset with an explicit bundled license file. It remains only a potential candidate, not an automatic migration.

## 7. Risks and unresolved audit items

- **Historical source validation:** old project source was reviewed statically; no executable/runtime validation was performed on the historical snapshots.
- **Advanced branch completeness:** not every file in every closed PR head has undergone a full line-by-line review. The focused review already found an apparent undefined identifier in the PR #22 WorldStreamer snapshot; any candidate code requires focused review before it can be considered for re-authoring.
- **Asset rights:** only the bundled font license was directly inspected. Other prototype audio/art/pipeline dependencies need provenance and license verification before any reuse.
- **Renderer/engine:** no Godot renderer, engine version, or 3D architecture is selected for the new build.
- **Hardware/performance:** no owner-machine hardware profile or target FPS baseline is available in this repository audit; no inference is made.
- **Save design:** historical schema 9 migration work is unmerged and untested on its recorded PR head; it is not a validated foundation for the new 3D project.
- **Repository organization:** the old memory branch has historical extra files beyond the three active root references; the current authority boundary is documented but no cleanup is performed here.
- **PR #21:** open Draft; the memory-system changes remain on its branch. No merge is performed.
- **Git history/recovery:** old code is absent from current main but remains reachable in history. No restoration, cherry-pick, branch recreation, or migration is performed.

## 7.1 Post-audit documentation update

After Stage 2 was closed, the first Stage 3 planning document `docs/TECHNICAL_ARCHITECTURE_PLAN.md` was added to the new repository. The current `main` tree was re-fetched and verified to contain exactly five tracked files: `README.md` plus four documentation files. No game code, engine scaffold, or production asset was added.

## 8. Stage 2 exit review — COMPLETED

Stage 2 exit evidence:
- Current trees and active branches for both repositories were fetched; historical project snapshots and the relevant integration/art-pipeline commit trees were inspected.
- All 22 legacy PR records were inventoried by state, merge status, base/head, and relevant dependency chain. PR #21 remains open Draft; PR #22 is closed with `merged=false`. No PR was changed or merged.
- The old 2D baseline and selected later MVP-relevant source files were statically reviewed, including player, zombie, survival, world, save, time/weather, combat, building, world generation, chunk streaming, settings, and survivor systems.
- Selected art/audio and pipeline manifests were inspected. The font's OFL terms and the MPFB2 code/core-asset licensing distinction were recorded; other prototype asset rights remain unverified and those assets are not approved for reuse.
- Reusable concepts were classified with rationale in Sections 6.1–6.2: re-author selected logic/patterns, reference-only design concepts, and discard out-of-scope pixel-art/2.5D assets/pipeline.
- Runtime/visual/performance/device testing is explicitly **NOT RUN**. Static findings are not represented as test results. The PR #22 WorldStreamer unresolved identifier is recorded as a likely static compile blocker.
- The current-state report was created, updated with focused findings, fetched again from GitHub, and its full content matched the submitted content; the returned blob SHA matched the update result.

**Stage 2 is COMPLETE.** The audit establishes the new repository as a documentation-only baseline and the old project as historical reference reachable through Git history. No source, asset, scene, workflow, or branch was migrated or restored. No engine or renderer has been selected.

**Stage 3 — Technical architecture and technology plan — is now the active management stage.** It must evaluate the approved 3D MVP against zero-cost engine/tool options, rendering, scene/world structure, persistence, performance, and pipeline feasibility before any implementation. Game implementation remains unauthorized until Stages 0–8 are complete and the user approves the production plan.
