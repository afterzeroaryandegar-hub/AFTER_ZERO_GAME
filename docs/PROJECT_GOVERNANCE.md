# AFTER ZERO — Project Governance

**Status:** Active  
**Project repository:** `afterzeroaryandegar-hub/AFTER_ZERO_GAME`  
**Memory and approved-decision repository:** `afterzeroaryandegar-hub/AFTER_ZERO`  
**Governing studio framework:** ULTIMATE AI GAME DEVELOPMENT STUDIO — MASTER PROMPT v8.0 (Dynamic Free AI Selection)

## 1. Repository boundaries

- This repository is the independent development workspace for AFTER ZERO.
- The legacy `AFTER_ZERO` repository remains the source of truth for the permanent conversation archive, assistant operating principles, and approved game-design decisions.
- Do not copy or migrate legacy game code, assets, branches, or design records into this repository unless the user separately approves a specific item.
- The legacy memory repository is not a development workspace. The game repository is not the permanent conversation archive.

## 2. Central management and team model

- ChatGPT is the central project manager and the user's sole interface to the studio.
- The studio has nine responsibility domains: executive production, game/system design, technical architecture, gameplay/tools engineering, art/3D production, animation/VFX/audio, UX/UI, QA/performance, and research/documentation/release.
- These are responsibility domains, not a claim that nine independent AI agents are connected.
- AI models and external tools are selected per task only when useful, actually accessible, and genuinely free for the required use. No fixed external model assignment is assumed.
- Any external handoff must be self-contained. Sending a task does not mean it was completed or passed.

## 3. Non-negotiable operating constraints

- Real project cost must remain zero: no paid APIs, subscriptions, paid credits, paid cloud services, or hidden-cost dependencies.
- Verify licensing, commercial-use rights, security, compatibility, usage limits, and hardware requirements before adopting tools or assets.
- Keep one active workstream at a time. Inspect, scope, identify dependencies, execute, validate, document, and then proceed.
- Do not silently expand scope or revise an approved design decision. Record proposals separately from confirmed decisions.
- No destructive deletion, public release, spending, or merge without the required explicit user approval.
- Never claim a file change, test, pass, merge, release, or external collaboration unless it actually occurred and was verified.
- Keep changes traceable and reviewable. Prefer small, reversible commits.

## 4. Development gate

**Default rule:** Game implementation, production code, engine project scaffolding, and production assets require a reviewed production plan and the user's approval.

**Explicit authorization exception (DEC-065, confirmed 2026-12-22):** The user authorized controlled production to begin from the then-current project state before management stages 4–8 are complete. This authorization supersedes the earlier blanket prohibition above. Stages 4–8 remain required management work and must continue in parallel where useful; their incomplete status is not, by itself, a blocker to work already within the approved product scope and explicit technical decisions.

This exception does not approve unresolved technical or product decisions, expand scope, authorize unapproved P3 gameplay implementation, or waive review, validation, traceability, and acceptance gates. Unresolved choices remain Open/Provisional until supported by evidence or explicit user approval. No test, runtime result, or delivery may be claimed without actual verification.

Documentation and planning artifacts required to complete the management stages remain permitted.

## 5. Ordered management stages

| Stage | Scope | Exit evidence |
|---|---|---|
| 0 | Governance and documentation baseline | **Completed:** repository boundaries, authority rules, zero-cost policy, workflow, stage gates, and source-of-truth map documented and reviewed |
| 1 | Product definition and scope | Product vision, target audience/platform, core pillars, MVP boundary, confirmed decisions, proposals, and open questions separated |
| 2 | Full current-state audit | New repository, relevant legacy records, branches, commits, pull requests, available code/assets, and reusable candidates audited without migration |
| 3 | Technical architecture | Engine/tool evaluation, architecture options, constraints, risks, data/save model, performance strategy, and ADRs prepared |
| 4 | Art, animation, audio, and UX/UI plan | Art direction, asset pipeline, animation/VFX/audio approach, UI flows, accessibility, and licensing plan documented |
| 5 | Executable production roadmap | Milestones, task IDs, dependencies, priorities, acceptance criteria, estimates, and release gates defined |
| 6 | Dynamic AI/tool work allocation | Task-specific tool/model selection policy and self-contained handoff templates established; only genuinely free options eligible |
| 7 | QA and release system | Test strategy, severity rules, evidence requirements, regression/performance plan, build/release checklist defined |
| 8 | Daily production management | Status dashboard, work-in-progress limits, reporting cadence, blocker handling, and memory synchronization operational |

