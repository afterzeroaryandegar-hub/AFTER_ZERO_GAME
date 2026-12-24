# DB-17 Comparative Fixture Profiles — Test Only

**Status:** comparative fixtures remain test-only; the selected P2 connected-sample baseline is documented in the decision section below.  
**Decision:** DB-17 CLOSED for the P2 connected sample; full-city scale remains a later content-scaling decision.  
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

The source now includes a deterministic local-content composer that selects weighted archetype IDs for explicit authored candidate sites using an isolated `district_detail` RNG stream per stable site. Historical checkpoint: this composer originally exercised explicit candidate-site fixtures without selecting production parcel geometry or density. The later selected P2 baseline is documented below; test-only site fixtures remain non-production.


## DB-17 selected initial sample baseline — 2026-12-24

Selected for the P2 connected sample: six authored district families around the existing macro anchor graph; nominal core anchor spacing 120 world units; each district's authored region polygon is 112×112 world units; expansion remains a separate connected macro anchor rather than a final city boundary. The active region catalog v2 selects frontage spacing 12, road half-width 2.5, frontage setback 2, parcel dimensions 10×8, local-street spur spacing 36, spur length 24, and local road width 3.5. The P2 chunk policy selects 40×40 world-unit chunks. These values form an explicit, reproducible initial content baseline chosen from the authored topology; they are not claims of measured real-world density, final art scale, or final full-city footprint.

The 1×/2×/3× comparative fixtures remain test-only normalized profiles. They are retained for topology, ownership and deterministic-hash comparisons and are not alternate production profiles. DB-17 is closed for the P2 connected sample; full-city expansion beyond the authored six-family sample remains a later content-scaling task.
