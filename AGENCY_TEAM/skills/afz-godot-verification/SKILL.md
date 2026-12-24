---
name: afz-godot-verification
description: Define and audit automated verification for AFTER ZERO without overstating source review, static checks, executed tests or engine validation.
---

# AFTER ZERO Verification

## Verification hierarchy

Report each level separately:

1. **Source-reviewed** — relevant source and diffs were inspected.
2. **Static-checked** — a named static check actually ran (for example Python AST parsing); state exact scope.
3. **Automatically tested** — a test command actually ran and its result is known; record command, scope and outcome.
4. **Engine-tested** — the target Godot version actually imported, parsed, ran or exported the relevant project.
5. **User-accepted** — the user explicitly accepted the delivered behavior/build.

A source inspection, test added to the repository, or test that was merely designed is not an executed test.

## Test design

- Reuse the repository's existing Python and GDScript test conventions. Do not introduce a new test framework or dependency without approval.
- Prefer deterministic fixtures, explicit assertions, bounded execution, nonempty test cases and machine-readable evidence.
- A passing process exit code is insufficient when logs contain script, parse, compile or engine errors.
- Separate structural/data assertions from scene rendering, runtime behavior and target-device performance.
- For hashes/fingerprints, record the exact engine build and fixture inputs; do not compare across unpinned versions.
- Preserve failure evidence. Never silently update a golden baseline or weaken an assertion to obtain a pass.

## Current project constraints

- Do not use GitHub Actions as a proposed validation route.
- Do not ask the user to manually test prototypes. The user's first personal test is reserved for a deliverable build.
- Do not claim Python, GDScript or Godot tests ran unless the command was actually executed in the current environment and its result was inspected.
- Report unavailable checks explicitly and continue with the strongest safe validation that is possible.
