# AFTER ZERO — Product Vision and Scope Baseline

**Status:** Product scope approved — Management Stage 1 complete  
**Authority:** This document organizes the current product definition for planning. It does not supersede or silently modify approved decisions. The legacy decision register remains authoritative.

## 1. Product statement

AFTER ZERO is a single-player, fully offline, stylized 3D isometric zombie-survival game for Windows PC. The experience is about staying alive and rebuilding life in a zombie-filled world through meaningful survival decisions, exploration, a survivor community, long-term consequences, and generational succession. Zombies are central to the identity, but the game is not intended to reduce to killing zombies alone.

## 2. Confirmed product constraints

- **Platform:** Windows PC for the current production and QA scope.
- **Play mode:** Single-player and fully offline. Future co-op may remain architecturally assessable, but multiplayer/network functionality is not part of the current scope.
- **Visual identity:** Stylized 3D, elevated oblique/isometric camera direction, detailed and weathered environments. The target is neither 2D pixel art nor cubic voxel presentation.
- **Project approach:** A clean 3D rebuild. Do not automatically migrate or patch old 2D code. The old project remains archived; potentially useful design logic or data may be evaluated and deliberately re-authored when relevant.
- **Cost:** Real-cost-zero tooling, assets, services, and workflows. Licensing and commercial-use rights must be checked before adoption.
- **Production discipline:** One active workstream with controlled, traceable implementation. Under DEC-065, production is explicitly authorized before management stages 4–8 are complete; unresolved planning work continues in parallel and does not suspend approved MVP implementation.

## 3. Five approved core pillars

1. **Meaningful survival** — survival needs and injuries should create consequential decisions without forcing constant, repetitive meter management.
2. **Dynamic world** — the city, day/night cycle, threats, resources, and events should influence how the player plans and acts.
3. **Survivor community** — rebuilding and managing a community is a core part of the experience, not a decorative side feature.
4. **Legacy and generational succession** — the player's story can continue through a successor when the world and community support it; death must still carry lasting consequences.
5. **Choice and consequence** — player freedom is meaningful because decisions produce understandable, persistent consequences.

These pillars are confirmed at the product level. Detailed mechanics and balance remain governed by the approved decision register.

## 4. Approved high-level world and play structure

- The opening begins in a residential house with limited resources and no ready-made base.
- The intended world is a large, continuous, seed-based city with open access.
- The first playable city sample is structured around residential, commercial, and industrial districts.
- Chunk-based loading and saving is the approved direction for handling the city; exact chunk dimensions and final world scale remain open.
- The day/night cycle affects lighting and visibility, danger, zombie behavior, community activity, and events. Night does not categorically forbid the player from going outside.

## 5. Approved survival and threat principles

- The current survival model covers hunger, thirst, sleep/fatigue, health, body temperature, and illness/infection.
- Survival systems should operate largely in the background and surface clear warnings when a meaningful player action is needed. Avoid continuous manual micromanagement.
- Injury severity is presented through three understandable levels: minor, serious, and critical. Injury families and treatment rules are recorded in the legacy decision register.
- Zombie bites carry a distinct infection risk. Infection progression, treatment windows, medicine, and warning rules have approved baseline decisions; their balance and implementation remain untested.
- Zombies must affect exploration, safety, resources, movement, and community decisions while remaining one part of a broader survival/community experience.

## 6. Approved visual and scalability direction

- Target presentation: stylized 3D urban survival with an elevated oblique/isometric view, readable characters, dense environmental detail, weathered materials, and a cinematic survival atmosphere.
- Roof hiding/cutaway and readable building interiors are requirements to investigate in UX and technical design.
- Environmental/building destructibility is a desired direction, but its feasible scope and implementation method are not yet approved.
- Four graphics quality profiles are approved as a design direction: Low, Medium, High, and Ultra.
- Hardware auto-detection may recommend a conservative profile; the player retains manual control and must confirm applying a recommendation.
- Exact renderer, minimum specifications, target frame rate, profile values, and detection thresholds remain open. Runtime performance validation has not been run.

## 7. MVP and release scope

**MVP boundary status: APPROVED by user on 2026-12-22 (DEC-060).**

The one-month limited-playable-MVP target is a planning constraint, not a delivery guarantee. DEC-065 authorizes production now; remaining management-stage work may refine implementation details but does not block the approved MVP scope.

### 7.1 MVP product goal

Deliver a small, self-contained Windows PC offline single-player build that proves the core moment-to-moment survival loop in a tightly bounded urban sample. The MVP is a vertical-slice-like product test, not a miniature version of the entire planned city or the complete long-term simulation.

