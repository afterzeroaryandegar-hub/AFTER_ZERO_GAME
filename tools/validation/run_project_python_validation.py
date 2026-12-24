#!/usr/bin/env python3
"""Run all standard-library source/data validation for P0, P1, Persistence and P2.

This is a pre-Godot gate only. It does not parse or execute GDScript and does
not certify Godot runtime, renderer, export, or performance behavior.
"""
from pathlib import Path
import subprocess
import sys
import unittest


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    validation_dir = Path(__file__).resolve().parent
    print("=== AFTER ZERO full Python pre-Godot validation ===", flush=True)
    suite = unittest.defaultTestLoader.discover(
        start_dir=str(validation_dir),
        pattern="test_*.py",
        top_level_dir=str(validation_dir),
    )
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    if not result.wasSuccessful():
        print("FAIL: Python source/data contract suite.", file=sys.stderr)
        return 1
    rng = subprocess.run(
        [sys.executable, str(validation_dir / "verify_p2_rng_vectors.py")],
        cwd=root,
        check=False,
    )
    if rng.returncode != 0:
        print("FAIL: P2 RNG golden-vector verification.", file=sys.stderr)
        return 1
    print("PASS: all discovered Python validation tests and P2 RNG vectors.", flush=True)
    print("LIMIT: Godot parser/runtime, GDScript parity, Windows export and performance remain unverified.", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
