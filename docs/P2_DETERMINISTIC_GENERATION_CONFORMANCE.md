# AFTER ZERO — Deterministic Generation Conformance Contract

**Status:** P2-A technical conformance proposal; not implemented or runtime-validated  
**Date:** 2026-12-23  
**Authority:** P2 City World Contract, P2 Architecture Design, P2 World Data Contract, P2 Version Compatibility Policy and Decision/Benchmark Register.

## 1. Purpose

This contract defines what deterministic world generation must mean independently of the final PRNG, seed width, chunk dimensions, serialization format, or Godot implementation details. It narrows DB-01/DB-02 without selecting their unresolved algorithms.

For a fixed tuple of world seed, generator version, content-catalog version and stable world inputs, the canonical generated data must be identical regardless of chunk request order, worker scheduling, frame timing, scene-tree state, dictionary iteration order, or machine-local process state.

Determinism is a correctness and save-compatibility invariant, not merely a visual similarity target.

## 2. Canonical input and stream derivation

Every generation stream must be derived from an explicitly versioned canonical input tuple containing, at minimum:

- world seed in a future fixed-width, explicitly signed or unsigned representation;
- generator version;
- content-catalog version when catalog semantics affect output;
- stable subsystem/stream identifier;
- integer chunk coordinate where the stream is chunk-scoped;
- stable region/feature key where the stream is narrower than a chunk.

The tuple must have a documented byte encoding: field order, integer width, signedness, byte order, string encoding, length-prefixing and domain-separation rules. Concatenating ambiguous strings or relying on platform-native integer layout is prohibited.

The exact PRNG and seed width remain DB-01/DB-02 decisions. Their selection requires golden vectors and cross-platform tests. Engine-global RNG state, implicit random calls, time-based seeds and shared mutable streams are prohibited for authoritative world generation.

## 3. Stream isolation and consumption

- Each subsystem and stable generation scope receives an independently derived stream.
- Adding or removing a draw in one subsystem must not perturb unrelated subsystem output.
- A stream's consumption order must be explicit and local to its stable scope.
- Thread scheduling, chunk load order, retries, cancellation and repeated generation must not consume or advance another scope's stream.
- Diagnostic counters, logging, retries and profiling must never affect random consumption.
- Event randomness must be derived from stable event identity plus a versioned event stream, not frame count, dispatch attempt count or load order.

A PRNG algorithm change or a change to stream derivation/consumption semantics requires an explicit generator-version compatibility decision. It must not be hidden as a harmless implementation refactor.

## 4. Canonical data, ordering and numeric rules

Authoritative generated records must not depend on unspecified container iteration order. Before hashing, serialization, conflict resolution or scene creation, collections must be ordered by documented stable keys (for example stable feature ID, then record type where needed).

- Stable IDs must be derived from canonical stable inputs, never Node paths, instance IDs, memory addresses, frame counters or runtime allocation order.
- Authoritative topology, grid coordinates, ownership keys and discrete placement choices should use integer or otherwise explicitly canonical representations.
- Floating-point values must not decide identity, stream derivation, topology, ownership or tie-breaking. If floats are required for presentation transforms, their canonical source values and quantization/rounding rules must be specified and tested.
- Hash inputs must use canonical serialized bytes and a specified digest algorithm; language/runtime hash helpers with unspecified cross-version stability are not acceptable as persistent compatibility hashes.
- Ties must have deterministic secondary ordering; relying on sort stability without an explicit tie-break key is prohibited.
- Missing catalog entries, duplicate stable IDs, invalid coordinates and non-finite numeric values must fail validation rather than be silently substituted.

This contract does not mandate a specific fixed-point scale, quantization precision, digest algorithm or numeric range; those require measured and versioned decisions before implementation.

## 5. Macro/chunk independence and seam determinism

- The macro model is generated once per world identity/version and has a canonical representation and hash.
- A chunk's authoritative base descriptor is a pure function of the validated macro model and its canonical stream inputs.
- Requesting chunks A, B, C or C, A, B must produce the same per-chunk hashes and the same combined canonical result.
- Generating a chunk on the main thread or a worker must produce byte-equivalent canonical data.
- Neighboring chunk seam contracts must be derived from shared stable macro/topology data or mutually verifiable edge descriptors; they must not depend on which neighbor loaded first.
- Cancellation and retry must not leave partially committed authoritative output.

## 6. Versioning and persistence

The following changes require explicit compatibility review and normally a generator-version change if they can alter authoritative output:

- PRNG algorithm or canonical seed encoding;
- stream-key composition, domain separation or stream-consumption semantics;
- stable ID derivation;
- ordering/tie-break rules;
- topology, placement or numeric quantization rules;
- content-catalog semantics that affect placement or gameplay.

A game build change alone does not change generator identity. A world loaded under an exact supported generator must reproduce its canonical hashes. If exact reproduction cannot be provided, the version compatibility policy applies: load from a complete approved canonical snapshot or fail closed; never silently regenerate a different city.

## 7. Required conformance fixtures

- **DG-001:** Canonical seed/input tuple encodes to golden byte vectors on every supported platform.
- **DG-002:** Selected PRNG produces approved golden output vectors for fixed seed/stream inputs.
- **DG-003:** Same input tuple produces identical stream initialization and output after process restart.
- **DG-004:** Independent subsystem streams remain unchanged when another subsystem consumes additional random draws.
- **DG-005:** Chunk request permutations produce identical per-chunk descriptor hashes.
- **DG-006:** Main-thread and worker execution produce byte-equivalent canonical descriptors.
- **DG-007:** Cancellation/retry does not alter output or leak partial authoritative records.
- **DG-008:** Stable IDs remain identical across scene-tree order, node allocation order and load order.
- **DG-009:** Canonical sorting and tie-break fixtures produce identical serialized bytes and hashes.
- **DG-010:** Neighbor seam descriptors match regardless of activation order.
- **DG-011:** Unsupported generator/stream semantics fail closed or use an explicitly approved compatibility path.
- **DG-012:** Non-finite values, duplicate IDs, invalid coordinates and missing required catalog IDs are rejected.
- **DG-013:** Repeated generation and save/load/reconstruction preserve macro and chunk golden hashes.
- **DG-014:** Instrumentation, logging and benchmark counters do not affect authoritative output.

These are future automated fixtures. They have not been implemented or executed.

## 8. Decisions intentionally left open

- DB-01: seed width, signedness and canonical numeric range.
- DB-02: PRNG algorithm and exact stream derivation function.
- Hash/digest algorithm and canonical binary encoding details.
- Numeric fixed-point/quantization policy and supported coordinate range.
- Supported platform matrix and required cross-platform bitwise guarantee.
- Generator-version retention and snapshot fallback policy.

No algorithm, seed width, numeric precision or performance result is approved by this document.

## 9. P2-A disposition

This contract closes the semantic definition of determinism and its conformance obligations, but does not close DB-01/DB-02 or P2-A by itself. Godot 4.8 runtime, cross-platform execution and benchmark evidence remain NOT RUN until the required environment is available.
