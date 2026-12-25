# AFTER ZERO — Authoritative Project Status

**Snapshot date:** 2026-12-26  
**Repository:** `afterzeroaryandegar-hub/AFTER_ZERO_GAME`  
**Active development branch:** `work/p2-b-catalog-integration`  
**Reviewed branch HEAD:** `891d17a5758139fd46d7392afbce23e6f105b1df`  
**Engine baseline:** Godot 4.8  
**Product target:** Windows PC, 3D third-person/isometric presentation, single-player and offline; Android is later, not the current production target.  
**Cost policy:** real-cost-zero tools, services and assets.

> This file is the single current status reference. Dated notes in other documents and archived build logs are historical unless explicitly revalidated against the reviewed HEAD. Source integration, test authoring, test execution, runtime acceptance and final product completion are separate states.

## 1. Executive status

- **Governance stages 0–2:** Completed according to their recorded exit evidence; Stage 2 is a historical audit and is not a substitute for this dated status snapshot.
- **Governance Stage 3:** Technical architecture/design completed. Godot 4.8 is the engine baseline; Compatibility is the initial validation renderer, not a benchmark-proven final renderer. Runtime, export and hardware benchmark gates remain open.
- **Governance stages 4–8:** Not yet accepted as completed. Some planning documents exist, but their full exit evidence has not been reviewed and signed off.
- **Production packages P0–P2:** Source integration is recorded complete for the approved bounded foundation and connected six-family P2 sample. This does not mean all engine/runtime acceptance gates passed.
- **P3:** Architecture/proposal work exists. Zombie-ecology gameplay implementation is not authorized by the current approval boundary.
- **P4–P8:** Not yet implemented as complete production packages.

## 2. Repository and code checkpoint

| Item | Verified value |
|---|---|
| Active branch | `work/p2-b-catalog-integration` |
| Reviewed HEAD | `891d17a5758139fd46d7392afbce23e6f105b1df` |
| Latest commit in this snapshot | `891d17a` — preserve legacy player-health float during migration |
| Previous relevant checkpoint | `29930de` |
| Game source changes in this documentation refresh | None |

This refresh changes documentation only. It does not alter game scripts, scenes, assets, schemas, gameplay rules, branches used for production, or the user's local checkout.

## 3. Production package status

| Package | Source status | Acceptance status |
|---|---|---|
| P0 — technical foundation | Source foundation integrated | Godot project import/parser, full startup, Windows export and target-hardware benchmark remain open |
| P1 — survival/injury | Approved source systems integrated | Targeted evidence exists; full current-HEAD integration/runtime acceptance remains open |
| P2 — persistent world | P2-A through P2-G source integration recorded complete for the approved connected sample | Full current-HEAD suite, end-to-end world startup/restore, navigation, persistence fault injection and performance acceptance remain open |
| P3 — zombie ecology | Proposal/contracts only | Gameplay implementation not authorized |
| P4 — survivor community | Not started as a complete package | Open |
| P5 — legacy/succession | Not started as a complete package | Open |
| P6 — content/presentation/UX | Production-quality art/audio/animation/UI not complete | Open |
| P7 — full integration/balance/QA | Not started as a complete package | Open |
| P8 — release | No final release candidate | Open |

P2's six district-family sample and primitive authored placeholders are an engineering integration sample, not the final city, final art, or a final city-scale decision.

## 4. Test evidence — exact scope matters

### Confirmed targeted runs

- **P2 save-integrity test:** Godot 4.8 headless, `tests/p2_save_integrity_test.gd`, **31 passed / 0 failed**, exit code 0, on reviewed HEAD `891d17a`.
- **P1 foundation test:** Godot 4.8 headless, `tests/p1_foundation_test.gd`, **162 checks / 0 failures**, on prior checkpoint `29930de`. This predates `891d17a`; do not label it a current-HEAD run.
- **Targeted Python validation:** **48 tests passed** in a prior reported run. This is historical evidence; no claim is made that the same Python set was rerun on `891d17a`.

### Not established by those runs

