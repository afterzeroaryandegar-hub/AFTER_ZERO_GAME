#!/usr/bin/env python3
"""Run the combined P1/P2 Godot SceneTree acceptance fixtures with Godot 4.8."""
from pathlib import Path
import os
import shutil
import subprocess
import sys


# Each fixture runs in its own Godot process so autoload and scene mutations
# cannot leak between suites. smoke_test.gd preserves and restores existing
# primary/backup save artifacts before it exercises persistence.
TESTS = (
    ("tests/smoke_test.gd", "P2SmokeTestLoop"),
    ("tests/p1_foundation_test.gd", "P1FoundationTestLoop"),
    ("tests/p2_seed_rng_test.gd", "P2SeedRngTestLoop"),
    ("tests/p2_macro_world_test.gd", "P2MacroWorldTestLoop"),
    ("tests/p2_chunk_world_test.gd", "P2ChunkWorldTestLoop"),
    ("tests/p2_world_event_queue_test.gd", "P2WorldEventQueueTestLoop"),
    ("tests/p2_world_time_presentation_test.gd", "P2WorldTimePresentationTestLoop"),
    ("tests/p2_save_integrity_test.gd", "P2SaveIntegrityTestLoop"),
)


def main() -> int:
    root = Path(__file__).resolve().parents[2]
    executable = os.environ.get("GODOT_BIN") or shutil.which("godot") or shutil.which("godot4")
    if not executable:
        print("ERROR: Set GODOT_BIN or place Godot 4.8 on PATH.", file=sys.stderr)
        return 2
    version = subprocess.run(
        [executable, "--version"], cwd=root, text=True, capture_output=True, check=False
    )
    version_text = (version.stdout + version.stderr).strip()
    if version.returncode != 0 or not version_text.startswith("4.8"):
        print(f"ERROR: Godot 4.8 required; found {version_text or 'unknown version'}.", file=sys.stderr)
        return 2
    import_result = subprocess.run(
        [executable, "--headless", "--editor", "--path", str(root), "--import"],
        cwd=root,
        text=True,
        capture_output=True,
        check=False,
    )
    import_output = (import_result.stdout + import_result.stderr).strip()
    print(f"=== Godot 4.8 project import (exit {import_result.returncode}) ===")
    if import_output:
        print(import_output)
    if import_result.returncode != 0:
        print("FAIL: Godot project import/parser stage.", file=sys.stderr)
        return 1
    requested_test = os.environ.get("GODOT_TEST_FILTER", "").strip()
    selected_tests = tuple(
        item for item in TESTS
        if not requested_test or requested_test in item[0]
    )
    if not selected_tests:
        print(f"ERROR: GODOT_TEST_FILTER matched no fixture: {requested_test}", file=sys.stderr)
        return 2
    failures = []
    for relative_path, main_loop_class in selected_tests:
        test_path = root / relative_path
        if not test_path.is_file():
            failures.append((relative_path, "MISSING_TEST_FILE"))
            continue
        try:
            result = subprocess.run(
                [executable, "--headless", "--path", str(root), "--main-loop", main_loop_class],
                cwd=root,
                text=True,
                capture_output=True,
                check=False,
                timeout=180,
            )
        except subprocess.TimeoutExpired as exc:
            stdout = exc.stdout.decode("utf-8", errors="replace") if isinstance(exc.stdout, bytes) else (exc.stdout or "")
            stderr = exc.stderr.decode("utf-8", errors="replace") if isinstance(exc.stderr, bytes) else (exc.stderr or "")
            print(f"=== {relative_path} via --main-loop {main_loop_class} (TIMEOUT after 180s) ===")
            if stdout:
                print(stdout)
            if stderr:
                print(stderr)
            failures.append((relative_path, "TIMEOUT_180S"))
            continue
        output = (result.stdout + result.stderr).strip()
        print(f"=== {relative_path} via --main-loop {main_loop_class} (exit {result.returncode}) ===")
        if output:
            print(output)
        has_script_error = "SCRIPT ERROR:" in output or "\nERROR:" in output
        if result.returncode != 0 or has_script_error:
            reason = f"EXIT_{result.returncode}" if result.returncode != 0 else "GODOT_SCRIPT_ERROR"
            failures.append((relative_path, reason))
    if failures:
        for path, reason in failures:
            print(f"FAIL: {path}: {reason}", file=sys.stderr)
        return 1
    print(f"PASS: {len(selected_tests)} selected P1/P2 Godot SceneTree fixtures.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
