# DB-17 Comparative Fixture Profiles — Test Only

**Status:** provisional engineering fixtures; NOT a product decision, production catalog, world-size selection, or benchmark result.  
**Decision:** DB-17 remains OPEN.  
**Branch:** `work/p2-b-catalog-integration`

## Purpose

Provide three controlled inputs for comparing city-footprint and landmark-density behavior while preserving the approved P2-B conceptual layout and logical road topology. These values exist only to exercise scale-sensitive data paths and half-open chunk ownership. They are normalized multipliers, not meters, world units, district dimensions, or target content quantities.

## Fixture matrix

| Fixture | Abstract coordinate multiplier | Landmark-count multiplier | Intended comparison |
|---|---:|---:|---|
| small | 1 | 1 | smallest baseline |
| medium | 2 | 2 | doubled abstract footprint and landmark count |
| large | 3 | 3 | tripled abstract footprint and landmark count |

All profiles derive from the same fixture anchors and protected constraints. Anchor X/Z coordinates are multiplied uniformly; district identity, conceptual side, route constraints, seed, generator version, and content-catalog version remain fixed. Landmark records are test-only placeholders attached to the commercial district. Chunk width/depth in these tests are also multiplied by the same factor so that the test compares scale-independent ownership rather than selecting physical DB-04 dimensions.

## Required assertions

- All three macro models validate.
- Logical road-edge identity and endpoint connectivity are equal across profiles; geometry is allowed to scale.
- Landmark counts match only the fixture's provisional count multiplier.
- Every fixture landmark is projected into exactly one chunk under half-open ownership.
- Repeated construction remains deterministic under the existing macro hash/descriptor contracts.

## Interpretation limits

- The 1:2:3 multipliers are deliberately simple test inputs, not evidence that these are desirable game-world proportions.
- Landmark count is a minimal density proxy, not a representative authored catalog or a density-per-area recommendation.
- No traversal-distance, readability, generation-time, allocation, memory, navigation, rendering, content-workload, or performance benchmark is claimed.
- The fixtures do not choose DB-17 or DB-04. Real candidate dimensions/density and user-visible travel scale require representative content and the benchmark protocol in `P2_DECISION_BENCHMARK_REGISTER.md`.
- Do not copy these values into production defaults or startup data.

## Evidence status

Python and GDScript fixture assertions have been added to the existing macro test suites. They are source changes only until the exact committed test suites are executed. Godot 4.8 parser/import/runtime and actual benchmark evidence remain separate gates.


## P2-C composition fixture boundary — 2026-12-24

The source now includes a deterministic local-content composer that selects weighted archetype IDs for explicit authored candidate sites using an isolated `district_detail` RNG stream per stable site. This can exercise medical, military and outskirts family inputs without selecting parcel geometry, candidate-site spacing, density, building counts or production content. Any site coordinates/options used in tests remain test fixtures, not production authored catalog data or DB-17 targets.