- A complete current-HEAD Python suite pass.
- A complete combined P1/P2 Godot suite pass on `891d17a`.
- Full project import and main-scene runtime acceptance beyond the specific tests actually executed.
- Full save/load, migration, rollback, crash/power-loss durability, Windows export, clean-install launch or long-session stability.
- Target-hardware frame-time, FPS, memory, streaming and Navigation benchmarks.
- Final renderer selection or final city scale.

Do not rerun already-passed targeted tests without a concrete regression reason. When a new test is needed, identify the exact test and code path first; do not request broad repeated validation by default.

## 5. Governance stage status

| Stage | Current status | Important qualification |
|---|---|---|
| 0 — governance baseline | Completed | Governance and repository boundaries recorded |
| 1 — product definition | Completed | Product scope and approved decisions recorded |
| 2 — current-state audit | Completed historically | This dated status snapshot supersedes old audit descriptions of the repository tree |
| 3 — technical architecture | Design completed | Engine/runtime/export/benchmark acceptance remains open |
| 4 — art, animation, audio, UX/UI | Not accepted | Art direction and production pipeline need a complete reviewed deliverable |
| 5 — executable roadmap | Not accepted | Existing roadmap is a baseline; task-level estimates and acceptance mapping need reconciliation |
| 6 — AI/tool allocation | Not accepted | Agency role library is a reference method, not proof of autonomous agents or installed services |
| 7 — QA/release system | Not accepted | Test strategy exists in parts; complete release evidence and operational checklist remain open |
| 8 — daily production management | Not accepted | Current status and memory protocol are being consolidated in this refresh |

A stage is completed only when its documented exit evidence is reviewed. A document existing is not enough.

## 6. Active decisions and constraints

- Keep the project real-cost-zero. Do not introduce paid APIs, subscriptions, cloud compute or assets with unclear commercial rights.
- Keep the approved 3D direction; do not revive the old 2D/pixel-art or low-poly prototype as the production art direction.
- Maintain the low-end hardware scalability objective. The user's laptop is a real constraint for feasibility and performance planning; do not invent benchmark results.
- Keep the six-need survival experience low-micromanagement.
- Zombie infection remains bite-caused; active window 24 in-game hours, followed by a separate 48-hour critical window under the approved decision set. Do not revive superseded timing.
- Keep temporary P2 primitive placeholders replaceable through explicit catalog/version/archetype identity.
- Preserve save-first/recovery-first behavior. Do not silently reset, regenerate or overwrite recoverable world state.
- Do not begin P3 gameplay implementation, add unapproved gameplay rules, change schema policy or change city-scale decisions without the required approval.
- The user's first personal playtest remains deferred until the complete final game and release QA are ready.

## 7. Next controlled work

1. Review and accept this documentation synchronization through the dedicated documentation branch/PR.
2. Reconcile any remaining stale status references against this file; keep old detailed logs in the archive.
3. Continue the next approved governance deliverable without reopening completed code/tests unnecessarily.
4. For any future technical validation, state the exact file/test/engine path and why it is needed before asking the user to run it.

## 8. Documentation synchronization

- Review PR: [#10 — synchronize project status and build records](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO_GAME/pull/10).
- State at snapshot: open draft, not merged. Production branch and game source remain unchanged.

## 9. Authority map

- Current game status: this file.
- Technical test history and exact run evidence: `docs/BUILD_STATUS.md`.
- Product package definitions: `docs/FINAL_PRODUCT_ROADMAP.md`.
- Governance stages and approval boundaries: `docs/PROJECT_GOVERNANCE.md`.
- Approved design decisions: `تصمیم های نهایی.md` in the memory repository; detailed decision history remains in its decision log.
- Assistant operating rules and cross-chat continuity: `STUDIO_MEMORY/CORE_OPERATING_CHARTER.md` and `STUDIO_MEMORY/CURRENT_STATE.md` in the memory repository.

**Last synchronized:** 2026-12-26. Revalidate this snapshot whenever the active branch HEAD, test evidence, product approvals or production scope materially changes.
