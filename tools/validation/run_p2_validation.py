#!/usr/bin/env python3
"""Run the complete standard-library P2 validation suite."""
from pathlib import Path
import subprocess
import sys
import unittest


def main() -> int:
    validation_dir = Path(__file__).resolve().parent
    root = validation_dir.parents[1]
    suite = unittest.defaultTestLoader.discover(
        start_dir=str(validation_dir),
        pattern="test_*.py",
        top_level_dir=str(validation_dir),
    )
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    if not result.wasSuccessful():
        return 1
    rng_verifier = subprocess.run(
        [sys.executable, str(validation_dir / "verify_p2_rng_vectors.py")],
        cwd=root,
        check=False,
    )
    return 0 if rng_verifier.returncode == 0 else 1


if __name__ == "__main__":
    sys.exit(main())
