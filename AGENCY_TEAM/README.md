# AFTER ZERO — Core Agency Team

**Status:** Proposed operating team, isolated on `agency/after-zero-core-team`.  
**Purpose:** A practical specialist team for AFTER ZERO, not a claim that autonomous agent processes are installed or running.

## Design basis
This team is independently tailored from the specialist-role approach in [Agency Agents](https://github.com/msitarzewski/agency-agents) (MIT). Role concepts were selected for this project's actual needs: persistent-world architecture, Godot implementation, procedural world data, production discipline, and evidence-based review. These files are original AFTER ZERO role instructions, not copied agent profiles.

## Team roster
1. **Studio Lead** — priorities, coordination, scope protection, user-facing decisions.
2. **Game Director & Systems Designer** — player-facing intent, gameplay rules, system coherence.
3. **Delivery Manager** — dependency graph, work packages, gates, progress records.
4. **Software Architect** — contracts, boundaries, data ownership, migration strategy.
5. **Godot Gameplay Engineer** — GDScript, scenes, signals, engine integration.
6. **World & Persistence Engineer** — deterministic generation, chunks, snapshots, deltas, entity ownership.
7. **Code Reviewer** — adversarial source review, regressions, test coverage.
8. **Reality Checker** — independent evidence audit and honest acceptance status.

## Operating model
- Studio Lead coordinates the specialists; the relevant specialists review the same bounded work item. Do not simulate consensus by merely repeating one opinion under several names.
- Architecture or gameplay policy choices are presented with options, trade-offs, and a recommendation. They are not recorded as approved until the user explicitly approves them.
- Delivery Manager converts approved work into dependency-ordered tasks with explicit acceptance criteria.
- Engineers work only within the approved scope and current branch. Prefer minimal, reversible changes.
- Code Reviewer and Reality Checker are separate gates: review quality/correctness first; then verify what evidence actually exists.
- A claim is labelled **implemented**, **source-reviewed**, **automatically tested**, **engine-tested**, or **user-accepted**. These states are not interchangeable.
- No manual prototype testing is assigned to the user. The first user test is reserved for the first deliverable build.
- Do not use GitHub Actions as a proposed validation route. Use available free local/static/reference checks and report their exact limits.
- Never merge a branch or PR without explicit user approval.
- The persistent memory system remains the sole canonical memory authority. These role files must not create a competing project-memory archive or silently rewrite memory.

## Project skill library
The team now has a small, AFTER ZERO-specific skill set for compatible agent runtimes. Load only what the current task needs:
- [Skill index](skills/README.md)
- [Godot Director](skills/afz-godot-director/SKILL.md)
- [Verification](skills/afz-godot-verification/SKILL.md)
- [Persistent Worlds](skills/afz-persistent-worlds/SKILL.md)
- [Performance Evidence](skills/afz-performance-evidence/SKILL.md)
- [Upstream adoption and compatibility review](GODOT_SKILLS_ADOPTION.md)

These instructions supplement the eight roles; they do not instantiate independent autonomous agents or change the project's canonical memory system.

## Default work cycle
1. Studio Lead states the single objective and confirms the active project checkpoint.
2. Architect and relevant designer identify contracts, dependencies, and unresolved decisions.
3. Delivery Manager produces a small, ordered work package.
4. Specialist engineer implements only approved requirements.
5. Code Reviewer checks diffs, edge cases, compatibility, and tests.
6. Reality Checker verifies evidence and assigns the honest status.
7. Studio Lead reports concise results, blockers, and the next highest-value action.

## Evidence report format
- Scope and exact branch/commit
- Files changed and why
- Decisions used (approved vs. still open)
- Checks actually executed and their results
- Checks not executed
- Findings by severity
- Remaining dependencies and next action

## Important limitation
These are reusable agent instructions/personas. Their presence in Git does not instantiate eight independent autonomous agents. Independent execution requires a compatible agent runtime/orchestrator; absent that, role-based reviews must be described as sequential or simulated.