The player should be able to:
1. Begin in a residential house with limited supplies and no established base.
2. Leave the house, explore a compact connected neighborhood, and search a small set of readable locations for useful resources.
3. Encounter zombies as a meaningful threat and choose to avoid, evade, or engage through a deliberately simple combat/defense model.
4. Manage a deliberately reduced set of survival pressures through clear, low-friction interactions and warnings.
5. Return to a safe location and experience a minimal, tangible shelter/community progression outcome.
6. Complete a short, repeatable play session with a clear survival objective and a meaningful end state or restart.

### 7.2 Recommended MVP inclusions

These are the approved minimum boundaries for the MVP. They do not replace or cancel the broader approved design:

- **Playable foundation:** one controllable player character; readable elevated oblique/isometric camera; movement, collision, interaction, basic feedback, pause, and save/load sufficient for a short session.
- **Bounded world sample:** one compact, connected neighborhood rather than a large city; a small number of representative residential and commercial spaces. The approved residential/commercial/industrial three-district city sample remains a broader target and is not required in full for this MVP.
- **Exploration and resources:** a small curated set of searchable containers/locations and a limited resource/item set; deterministic or controlled placement is acceptable for the MVP.
- **Zombie threat:** one baseline zombie archetype, basic perception/approach/attack behavior, readable detection/escape opportunities, and a simple combat or defensive interaction. Large hordes, advanced group intelligence, and broad behavior variety are excluded.
- **Survival loop:** hunger and thirst as the first candidate needs to expose to the player; other approved needs remain part of the product design but should enter the MVP only if implementation and UX costs are demonstrably small. This is a proposed MVP reduction, not a cancellation of the six-need design.
- **Health and injury:** only the minimum injury/health feedback needed to support the playable encounter loop. The complete approved injury families, doctor workflow, shelter medical system, and detailed infection/treatment timelines are not MVP requirements unless the audit demonstrates that a small subset is already inexpensive and reliable.
- **Time and atmosphere:** a basic day/night or lighting-state demonstration only if it can be delivered without destabilizing the core loop. Full systemic day/night effects are not an MVP gate.
- **Shelter/community proof:** one safe return point and one minimal community-facing progression interaction or outcome. Full recruitment, role assignment, relationships, settlement simulation, and generational succession are deferred.
- **Presentation:** one coherent, optimized visual slice using a small reusable asset set; placeholder assets are acceptable during internal validation if they are legally usable and free.
- **Quality baseline:** stable launch/exit, save/load integrity for the MVP loop, basic input/UI clarity, and repeatable smoke/regression checks on the available target machine(s).

### 7.3 Explicit MVP exclusions

Unless later evidence and a separately approved scope change justify inclusion, exclude:
- A large, fully populated, procedurally generated city; full seed-based world generation and production-scale chunk streaming.
- Full residential, commercial, and industrial district content coverage.
- Multiplayer, co-op, online services, accounts, servers, and cloud saves.
- Full generational succession, family lineage, and long-horizon legacy simulation.
- Deep survivor recruitment, relationship simulation, complex jobs/roles, and autonomous settlement economies.
- Multiple zombie archetypes, large-scale hordes, advanced horde simulation, and complex faction/ecology systems.
- Comprehensive building destruction, physics-driven destruction, and destructible-everything promises.
- Vehicles and advanced traversal.
- Complete medical simulation and all detailed treatment/notification flows.
- Full weather/season simulation, extensive random events, and large-scale world persistence.
- Final production-level content volume, localization breadth, release packaging, and post-launch/live-service commitments.

These exclusions apply only to the proposed MVP, not to the approved long-term vision or decision register.

### 7.4 MVP acceptance evidence

The MVP should not be called complete merely because it launches. At minimum, evidence should show:
- A new player can start, understand the immediate objective, explore, find a useful resource, face a zombie threat, and reach a meaningful survival outcome without developer intervention.
- Core controls, camera readability, interaction feedback, and basic UI are understandable in a short playtest.
- The central loop can be repeated and produces at least one meaningful player decision rather than a sequence of empty interactions.
- Save/load does not corrupt or silently lose the MVP's required progress.
- A repeatable smoke-test checklist passes on the agreed target configuration; crashes, blockers, and known limitations are documented.
- The build uses only zero-cost tools/assets/services with checked licenses and no paid API, subscription, credit, or cloud dependency.

Exact numerical performance targets, supported hardware floor, test sample size, and balance thresholds are deferred to Stages 2, 3, and 7, where evidence can support them.

### 7.5 Scope-change rule

