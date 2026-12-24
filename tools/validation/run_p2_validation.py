#!/usr/bin/env python3
"""Run the complete standard-library P2 validation suite."""
from pathlib import Path
import sys
import unittest


def main() -> int:
    validation_dir = Path(__file__).resolve().parent
    suite = unittest.defaultTestLoader.discover(
        start_dir=str(validation_dir),
        pattern="test_*.py",
        top_level_dir=str(validation_dir),
    )
    result = unittest.TextTestRunner(verbosity=2).run(suite)
    return 0 if result.wasSuccessful() else 1


if __name__ == "__main__":
    sys.exit(main())
