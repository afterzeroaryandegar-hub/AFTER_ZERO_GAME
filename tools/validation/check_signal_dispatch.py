#!/usr/bin/env python3
"""Reject direct GDScript signal emission outside WorldSessionCoordinator."""

from __future__ import annotations

import re
import sys
from pathlib import Path

DIRECT_EMISSION = re.compile(r"(?:\.emit\s*\(|\bemit_signal\s*\()")


def find_direct_signal_emissions(root: Path) -> list[tuple[Path, int, str]]:
    scripts_root = root / "scripts"
    findings: list[tuple[Path, int, str]] = []
    if not scripts_root.exists():
        return findings
    for path in sorted(scripts_root.rglob("*.gd")):
        for line_number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if DIRECT_EMISSION.search(line):
                findings.append((path, line_number, line.strip()))
    return findings


def main() -> int:
    project_root = Path(__file__).resolve().parents[2]
    findings = find_direct_signal_emissions(project_root)
    if findings:
        for path, line_number, source in findings:
            print(f"{path}:{line_number}: direct signal emission: {source}")
        return 1
    print("Signal dispatch audit: no direct GDScript signal emissions found.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
