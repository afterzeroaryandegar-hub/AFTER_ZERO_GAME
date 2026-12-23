#!/usr/bin/env python3
"""Independent stdlib verifier for the P2 seed/stream/xoshiro128** golden vector.

This validates the canonical byte encoding and reference PRNG contract only.
It does not execute or certify the Godot/GDScript implementation.
"""
from __future__ import annotations

import hashlib
import struct
import sys

MASK32 = 0xFFFFFFFF
EXPECTED_DIGEST = "c98ab19b114a027cb7a4f265d85945b0a276c17b8a132a0a3a28a49ee0a2e983"
EXPECTED_STATE = (0xC98AB19B, 0x114A027C, 0xB7A4F265, 0xD85945B0)
EXPECTED_OUTPUTS = (
    0x0137E783,
    0x4FC1EDC6,
    0x6691CA3E,
    0x3704BC35,
    0x32CCD8B3,
    0x93C3704F,
    0xEDE1B608,
    0x011B2E41,
)


def encode_field(value: bytes) -> bytes:
    return struct.pack(">I", len(value)) + value


def canonical_stream_digest() -> bytes:
    seed = bytes.fromhex("00000000000000000000000000000001")
    fields = (
        b"AFTER_ZERO",
        b"P2_RNG_STREAM",
        struct.pack(">I", 1),
        seed,
        b"generator_v1",
        b"catalog_v1",
        b"district_macro",
        b"region_root",
    )
    return hashlib.sha256(b"".join(encode_field(field) for field in fields)).digest()


def rotl32(value: int, shift: int) -> int:
    value &= MASK32
    return ((value << shift) | (value >> (32 - shift))) & MASK32


def next_xoshiro128ss(state: tuple[int, int, int, int]) -> tuple[int, tuple[int, int, int, int]]:
    s0, s1, s2, s3 = state
    output = (rotl32((s1 * 5) & MASK32, 7) * 9) & MASK32
    t = (s1 << 9) & MASK32

    s2 ^= s0
    s3 ^= s1
    s1 ^= s2
    s0 ^= s3
    s2 ^= t
    s3 = rotl32(s3, 11)

    next_state = (s0 & MASK32, s1 & MASK32, s2 & MASK32, s3 & MASK32)
    return output, next_state


def verify() -> None:
    digest = canonical_stream_digest()
    if digest.hex() != EXPECTED_DIGEST:
        raise AssertionError(f"SHA-256 mismatch: {digest.hex()}")

    state = struct.unpack(">4I", digest[:16])
    if state != EXPECTED_STATE:
        raise AssertionError(f"Initial state mismatch: {state!r}")

    outputs = []
    for _ in EXPECTED_OUTPUTS:
        value, state = next_xoshiro128ss(state)
        outputs.append(value)

    if tuple(outputs) != EXPECTED_OUTPUTS:
        raise AssertionError(
            "xoshiro128** mismatch: "
            + " ".join(f"{value:08X}" for value in outputs)
        )

    # Mathematical floor is required; truncation toward zero is incorrect.
    cases = {
        (-0.01, 10.0): -1,
        (-10.0, 10.0): -1,
        (-10.01, 10.0): -2,
        (0.0, 10.0): 0,
        (10.0, 10.0): 1,
    }
    for (position, size), expected in cases.items():
        actual = position // size
        if actual != expected:
            raise AssertionError(
                f"Negative/edge coordinate mapping mismatch: {position=} {size=} {actual=} {expected=}"
            )

    print("P2 RNG golden vector: PASS")
    print(f"SHA-256: {digest.hex()}")
    print("xoshiro128** first 8 outputs: " + " ".join(f"{v:08X}" for v in outputs))
    print("Coordinate floor boundary fixtures: PASS")
    print("Scope: independent Python reference only; Godot/GDScript parity is NOT certified.")


if __name__ == "__main__":
    try:
        verify()
    except Exception as exc:  # noqa: BLE001 - command-line validator must return nonzero.
        print(f"FAIL: {exc}", file=sys.stderr)
        raise SystemExit(1)