Each stage must be marked **Planned**, **In Progress**, **Completed**, or **Blocked** with evidence. A stage is not complete merely because a document exists; its exit evidence must be reviewed.

## 6. Status vocabulary

Use these states accurately: Planned, In Progress, Implemented, Needs Review, Tested, Passed, Failed, Blocked, and Not Run.  
A test that was not executed is **Not Run**, never Passed. A successful edit is not proof of runtime correctness.

## 7. Source-of-truth map

- Studio governance: Master Prompt v8.0 and the operating charter in the legacy repository.
- Approved game-design decisions: `تصمیم های نهایی.md` in the legacy repository.
- Conversation archive: `حافظه دائمی.md` in the legacy repository.
- Assistant conduct and management rules: `حافظه شخصی.md` in the legacy repository.
- Development files and implementation status: this repository, once production is authorized.

Legacy references:
- [Permanent conversation archive](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO/blob/chore/studio-memory-system/%D8%AD%D8%A7%D9%81%D8%B8%D9%87%20%D8%AF%D8%A7%D8%A6%D9%85%DB%8C.md)
- [Assistant operating principles](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO/blob/chore/studio-memory-system/%D8%AD%D8%A7%D9%81%D8%B8%D9%87%20%D8%B4%D8%AE%D8%B5%DB%8C.md)
- [Approved design decisions](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO/blob/chore/studio-memory-system/%D8%AA%D8%B5%D9%85%DB%8C%D9%85%20%D9%87%D8%A7%DB%8C%20%D9%86%D9%87%D8%A7%DB%8C%DB%8C.md)

## 8. Current bootstrap state

- Repository creation: completed and verified.
- Visibility: Private.
- Default branch: `main`.
- Existing content at bootstrap: `README.md`.
- Game code, engine scaffold, and production assets: not started.
- Management stage 0: **completed**; the v8.0 master framework was recovered from the legacy permanent archive, the operating charter and approved-decision register were reviewed, repository boundaries and workflow were documented, and this file was read back after creation.


## 9. Current management-stage status

| Stage | Status | Evidence |
|---|---|---|
| 0 — Governance and documentation | **Completed** | This governance baseline; master prompt v8.0, operating charter, and approved-decision register reviewed |
| 1 — Product definition and scope | **Completed** | `docs/PRODUCT_SCOPE.md` approved by the user; MVP boundary recorded as DEC-060; remaining product questions explicitly deferred with rationale |
| 2 — Full current-state audit | **Completed** | `docs/CURRENT_STATE_AUDIT.md` reviewed and read-back verified; current/historical trees and PRs inventoried; code/assets statically assessed; runtime checks explicitly Not Run |
| 3 — Technical architecture and technology plan | **Design Completed** | Godot 4.8 and Compatibility validation baseline selected; MVP architecture, persistence, toolchain, profiles, targets and mitigations recorded in `docs/TECHNICAL_ARCHITECTURE_PLAN.md` and `docs/STAGE_3_EXIT_REVIEW.md`. Runtime/benchmark evidence is isolated as the remaining Godot validation gate |
| 4–8 | Not Started | Continue in parallel as useful; incomplete stages are not a blanket production blocker under DEC-065 |

Production is authorized within the limits of DEC-065 and the approved scope/decisions. Stages 4–8 remain incomplete management work and continue in parallel; unresolved decisions and their specific acceptance gates remain binding.


### Fixed hardware baseline update — 2026-12-22

The user confirmed that the non-upgradeable development laptop has an Intel Core i3-1005G1 (2C/4T), 4 GB RAM (3.8 GB usable), integrated Intel UHD Graphics with no discrete GPU identified, and Windows 10 Pro build 19044.1288. This is the fixed development-workstation baseline for Stage 3 planning, not the game's minimum player-hardware target. Local runtime testing may be attempted when feasible but is not a product-quality gate. The 4 GB RAM limit is the primary feasibility risk. The architecture plan records low-overhead workflow constraints and a mandatory on-device engine/editor/renderer/exported-build feasibility checkpoint. No engine or renderer has been approved, no project implementation has started, and all hardware/performance tests remain **Not Run**.


## 10. Clarification: product target is not limited by the user's laptop — 2026-12-22

The user's current laptop is a known development environment, not a mandatory minimum-spec target for the shipped game. The primary objective is a high-quality AFTER ZERO experience. The fact that the game or editor may not run on this laptop is not, by itself, grounds to cancel the project or reduce its approved quality, visual identity, or core gameplay.

