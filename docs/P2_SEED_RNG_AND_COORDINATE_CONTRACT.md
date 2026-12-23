# AFTER ZERO — Seed, Random Stream and World Coordinate Contract

**Status:** P2-A technical decision proposal with logical decisions selected; GDScript implementation and cross-platform/runtime conformance remain unverified.  
**Scope:** DB-01 seed representation, DB-02 deterministic PRNG/stream derivation, DB-05 world coordinate origin and negative-coordinate mapping.

## 1. Decisions

| Decision | Selected logical contract | Remaining gate |
|---|---|---|
| DB-01 — world seed | 128-bit seed represented as exactly 32 lowercase hexadecimal characters; canonical binary form is 16 bytes | Validate Godot serialization/parsing and golden vectors |
| DB-02 — PRNG | xoshiro128** with SHA-256 domain-separated stream derivation; four explicit unsigned 32-bit state words | Implement in GDScript; golden-vector and cross-platform fixtures |
| DB-05 — coordinate origin | One world-global X/Z grid anchored at world origin (0,0); macro anchors map into this grid | Validate precision/navigation integration; chunk dimensions remain DB-04 |

These decisions are algorithmic contracts, not performance claims. The seed is not a security credential and the PRNG is not cryptographic.

## 2. World seed representation

- Canonical textual representation: 32 lowercase hexadecimal characters, no prefix, separators or whitespace.
- Canonical binary representation: exactly 16 bytes, decoded left-to-right from the hex string.
- Seed equality is byte equality, not locale-sensitive text comparison.
- A newly created world receives one 128-bit seed; loading or migrating a world must preserve it exactly.
- Fixed user/test seeds are accepted as the same canonical representation.
- Seed generation may use the engine/platform cryptographic random-byte API once at world creation. Randomness is not used during deterministic generation after the seed is stored.
- Invalid length, non-hex characters, uppercase noncanonical text or a missing seed in a world that requires one must be rejected or handled by an explicit versioned migration; never silently replace it with a new seed.

## 3. Canonical stream derivation

Each subsystem receives an independent stream. Stream initialization is SHA-256 over this exact byte sequence:

1. Each field is encoded as u32_be(byte_length) || field_bytes.
2. Fields, in order:
   - UTF-8 AFTER_ZERO;
   - UTF-8 P2_RNG_STREAM;
   - four-byte big-endian RNG derivation version (1);
   - the 16 raw world-seed bytes;
   - UTF-8 generator version;
   - UTF-8 content-catalog version;
   - UTF-8 stable subsystem key;
   - UTF-8 stable region/district key, or the canonical empty field when not applicable.
3. SHA-256 is computed over the concatenation.
4. The first 16 digest bytes are decoded as four big-endian unsigned 32-bit words to initialize xoshiro128** state.
5. The all-zero state is invalid. If encountered, derive the fallback state from the next 16 digest bytes; if that is also all-zero, reject the stream initialization as an integrity failure.

Subsystem keys are stable, versioned domain names, not class names, file paths or scene-node paths. Examples: district_macro, road_topology, building_placement, vegetation, loot_distribution. A subsystem may not share or consume another subsystem's stream.

Changing a subsystem's random draw count must not alter any other subsystem's output. A change to derivation encoding, hash, PRNG or stream-key semantics requires a new RNG derivation version and explicit compatibility handling.

## 4. xoshiro128** transition

All state words and intermediate bitwise values are unsigned 32-bit values represented in a non-negative integer range 0..0xFFFFFFFF. After arithmetic or bitwise operations, mask to 32 bits.

For state (s0, s1, s2, s3):

- Output: rotl32((s1 * 5) mod 2^32, 7) * 9 mod 2^32.
- t = (s1 << 9) mod 2^32.
- s2 = s2 XOR s0.
- s3 = s3 XOR s1.
- s1 = s1 XOR s2.
- s0 = s0 XOR s3.
- s2 = s2 XOR t.
- s3 = rotl32(s3, 11).

rotl32(x,k) = ((x << k) OR (x >>> (32-k))) mod 2^32. Inputs are masked to 32 bits before rotation. All operations must use explicit unsigned-32 semantics; do not rely on platform-native signed overflow.

## 5. Sampling rules

- Canonical generation decisions use integer outputs and integer weights.
- Bounded integer sampling uses rejection sampling to avoid modulo bias; do not use output % bound directly without rejection.
- Weighted choice uses a canonical sorted candidate list and integer cumulative weights with stable ID tie-breaks.
- Persistent IDs, topology, ownership, district classification and event identity must not depend on floating-point random values.
- If a visual-only float sample is required, derive it from a fixed documented bit slice and exact power-of-two divisor; it may not affect persistent identity or world topology.
- Every stream's call order is local to its subsystem. Parallel execution must produce byte-equivalent results to serial execution for the same canonical inputs.

## 6. Coordinate origin and chunk mapping

