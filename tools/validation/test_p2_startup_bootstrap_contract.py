"""Source-contract guards for the P2 main-scene startup handshake."""
from pathlib import Path
import unittest


ROOT = Path(__file__).resolve().parents[2]


class P2StartupBootstrapContractTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.bootstrap = (ROOT / "scripts/p2_startup_bootstrap.gd").read_text(encoding="utf-8")
        cls.player = (ROOT / "scripts/player_controller.gd").read_text(encoding="utf-8")
        cls.clock = (ROOT / "scripts/simulation_clock.gd").read_text(encoding="utf-8")
        cls.coordinator = (ROOT / "scripts/world_session_coordinator.gd").read_text(encoding="utf-8")

    def test_distant_events_are_dispatched_from_authoritative_step_signal(self):
        self.assertIn(
            "SimulationClock.step_advanced.connect(_on_simulation_step_advanced)",
            self.bootstrap,
        )
        handler_start = self.bootstrap.index("func _on_simulation_step_advanced")
        handler_end = self.bootstrap.find("\n\nfunc ", handler_start + 1)
        handler = self.bootstrap[handler_start:handler_end if handler_end >= 0 else None]
        self.assertIn(
            "WorldSessionCoordinator.process_distant_world_events_for_current_step(",
            handler,
        )
        self.assertIn("if chunk_runtime == null or not WorldSessionCoordinator.is_world_runtime_ready():", handler)
        frame_start = self.bootstrap.index("func _process")
        frame_end = self.bootstrap.find("\n\nfunc ", frame_start + 1)
        frame_process = self.bootstrap[frame_start:frame_end if frame_end >= 0 else None]
        self.assertNotIn(
            "WorldSessionCoordinator.process_distant_world_events(",
            frame_process,
        )

    def test_renderer_time_updates_are_not_blocked_by_chunk_runtime(self):
        frame_start = self.bootstrap.index("func _process")
        frame_end = self.bootstrap.find("\n\nfunc ", frame_start + 1)
        frame_process = self.bootstrap[frame_start:frame_end if frame_end >= 0 else None]
        self.assertIn("P2WorldTimePresentationController.apply_current", frame_process)
        self.assertNotIn("if chunk_runtime == null:\n\t\treturn", frame_process)

    def test_chunk_streaming_respects_world_lifecycle_barrier(self):
        frame_start = self.bootstrap.index("func _process")
        frame_end = self.bootstrap.find("\n\nfunc ", frame_start + 1)
        frame_process = self.bootstrap[frame_start:frame_end if frame_end >= 0 else None]
        self.assertIn("chunk_runtime != null and WorldSessionCoordinator.is_active()", frame_process)

    def test_player_waits_for_successful_chunk_runtime_initialization(self):
        self.assertNotIn("var world_runtime_ready", self.bootstrap)
        self.assertIn("func is_world_runtime_ready() -> bool:", self.bootstrap)
        self.assertIn("WorldSessionCoordinator.set_world_runtime_ready(bool(initial_stream.get(\"ok\", false)))", self.bootstrap)
        physics_start = self.player.index("func _physics_process")
        physics_end = self.player.find("\n\nfunc ", physics_start + 1)
        physics = self.player[physics_start:physics_end if physics_end >= 0 else None]
        self.assertIn('startup_bootstrap.call("is_world_runtime_ready")', physics)

    def test_authoritative_clock_waits_for_runtime_readiness(self):
        process_start = self.clock.index("func _process")
        process_end = self.clock.find("\n\nfunc ", process_start + 1)
        clock_process = self.clock[process_start:process_end if process_end >= 0 else None]
        self.assertIn("not WorldSessionCoordinator.is_world_runtime_ready()", clock_process)
        self.assertIn("func set_world_runtime_ready(ready: bool) -> bool:", self.coordinator)
        self.assertIn("func is_world_runtime_ready() -> bool:\n\treturn _world_runtime_ready", self.coordinator)
        self.assertIn('"runtime_ready": _world_runtime_ready', self.coordinator)
        self.assertIn('_world_runtime_ready = bool(checkpoint["runtime_ready"])', self.coordinator)

    def test_bootstrap_does_not_initialize_runtime_before_player_restore(self):
        ready_start = self.bootstrap.index("func _ready")
        ready_end = self.bootstrap.find("\n\nfunc ", ready_start + 1)
        ready = self.bootstrap[ready_start:ready_end if ready_end >= 0 else None]
        self.assertNotIn("_initialize_world_runtime()", ready)
        self.assertIn("PlayerController notifies this bootstrap after SaveManager restore returns.", ready)
        self.assertIn("SaveManager.SAVE_PATH", ready)
        self.assertIn("SaveManager.BACKUP_PATH", ready)
        self.assertIn("SaveManager.TEMP_PATH", ready)

    def test_player_notifies_bootstrap_after_restore_returns(self):
        load_index = self.player.index("SaveManager.load_game(self)")
        notify_index = self.player.index('startup_bootstrap.call("on_player_restore_finished")')
        self.assertGreater(notify_index, load_index)
        self.assertIn("func on_player_restore_finished() -> void:", self.bootstrap)
        self.assertIn("if chunk_runtime != null:", self.bootstrap)

    def test_coordinator_is_the_single_readiness_owner_and_lifecycle_is_read_only(self):
        self.assertNotIn("var world_runtime_ready", self.bootstrap)
        self.assertIn("WorldSessionCoordinator.is_world_runtime_ready()", self.bootstrap)
        self.assertIn("var _world_runtime_ready: bool", self.coordinator)
        self.assertIn("var _lifecycle: Lifecycle = Lifecycle.ACTIVE", self.coordinator)
        self.assertIn(
            "var lifecycle: Lifecycle:\\n\\tget:\\n\\t\\treturn _lifecycle",
            self.coordinator,
        )
        self.assertNotIn("lifecycle = Lifecycle.", self.coordinator)
        self.assertIn("_lifecycle = Lifecycle.QUIESCING", self.coordinator)
        self.assertIn("_lifecycle = Lifecycle.ACTIVE", self.coordinator)


if __name__ == "__main__":
    unittest.main(verbosity=2)
