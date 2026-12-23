"""Source-level guard for coordinator-owned GDScript signal dispatch."""

from pathlib import Path
import tempfile
import unittest

from check_signal_dispatch import find_direct_signal_emissions


class SignalDispatchAuditTests(unittest.TestCase):
    def test_direct_emit_method_is_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            scripts = root / "scripts"
            scripts.mkdir()
            (scripts / "bad.gd").write_text("health_changed.emit(100)\n", encoding="utf-8")
            self.assertEqual(len(find_direct_signal_emissions(root)), 1)

    def test_direct_emit_signal_call_is_rejected(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            scripts = root / "scripts"
            scripts.mkdir()
            (scripts / "bad.gd").write_text('emit_signal("health_changed", 100)\n', encoding="utf-8")
            self.assertEqual(len(find_direct_signal_emissions(root)), 1)

    def test_coordinator_callable_dispatch_is_allowed(self):
        with tempfile.TemporaryDirectory() as temporary:
            root = Path(temporary)
            scripts = root / "scripts"
            scripts.mkdir()
            (scripts / "coordinator.gd").write_text(
                'Callable(source, "emit_signal").callv(args)\n',
                encoding="utf-8",
            )
            self.assertEqual(find_direct_signal_emissions(root), [])

    def test_current_project_has_no_direct_emissions(self):
        project_root = Path(__file__).resolve().parents[2]
        self.assertEqual(find_direct_signal_emissions(project_root), [])


if __name__ == "__main__":
    unittest.main()