Any feature proposed for addition to the MVP must identify the player value, implementation boundary, dependencies, asset/tool/license path, test evidence, and the work it displaces. New features must not silently expand the MVP or compromise the core loop.

## 8. Product questions and explicit deferrals

The following remain open. Deferral means they are intentionally not blockers for the product-level boundary at this stage; it does not mean they are decided.

- **Audience and difficulty profile — DEFER to Stage 5 / release-planning review:** not required to lock the MVP feature boundary; audience assumptions must be recorded before release positioning and content-rating decisions.
- **Core session length and exact objective — DEFER to Stage 5:** the approved MVP requires a short, repeatable session with a meaningful objective; exact duration and objective wording will be fixed during milestone planning.
- **Exact opening sequence and narrative framing — DEFER to Stage 4:** preserve the approved residential-house start; script, characters, and narrative delivery are not required to close product scope.
- **MVP feature list and exclusions — APPROVED:** the MVP boundary and exclusions in Sections 7.1–7.3 were approved by the user on 2026-12-22 (DEC-060).
- **Minimum city footprint, content density, and chunk dimensions — DEFER to Stages 2–3:** audit the current project and assess streaming/persistence feasibility before choosing dimensions or promising scale.
- **Community recruitment, relationships, roles, and succession — DEFER detailed design:** retain community as a product pillar; prove only a minimal shelter/community outcome in the proposed MVP.
- **Combat, stealth, avoidance, and encounter balance — DEFER detailed rules to product/gameplay design:** the MVP needs one simple, testable threat loop, not final balance.
- **Destruction scope — DEFER to Stages 2–4:** desired environmental destructibility remains a long-term direction; no broad destruction commitment is made for MVP.
- **Vehicles and traversal — DEFER:** not required to prove the initial survival loop.
- **Content rating, release model, and post-launch expectations — DEFER to release planning:** no public release commitment is implied by the MVP proposal.
- **Engine, renderer, architecture, minimum specifications, frame-rate targets, and technical pipeline — DEFER to Stages 2–3:** do not select these on assumption before audit and feasibility evidence.

## 9. Decision integrity and references


This document is a planning synthesis, not a replacement decision log. If any statement here conflicts with a newer approved decision, the legacy decision register wins until the conflict is formally resolved.

Authoritative references:
- [Approved decisions — legacy repository](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO/blob/chore/studio-memory-system/%D8%AA%D8%B5%D9%85%DB%8C%D9%85%20%D9%87%D8%A7%DB%8C%20%D9%86%D9%87%D8%A7%DB%8C%DB%8C.md)
- [Permanent archive and master-prompt record](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO/blob/chore/studio-memory-system/%D8%AD%D8%A7%D9%81%D8%B8%D9%87%20%D8%AF%D8%A7%D8%A6%D9%85%DB%8C.md)
- [Assistant operating principles](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO/blob/chore/studio-memory-system/%D8%AD%D8%A7%D9%81%D8%B8%D9%87%20%D8%B4%D8%AE%D8%B5%DB%8C.md)

## 10. Stage 1 exit criteria

Stage 1 is **COMPLETE** as of 2026-12-22. Its exit evidence is:
- the product statement, platform, mode, and core pillars are consistent with approved decisions;
- confirmed decisions, proposals, and open questions are clearly separated;
- MVP scope and exclusions are defined at a level that can be audited technically;
- unresolved product questions are either answered with user approval or explicitly deferred with rationale;
- the resulting scope and MVP boundary were accepted by the user before Stage 2 begins.

Stage 2 — Current-state audit — remains an active management workstream. Production implementation is already authorized by DEC-065 and proceeds in the approved MVP scope while remaining management work is completed in parallel.


## 11. Final-product delivery clarification — 2026-12-23

The user has clarified that their first personal playtest must happen only after the **final complete game** is ready. This supersedes any interpretation that the completed MVP/first playable is the user's intended handoff.

- The approved MVP remains a useful internal engineering/vertical-slice milestone; it is not the final product and is not the user's personal test milestone.
- Passing the current Godot validation gate closes only the technical validation of the current foundation. Production continues toward the complete approved product vision.
- Do not request user manual testing or acceptance on intermediate builds.
- The final delivery target is the complete approved product vision in Sections 1–6, including meaningful survival, dynamic continuous city, survivor community, legacy/generational succession, and meaningful choice/consequence.
- The full-product roadmap and release gates are maintained in `docs/FINAL_PRODUCT_ROADMAP.md`.
- Open design decisions remain open; this clarification does not authorize silently inventing or approving unresolved mechanics.
