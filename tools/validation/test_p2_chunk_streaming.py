import unittest

from p2_chunk_streaming import plan_streaming
from p2_chunk_world import ChunkKey


class P2ChunkStreamingTests(unittest.TestCase):
    def test_asymmetric_hysteresis_and_deterministic_load_priority(self):
        candidates = [ChunkKey(1, 0), ChunkKey(-1, 0), ChunkKey(0, 1), ChunkKey(0, 0)]
        plan = plan_streaming((0.0, 0.0), (1.0, 0.0), 10.0, 10.0, 20.0, 30.0,
                              candidates, [], [ChunkKey(0, 1)], [], 2, 2)
        self.assertTrue(plan["ok"])
        self.assertEqual(plan["load_now"][0], ChunkKey(0, 0))
        self.assertEqual(plan["load_now"][1], ChunkKey(1, 0))
        self.assertEqual(plan["load_deferred"], [ChunkKey(0, 1), ChunkKey(-1, 0)])

    def test_explicit_safety_priority_precedes_movement_direction(self):
        plan = plan_streaming((0.0, 0.0), (1.0, 0.0), 10.0, 10.0, 20.0, 30.0,
                              [ChunkKey(1, 0), ChunkKey(0, 1)], [], [],
                              [ChunkKey(0, 1)], 2, 2)
        self.assertEqual(plan["load_now"][0], ChunkKey(0, 1))

    def test_route_relevance_breaks_equal_direction_priority_before_distance(self):
        plan = plan_streaming((0.0, 0.0), (1.0, 1.0), 10.0, 10.0, 35.0, 45.0,
                              [ChunkKey(1, 1), ChunkKey(2, 2)], [],
                              [ChunkKey(2, 2)], [], 2, 2)
        self.assertEqual(plan["load_now"], [ChunkKey(2, 2), ChunkKey(1, 1)])

    def test_unload_safety_gates_and_release_hysteresis(self):
        active = [
            {"chunk_key": ChunkKey(4, 0), "dirty": True},
            {"chunk_key": ChunkKey(5, 0), "authoritative_ownership": True},
            {"chunk_key": ChunkKey(6, 0), "save_in_flight": True},
            {"chunk_key": ChunkKey(7, 0), "capture_in_flight": True},
            {"chunk_key": ChunkKey(8, 0), "lifecycle_token_valid": False},
            {"chunk_key": ChunkKey(1, 0)},
            {"chunk_key": ChunkKey(9, 0)},
            {"chunk_key": ChunkKey(10, 0)},
        ]
        plan = plan_streaming((0.0, 0.0), (0.0, 0.0), 10.0, 10.0, 15.0, 25.0,
                              [], active, [], [], 0, 2)
        self.assertEqual(len(plan["unload_blocked"]), 5)
        self.assertEqual(plan["retained"], [ChunkKey(1, 0)])
        self.assertEqual(plan["unload_now"], [ChunkKey(10, 0), ChunkKey(9, 0)])
        self.assertEqual(len(plan["unload_deferred"]), 0)

    def test_malformed_candidate_route_and_safety_keys_fail_closed(self):
        args = ((0.0, 0.0), (0.0, 0.0), 10.0, 10.0, 20.0, 30.0)
        with self.assertRaisesRegex(ValueError, "INVALID_CANDIDATE_CHUNK_KEY"):
            plan_streaming(*args, [{"x": 0, "z": 0}], [], [], [], 1, 1)
        with self.assertRaisesRegex(ValueError, "INVALID_ROUTE_RELEVANCE_CHUNK_KEY"):
            plan_streaming(*args, [], [], [ {"x": 0, "z": 0} ], [], 1, 1)
        with self.assertRaisesRegex(ValueError, "INVALID_SAFETY_PRIORITY_CHUNK_KEY"):
            plan_streaming(*args, [], [], [], [ {"x": 0, "z": 0} ], 1, 1)

    def test_invalid_hysteresis_and_duplicate_keys_fail_closed(self):
        with self.assertRaises(ValueError):
            plan_streaming((0.0, 0.0), (0.0, 0.0), 10.0, 10.0, 20.0, 20.0,
                           [], [], [], [], 1, 1)
        with self.assertRaises(ValueError):
            plan_streaming((0.0, 0.0), (0.0, 0.0), 10.0, 10.0, 20.0, 30.0,
                           [ChunkKey(0, 0), ChunkKey(0, 0)], [], [], [], 1, 1)


if __name__ == "__main__":
    unittest.main(verbosity=2)
