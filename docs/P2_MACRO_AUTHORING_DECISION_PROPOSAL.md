# AFTER ZERO — Macro Layout Authoring Decision Proposal

**Status:** APPROVED — Option B selected by product owner on 2026-12-23. This document records the approved macro authoring split; numeric scale/density remain open.

## Decision DB-16 — authored/procedural split

### Option A — fully procedural constrained graph
- District anchors, road graph, landmarks and expansion corridors are generated from seed and constraint rules.
- Advantages: high seed variation, low hand-authored map maintenance.
- Risks: harder to guarantee authored pacing, landmark composition, recognizable silhouettes and route readability; more generator complexity and validation burden.

### Option B — authored macro anchors + procedural connective graph/detail (recommended)
- Author a small, curated set of stable district/landmark anchors, protected route constraints and macro composition rules.
- Generate the connecting road graph, secondary streets, parcel structure and local detail deterministically from the world seed.
- Advantages: controlled city identity/readability while retaining seed variation and scalable procedural detail; authored content remains compact.
- Risks: requires governance/versioning of authored anchor catalogs and constraints; seed variation is bounded by the authored framework.

### Option C — authored macro map + procedural local detail
- Author the full macro road/district topology and major landmarks; generate building placement, props and local variations procedurally.
- Advantages: strongest spatial/narrative control and easiest macro-level QA.
- Risks: less world-to-world variation, more authoring effort, and map expansion depends on authored topology.

## Recommended baseline

Option B is approved: it balances the continuous multi-district city scope, readable navigation and deterministic seed variation while keeping authored data to stable anchors/constraints rather than a complete hand-authored map.

## DB-16 approval boundary

Approval covers only the macro content split. It does not approve:
- exact district count, city footprint, chunk dimensions or density;
- exact road widths, block sizes or building counts;
- P3/P4 gameplay rules;
- final art/landmark catalog.

## DB-17 — city scale and density

Do not lock numeric scale before P2-B/G measurements. P2-B should produce comparable small/medium/large macro samples using the same generator and authored constraints. Record traversal time, route alternatives, landmark readability, macro generation time, memory estimate and expansion headroom. Product approval of final footprint/density follows those measurements.

## Required evidence before final scale approval

- Same seed set and same macro constraints across candidate profiles.
- District-to-district route reachability and route diversity.
- Representative traversal time at the intended player movement speed.
- Landmark visibility/readability from the elevated isometric camera.
- Macro generation determinism and generation-time distribution.
- Estimated chunk count and persistent record growth at each profile.

**Decision record (2026-12-23):** Product owner approved Option B. P2-B may implement authored district/landmark anchors, protected route constraints and macro composition rules, with deterministic seed-driven generation of connecting road graph, secondary streets, parcel structure and local detail. Approval does not set district count, city footprint, chunk dimensions, density, road widths, block sizes, building counts or final art catalog. DB-17 numeric scale/density remains deferred until comparable P2-B/G evidence exists.
