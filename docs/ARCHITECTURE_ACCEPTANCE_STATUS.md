# AFTER ZERO — Architecture and Runtime Acceptance Status

**Last reconciled:** 2026-12-25  
**Baseline:** `work/p2-b-catalog-integration` at `c5d2a0b1ae566bec1bf1902faba739e2a2481690`  
**Evidence PR:** [#4 — Restore public GitHub Actions validation](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO_GAME/pull/4)  
**Agency workflow PR:** [#5 — Bootstrap Agency Agents task workflow](https://github.com/afterzeroaryandegar-hub/AFTER_ZERO_GAME/pull/5)

This index distinguishes source presence from validation and acceptance. A source file or Python reference test does not certify Godot runtime behavior.

## Status vocabulary

- **Contract:** behavior is described by an approved document or interface.
- **Source:** implementation exists in the inspected commit.
- **Python:** Python reference/contract suite has passed on the stated commit.
- **Godot:** Godot 4.8 import, parser, GDScript and SceneTree evidence exists.
- **Runtime accepted:** relevant behavior passed the required in-engine acceptance tests.
- **Performance accepted:** measured on the target hardware under a reproducible fixture.

## Evidence snapshot

| Area | Contract | Source | Python evidence | Godot evidence | Current status |
|---|---|---|---|---|---|
| Macro world and authored catalog | Present | Present | Included in 200-test pass on PR #4 head | Authored catalog hash mismatch in Godot fixture logs | Blocked |
| Deterministic RNG | Present | Present | Golden vector PASS; SHA-256 `c98ab19b114a027cb7a4f265d85945b0a276c17b8a132a0a3a28a49ee0a2e983` | Full GDScript parity not certified by Python | Partial |
| Chunk planning/materialization | Present | Present | Python contract suite passed on PR #4 head | Chunk fixture timed out; dependent-script compile error reported | Blocked |
| World event queue | Present | Present | Python suite passed on PR #4 head | 32 checks, 0 failures | Partial pass |
| World-time presentation | Present | Present | Python source checks included in suite | Dawn/noon/dusk and renderer-target fixture failures | Blocked |
| Save envelope and migration | Present | Present | Python suite passed on PR #4 head | 16 passed, 4 failed; envelope round-trip and legacy numeric equality failures | Blocked |
| Restore lifecycle / rollback | Present | Present | Source/contract checks passed on PR #4 head | Runtime failure-injection acceptance not established | Unverified |
| Chunk streaming performance | Provisional budgets documented | Present | Geometry/reference tests only | No target-device profile | Not measured |
| Art/asset pipeline and LOD | Early/partial | Placeholder materialization exists | Not applicable | No representative asset scene profile | Not accepted |
| MVP vertical slice | Product scope documented | Prototype and P2 bootstrap coexist in main scene | Not applicable | Full playable loop not accepted | Not ready |

## Exact CI evidence

PR #4 head: `23e9525917eac214551e0e5c5be6cea78af98ef1`  
PR #4 merge test commit: `a8dc03c84e1d736f2ac6f248152c236310fbd601`

- Python workflow: **success**. It ran 200 tests, reported the P2 RNG golden vector PASS and coordinate boundary fixtures PASS. Its own log explicitly says it certifies an independent Python reference only; Godot/GDScript parity, Windows export and performance remain unverified.
- Godot workflow: project import completed with exit code 0; the combined SceneTree suite failed. Reported failures include smoke/P1/macro/chunk/world-time/save fixtures. The chunk fixture timed out after 180 seconds.
- World event queue fixture: 32 checks, 0 failures.
- Save integrity fixture: 16 passed, 4 failed. The diagnostics show envelope decode returning null for newly constructed envelopes, and legacy decoded numeric fields represented as floating-point values where the fixture expects integer values.
- The Godot log also shows `AUTHORED_CATALOG_HASH_MISMATCH`, `Identifier not found: WorldSessionCoordinator` in a dependent script load, and repeated P2 startup/bootstrap errors during fixture runs.

**Important:** these checks ran against the PR #4 merge result (base `c5d2a0b` plus PR #4 validation/tooling/test changes), not the exact unmodified baseline commit. Do not label the exact baseline Python suite as independently rerun until it is executed against that SHA.

## Findings to investigate — facts vs hypotheses

### Confirmed observations

1. Godot 4.8 project import passed in the CI job.
2. The current combined Godot acceptance job did not pass.
3. The world-event-queue fixture passed 32 checks.
4. Save integrity reported 16 passed and 4 failed.
5. The Python suite passed 200 tests on the PR #4 merge result.
6. No target-device FPS, frame-time, peak RAM, navigation cost or load/unload latency has been measured.

### High-confidence hypotheses requiring isolated reproduction

1. **Save JSON numeric normalization:** the log shows legacy JSON values such as `version` arriving as `6.0`, while decoder code and tests use strict integer-type checks. Envelope metadata has similar strict `TYPE_INT` guards. This may explain the rejected envelope and legacy equality failures. Validate with a minimal Godot 4.8 parse/serialize fixture before changing persistence code.
2. **Authored catalog canonicalization:** Godot reports `AUTHORED_CATALOG_HASH_MISMATCH` against the authored JSON catalog. Numeric representation differences between the Python-authored canonical hash and GDScript JSON parsing are a candidate cause. Compare exact canonical byte strings and hashes before changing either implementation.
3. **World-time curve sampling:** the presentation tests fail at the expected dawn/noon/dusk values. The adapter samples a baked Curve; verify whether the curve is baked after its control points are added and compare `sample()` with `sample_baked()`.
4. **SceneTree test isolation:** the combined logs contain startup/bootstrap activity while fixtures execute. Determine whether the selected main-loop invocation is also instantiating the project main scene or causing autoload/class registration conflicts. Separate pure unit fixtures from main-scene integration fixtures.

These hypotheses are not approved fixes and must not be changed by assumption.

## Acceptance sequence

### Gate 1 — Isolate the harness

- [ ] Verify the exact Godot 4.8 CLI invocation for each SceneTree test class.
- [ ] Ensure pure unit fixtures do not unintentionally instantiate the game main scene.
- [ ] Ensure integration fixtures explicitly load the scene and required Autoloads.
- [ ] Ensure one failing fixture cannot leave the process running indefinitely; retain per-fixture timeout and fail-fast diagnostics.

### Gate 2 — Resolve deterministic data compatibility

- [ ] Reproduce the authored catalog hash mismatch with exact canonical bytes in Python and GDScript.
- [ ] Define and test one cross-language numeric canonicalization rule without changing authored content silently.
- [ ] Re-run macro world, catalog, and chunk fixtures against the same seed and fixture hashes.

### Gate 3 — Persistence acceptance (high risk)

- [ ] Create minimal JSON parse tests for integer, decimal, nested, and legacy payload values.
- [ ] Confirm envelope metadata type validation and payload decoding behavior.
- [ ] Test primary save, backup, temp file, corrupt primary fallback, and v6/v7 compatibility.
- [ ] Run crash-point/failure-injection tests around temp write, flush, read-back, backup rotation, and rename.
- [ ] Do not change Save Schema, migration policy, or existing save compatibility without explicit owner approval.

### Gate 4 — World-time and lifecycle acceptance

- [ ] Validate night/dawn/noon/dusk/wrap samples at exact phase boundaries.
- [ ] Validate renderer updates do not mutate authoritative simulation time.
- [ ] Validate startup with no save, restore with a valid save, and rejection of invalid save without overwriting it.
- [ ] Validate chunk load/unload, ownership, persistence round-trip, and rollback.

### Gate 5 — Target-device performance

No cloud runner can substitute for the user's Intel i3-1005G1 / approximately 4 GB RAM / Intel UHD laptop. When that machine and Godot 4.8 are available, record:

- [ ] Frame-time median, p95, p99 and worst frame.
- [ ] Peak process memory and active Node count.
- [ ] Chunk generation/materialization CPU time.
- [ ] Load/unload latency and visible gaps.
- [ ] Physics and Navigation cost.
- [ ] Save/load latency and bytes written.
- [ ] Low, typical and stress density using fixed seed and fixture hash.

The provisional chunk policy (40×40 units, enter radius 60, release radius 80, 24 active chunks, 128 Nodes per chunk, two loads/two unloads per pass) remains provisional until measured.

### Gate 6 — MVP vertical slice

- [ ] Keep scope to one representative neighborhood and the approved MVP survival loop.
- [ ] Integrate only the systems required to play from start, through a short survival objective, and back to a safe location.
- [ ] Keep future city-scale simulation and P3/P4 zombie/community behavior outside the MVP implementation unless separately approved.
- [ ] Replace placeholders only through explicit catalog/archetype versioning and restore compatibility.

## Change and approval policy

- No automatic merge to `main`.
- No Save Schema/migration changes without explicit approval.
- No approved gameplay design or balance changes without explicit approval.
- No destructive cleanup, history rewrite, force-push, or broad refactor.
- Validation and documentation may proceed on isolated branches; runtime fixes must be scoped, reviewed, and supported by reproducible evidence.
