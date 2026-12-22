# AFTER ZERO — Product Vision and Scope Baseline

**Status:** Draft — Management Stage 1 in progress  
**Authority:** This document organizes the current product definition for planning. It does not supersede or silently modify approved decisions. The legacy decision register remains authoritative.

## 1. Product statement

AFTER ZERO is a single-player, fully offline, stylized 3D isometric zombie-survival game for Windows PC. The experience is about staying alive and rebuilding life in a zombie-filled world through meaningful survival decisions, exploration, a survivor community, long-term consequences, and generational succession. Zombies are central to the identity, but the game is not intended to reduce to killing zombies alone.

## 2. Confirmed product constraints

- **Platform:** Windows PC for the current production and QA scope.
- **Play mode:** Single-player and fully offline. Future co-op may remain architecturally assessable, but multiplayer/network functionality is not part of the current scope.
- **Visual identity:** Stylized 3D, elevated oblique/isometric camera direction, detailed and weathered environments. The target is neither 2D pixel art nor cubic voxel presentation.
- **Project approach:** A clean 3D rebuild. Do not automatically migrate or patch old 2D code. The old project remains archived; potentially useful design logic or data may be evaluated and deliberately re-authored when relevant.
- **Cost:** Real-cost-zero tooling, assets, services, and workflows. Licensing and commercial-use rights must be checked before adoption.
- **Production discipline:** One active workstream; no implementation until all management stages 0–8 are complete and the resulting production plan is approved.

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

**The MVP boundary is not yet approved.**

A one-month target for a limited playable MVP was recorded as a planning goal, not a delivery guarantee. The actual MVP must be sized after the current-state audit, technical feasibility, art/asset pipeline assessment, and milestone planning.

No feature should be included in the MVP merely because it appears in the broader vision. Each proposed MVP feature must have:
- a clear player-facing value tied to one or more core pillars;
- a defined minimum implementation boundary;
- known technical and content dependencies;
- an acceptance criterion and test approach;
- a zero-cost and licensing-compliant production path.

## 8. Product questions still open

The following items must be resolved or explicitly deferred during Stage 1; they are not approved decisions yet:

- Primary audience and intended difficulty/experience profile.
- Core session loop and expected session length.
- Exact opening sequence and narrative framing beyond the approved residential-house start.
- MVP feature list and explicit exclusions.
- Minimum viable city footprint, district content density, and chunk scale.
- Scope of community recruitment, relationships, roles, and succession mechanics.
- Combat, stealth, avoidance, and zombie encounter balance.
- Scope and limits of environmental/building destruction.
- Vehicle scope and other traversal systems.
- Content rating, release model, and post-launch expectations.

## 9. Decision integrity and references

This document is a planning synthesis, not a replacement decision log. If any statement here conflicts with a newer approved decision, the legacy decision register wins until the conflict is formally resolved.

Authoritative references:
- [Approved decisions — legacy repository](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO/blob/chore/studio-memory-system/%D8%AA%D8%B5%D9%85%DB%8C%D9%85%20%D9%87%D8%A7%DB%8C%20%D9%86%D9%87%D8%A7%DB%8C%DB%8C.md)
- [Permanent archive and master-prompt record](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO/blob/chore/studio-memory-system/%D8%AD%D8%A7%D9%81%D8%B8%D9%87%20%D8%AF%D8%A7%D8%A6%D9%85%DB%8C.md)
- [Assistant operating principles](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO/blob/chore/studio-memory-system/%D8%AD%D8%A7%D9%81%D8%B8%D9%87%20%D8%B4%D8%AE%D8%B5%DB%8C.md)

## 10. Stage 1 exit criteria

Stage 1 can close only when:
- the product statement, platform, mode, and core pillars are consistent with approved decisions;
- confirmed decisions, proposals, and open questions are clearly separated;
- MVP scope and exclusions are defined at a level that can be audited technically;
- unresolved product questions are either answered with user approval or explicitly deferred with rationale;
- the resulting scope is accepted before Stage 2 begins.
