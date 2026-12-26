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

## Follow-up source-only review (2026-12-25)

### Authored catalog hash reconciliation

**Correction to this subsection (2026-12-25):** the earlier independent recomputation matched the authored JSON's original numeric representation, but it did not reproduce Godot 4.8's JSON.parse_string() Variant representation. It therefore did not establish that the parsed catalog hashes match in GDScript. The matching values below are source-file-level checks only; they are not a Godot runtime parity result. The observed AUTHORED_CATALOG_HASH_MISMATCH must remain an active acceptance failure until canonical bytes are compared after Godot parsing.

| Catalog payload | Declared SHA-256 | Independently recomputed | Result |
|---|---|---|---|
| v1 `anchors + constraints + landmarks` | `e48b6f71beb646d7c07ab8eee355d2609df39569e39e132cbe64b3c0e3e2f78a` | Same | Match |
| v2 `anchors + constraints + landmarks` | `acdc83aeb794271e03ed2fabe7aeb35461161402508f76de224f4d5d87744d67` | Same | Match |
| v2 `district_region_catalog` payload excluding its own hash field | `5d5faddfca774283f798f908963cd19ec816ec4fb568d0caa8d58419361ef04b` | Same | Match |

The v1/v2 catalog JSON, P2MacroWorld, startup bootstrap, and world-time source files have identical Git blob SHAs on the development branch and the CI-restoration branch. The macro-world test also contains an intentional negative case that supplies an all-zero expected hash and asserts that generation fails. However, the positive-path assertions at lines 184–205 also generate worlds from the parsed authored v1/v2 catalogs, and those assertions fail in the same fixture. A likely mechanism is integer-token normalization: authored coordinates/weights include integer JSON values, while Godot's parser can expose integer-looking values as floats; _canonical_json() then emits a different numeric token (for example -8 versus -8.0) before hashing. This is a high-confidence hypothesis, not yet a reproduced runtime fact. **Do not edit authored catalog hashes or canonicalization until the exact post-parse canonical bytes and cross-language contract are verified.**

### World-time presentation source observation

- `P2WorldTimePresentationConfig.daylight_curve()` constructs the five authored control points at phases 0, 0.25, 0.5, 0.75 and 1.0.
- `P2WorldTimeAdapter.sample()` reads the curve through `sample_baked()`.
- The current config source does not explicitly call `Curve.bake()` after adding the points. This is a concrete item to verify against Godot 4.8 behavior, not a confirmed root cause. At the laptop stage, compare `sample()` and `sample_baked()` at exact control points and immediately adjacent phases before changing the implementation.

### Godot harness source observation

The PR #4 runner starts each fixture in a separate Godot process using its declared SceneTree main-loop class and applies a 180-second timeout per fixture. This already prevents in-process state leakage between fixtures. The remaining harness question is narrower: whether project autoloads or startup/bootstrap behavior are initialized in the intended way for each custom main-loop invocation, and whether the failing log lines belong to an expected negative test or a positive acceptance assertion. Keep this for the laptop/Godot reproduction; do not rewrite the runner speculatively.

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

## Source/log diagnosis update (2026-12-25, after PR #4 log inspection)

### SaveManager — integral-type acceptance is not the full issue

The PR #4 Godot log gives three distinct observations:
- Newly built v6 and v7 envelopes decode to null in the fixture.
- An unwrapped legacy payload is parsed with version: 6.0, while the expected test dictionary contains integer version: 6; the test's strict Variant equality therefore fails even though the numeric values are equivalent.
- The envelope decode failures also affect the existing v6 envelope round-trip and the new v7 envelope round-trip.

PR #8 adds integral-float checks for metadata and normalizes the migrated version, but source review shows that it still requires both _canonical_json(parsed) == raw_text and _canonical_json(payload) == record_bytes_text. Those comparisons can still fail after Godot JSON parsing changes the numeric Variant representation. The current CI evidence predates PR #8, so it does not validate or invalidate the PR #8 head. PR #8 is explicitly blocked pending a corrected canonical-byte strategy and a Godot 4.8 run.