The intended player hardware class and minimum/recommended specifications must be established separately through market/product requirements and representative testing; they are currently OPEN. Keep the zero-cost development constraint in force. Assess workstation limitations as workflow/tooling constraints, not as automatic product constraints. Do not assume paid cloud compute or another machine is available. Optimize the game for the eventual declared player hardware range, not for arbitrary maximum hardware.


## 11. Hardware-target interpretation correction — 2026-12-22

The non-upgradeable Intel Core i3-1005G1 / 4 GB RAM / integrated Intel UHD laptop is the known development workstation only. It is not the minimum hardware specification for AFTER ZERO players and does not cap the product's approved quality target. Player minimum/recommended specifications remain OPEN and must be established separately through audience/market requirements and representative exported-build testing. A local test failure is a workstation/tooling constraint, not automatic grounds to downgrade the game.


## 12. Product hardware floor and scalable quality target — 2026-12-22

The user has explicitly confirmed that the shipped game must run on the user's fixed current laptop at acceptable visual quality and performance, while delivering better quality and performance on stronger PCs. This supersedes the prior interpretation in Sections 10–11 that treated the laptop only as a development workstation and excluded it from the player minimum target.

- Known baseline: Intel Core i3-1005G1 (2C/4T), 4 GB RAM (3.8 GB usable), integrated Intel UHD graphics, Windows 10 Pro build 19044.1288; non-upgradeable.
- Treat this laptop as the weakest required product target and the known development/test workstation. Exact minimum-spec claims are not yet established.
- Design scalable rendering/content/performance profiles: a viable low-cost configuration for this laptop, with controlled fidelity/performance increases on stronger systems. Core gameplay must not depend on features that only stronger hardware can run.
- Do not assume a specific resolution, FPS, frametime, memory budget or renderer. Establish measurable acceptance gates only after a real exported build is profiled on this laptop.
- DEC-062 in the AFTER_ZERO decision register is the controlling product direction; DEC-061's mid-range-PC priority is no longer the hardware floor.
- No game build exists and no local runtime/benchmark test has been performed. Godot approval and renderer selection remain open; the laptop's ability to run the editor is a separate feasibility check.



### Resolution policy addendum — 2026-12-22

DEC-064 confirms that 1080p is not a mandatory minimum-laptop requirement. Output resolution and/or render scale may be lowered if needed to preserve acceptable visual quality while pursuing the unchanged 40 FPS floor / 50 FPS preferred target. Exact values remain open pending exported-build benchmarks. Higher-end systems may scale resolution and visual quality upward. No benchmark or implementation is claimed complete.




## 13. Explicit production-start authorization — 2026-12-22

The user explicitly instructed the team to begin building AFTER ZERO from its current state, without waiting for every remaining planning stage. This authorization supersedes earlier blanket wording in this document that prohibited all implementation until Stages 0–8 were complete.

- Production may proceed in controlled, reviewable milestones.
- Stages 4–8 remain incomplete and should continue in parallel when useful; their incompleteness is not a blanket implementation blocker after this explicit authorization.
- Unresolved technical choices must remain marked provisional/open until evidence or explicit approval closes them.
- Godot 4.8 is the user-confirmed installed engine baseline.
- The initial Compatibility renderer setting is provisional and unbenchmarked.
- No local test, exported build, runtime result or FPS target attainment may be claimed until actually verified.

## Stage 3 closure update — 2026-12-23

Stage 3 design/decision work is complete. Godot 4.8 is the confirmed engine; Compatibility is the selected initial validation renderer. The only open technical gate is actual Godot 4.8 import/parser, runtime, smoke suite, Windows export and exported-build performance validation. No test result is claimed before execution.


## 14. Current status synchronization — 2026-12-26

The dated repository and validation snapshot is maintained in [`docs/PROJECT_STATUS.md`](PROJECT_STATUS.md). At the reviewed snapshot, Stages 0–2 are recorded complete, Stage 3 is design-complete with engine/runtime/export/benchmark acceptance still open, and Stages 4–8 are not accepted as complete. Existing documents for Stages 4–8 are partial planning artifacts; document existence alone does not satisfy their exit criteria. The older `docs/CURRENT_STATE_AUDIT.md` remains a historical audit and must not be used as a description of the current repository tree.

Production package status is separately tracked as P0–P8 in `docs/PROJECT_STATUS.md` and `docs/FINAL_PRODUCT_ROADMAP.md`. P0–P2 source integration does not imply full Godot runtime acceptance. P3 gameplay implementation remains outside the currently authorized boundary. No code, product decision, schema, or gameplay rule is changed by this documentation synchronization.