- World-global horizontal coordinates use X/Z with origin (0,0); the origin is fixed for the lifetime of a world.
- Chunk coordinates are signed integer grid coordinates.
- Given positive chunk dimensions (size_x, size_z), map world position (x,z) to:
  - chunk_x = floor((x - origin_x) / size_x);
  - chunk_z = floor((z - origin_z) / size_z).
- Use mathematical floor, never truncation toward zero. Negative coordinates must map symmetrically around the origin.
- Local chunk coordinates are derived from the same origin and chunk coordinate; shared boundaries use one documented half-open interval convention [min, max) to prevent double ownership.
- Macro anchors, roads, district boundaries and stable spatial IDs use the same world-global coordinate frame. They must not redefine the chunk origin independently.
- Chunk dimensions, vertical partitioning, local scene transform and floating-origin strategy remain separate DB-04/DB-05 implementation evidence; this contract does not choose chunk size.

## 7. Golden vector

The following vector is normative for canonical stream derivation and xoshiro128** implementation:

**Inputs**
- World seed: 00000000000000000000000000000001
- RNG derivation version: 1
- Generator version: generator_v1
- Content catalog version: catalog_v1
- Subsystem key: district_macro
- Region key: region_root

**SHA-256 stream digest**
c98ab19b114a027cb7a4f265d85945b0a276c17b8a132a0a3a28a49ee0a2e983

**Initial state (four big-endian u32 words)**
C98AB19B 114A027C B7A4F265 D85945B0

**First eight xoshiro128** outputs**
0137E783 4FC1EDC6 6691CA3E 3704BC35 32CCD8B3 93C3704F EDE1B608 011B2E41

The implementation must reproduce the digest, initial state and output sequence exactly before being used for world generation.

## 8. Required fixtures

| Fixture | Assertion |
|---|---|
| SRNG-001 | Seed accepts exactly 16 bytes / 32 lowercase hex characters and rejects malformed forms. |
| SRNG-002 | Save/load preserves the exact seed bytes. |
| SRNG-003 | Canonical field encoding matches the normative SHA-256 digest. |
| SRNG-004 | Initial xoshiro128** state matches the four normative words. |
| SRNG-005 | First eight outputs match the normative vector. |
| SRNG-006 | All-zero PRNG state is rejected or deterministically re-derived by the specified fallback. |
| SRNG-007 | Changing one subsystem key changes only that stream's state. |
| SRNG-008 | Changing a subsystem's draw count does not change any other subsystem stream. |
| SRNG-009 | Candidate iteration order does not change weighted selection after canonical sorting. |
| SRNG-010 | Bounded integer sampling is unbiased by rejection and handles boundary bounds. |
| SRNG-011 | Negative coordinates map by mathematical floor, including exact boundary values. |
| SRNG-012 | Adjacent chunks use non-overlapping half-open coordinate intervals. |
| SRNG-013 | Serial and parallel data generation are byte-equivalent for identical canonical inputs. |
| SRNG-014 | Generator/RNG version changes are explicit and never silently reinterpret an existing world. |

## 9. Decision register impact

- DB-01: CLOSED at logical representation/encoding level; implementation and serialization fixtures remain required.
- DB-02: CLOSED at algorithm/stream-contract level; GDScript implementation, golden vectors and cross-platform fixtures remain required.
- DB-05: CLOSED at logical origin/grid mapping level; precision/navigation integration remains required. Chunk size remains DB-04 OPEN.
- DB-04: remains OPEN; no physical chunk dimensions are selected.
- DB-16/DB-17: remain product/design decisions and are not inferred from this technical contract.

## 10. Non-goals

This document does not implement a generator, select chunk dimensions, approve city footprint/district density, define a floating-origin runtime, or claim Godot 4.8 or cross-platform execution.


## GDScript implementation checkpoint — 2026-12-24

Added scripts/p2_seed_rng.gd with canonical lowercase 128-bit seed parsing, length-prefixed domain-separated SHA-256 stream derivation, xoshiro128** state/output transitions, unbiased rejection-sampled bounded integers, canonical weighted choice, and mathematical-floor world-grid coordinate mapping. The implementation uses explicit 32-bit masking and rejects invalid/all-zero stream states. The normative golden digest, initial state and first eight outputs are encoded in tests/p2_seed_rng_test.gd alongside seed validation, bounded sampling, insertion-order stability and negative/exact-boundary coordinate fixtures.

The GDScript test contains 20 assertions and is authored/read back only; it has NOT been executed. The existing independent Python reference verifier remains a separate reference check and does not establish GDScript parity. DB-01/DB-02/DB-05 remain logically specified; their implementation conformance gate remains open until the test is executed and runtime/cross-platform behavior is verified.


### Expanded GDScript fixtures — 2026-12-24

The GDScript test now contains 20 assertions, including malformed hexadecimal rejection, all-zero state rejection, independent subsystem stream derivation/draw isolation, duplicate stable-ID rejection in weighted choice, and explicit invalid-chunk-dimension handling. The committed test remains NOT RUN.