Any follow-up must retain SHA-256 record verification, manifest-root verification, exact byte-length validation, fixed envelope fields, and rejection of fractional/non-finite values. Do not remove integrity checks as a shortcut. Save Schema and migration policy remain unchanged.

### Macro World — positive-path catalog generation also fails

The P2MacroWorld.generate() implementation hashes canonicalized dictionaries after catalog JSON parsing. The test's positive-path v1 and v2 generation assertions fail along with downstream region/site/composition checks. Since authored catalog values include integer-valued coordinates and weights, Godot's parsed numeric representation may produce canonical bytes different from the source JSON's original numeric representation. This explains the observed hash mismatch more directly than the earlier negative-fixture-only interpretation, but still requires a minimal Godot 4.8 reproduction and Python/GDScript byte-for-byte comparison.

The persistence snapshot round-trip and legacy manifest assertions also fail in the same macro fixture. Treat them as separate failures to isolate after the catalog-generation path is made observable; do not assume all 13 failures share one cause.

### World time

All four dedicated presentation assertions (dawn, noon, dusk, renderer target application) fail. The config adds five points to a new Curve and the adapter calls sample_baked(); the config source does not explicitly call Curve.bake(). Verify the Godot 4.8 bake lifecycle and compare sample() against sample_baked() before changing the implementation.

### SceneTree fixture / Autoload behavior

The chunk fixture reports Identifier not found: WorldSessionCoordinator while compiling a dependent script. Other fixtures can access the SaveManager Autoload, and the logs show startup/bootstrap activity during fixture execution. This is evidence of a fixture invocation/initialization mismatch, not proof that the Autoload is globally absent. Inspect the exact runner invocation and isolate pure fixtures from project-main-scene startup before changing Autoload declarations or runtime code.

## Non-Godot candidate work completed (2026-12-25)

Two isolated source candidates were prepared after the log/source diagnosis:

- **SaveManager candidate — PR #8**: canonical numeric lexemes are normalized outside JSON strings before canonical-byte comparison; record SHA-256, byte length, manifest-root validation, strict envelope shape, canonical whitespace/key ordering, and fractional-number rejection remain in place. Parsed payloads recursively restore integer Variant semantics for whole-number values so strict integer validators in InventoryManager and P1 participants can accept parsed saves. Legacy v6/v7 fixture coverage was expanded. No Save Schema or migration change.
- **Macro numeric parity + daylight candidate — PR #9**: GDScript and Python canonicalizers normalize exact integral numeric values within the IEEE-754 safe integer range; parsed whole-number anchor coordinates are accepted; the authored daylight Curve is explicitly baked after its control points are added. No authored catalog JSON/hash or macro schema change.
- **Python validation harness corrections**: the source extraction helper now supports both GDScript `func` and Python `def` blocks; assertions were aligned with the actual SaveManager Autoload name; a duplicated `snapshot()` method is selected from the intended `WorldPersistenceStore` class rather than the first method with that name.

### Python-only evidence

A temporary integration-validation branch, `validation/combined-python`, at commit `de5d793540fe5aa6196d05fe8fc919ec9a8bb919`, included both candidate change sets and ran the complete Python pre-Godot gate:

- 203 Python/source/data tests: PASS.
- P2 RNG golden vector: PASS; SHA-256 `c98ab19b114a027cb7a4f265d85945b0a276c17b8a132a0a3a28a49ee0a2e983`.
- Coordinate floor boundary fixtures: PASS.
- Scope limitation: this run does not parse or execute GDScript and does not certify Godot behavior, catalog hash parity in-engine, Curve sampling, SaveManager SceneTree behavior, Windows export, or target-device performance.

PR #8 and PR #9 remain draft and unmerged. The combined validation branch is evidence-only; it is not the active development branch. The only remaining acceptance work for these source candidates is Godot 4.8 parser/SceneTree verification, followed by the already-listed persistence failure-injection and target-device performance gates. No changes were made to `main` or `work/p2-b-catalog-integration`.