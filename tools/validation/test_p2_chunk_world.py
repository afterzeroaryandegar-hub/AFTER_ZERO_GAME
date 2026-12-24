import copy
import unittest

from p2_chunk_benchmark import split_segment_geometry
from p2_chunk_world import (
    ChunkKey,
    ChunkLifecycleCoordinator,
    ChunkValidationError,
    WorldPersistenceStore,
    apply_chunk_delta,
    build_entity_spatial_index,
    chunk_bounds,
    chunk_key_for_position,
    commit_chunk_delta,
    empty_chunk_delta,
    generate_chunk_descriptor,
    move_entity_transaction,
    seal_chunk_delta,
    validate_chunk_delta,
)
from p2_macro_world import generate_macro_world

SEED = "00000000000000000000000000000001"


class ChunkWorldFixtures(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.macro = generate_macro_world("fixture-world", SEED)

    def test_signed_chunk_coordinates_use_floor(self):
        self.assertEqual(chunk_key_for_position(-0.1, 0, 10, 10), ChunkKey(-1, 0))
        self.assertEqual(chunk_key_for_position(-10, 10, 10, 10), ChunkKey(-1, 1))
        self.assertEqual(chunk_key_for_position(10, -10, 10, 10), ChunkKey(1, -1))

    def test_invalid_chunk_dimensions_fail_closed(self):
        with self.assertRaises(ChunkValidationError):
            chunk_key_for_position(0, 0, 0, 10)
        with self.assertRaises(ChunkValidationError):
            chunk_bounds(ChunkKey(0, 0), 10, float("nan"))

    def test_chunk_bounds_are_half_open_by_contract(self):
        self.assertEqual(chunk_bounds(ChunkKey(-1, 2), 10, 5), (-10, 10, 0, 15))

    def test_descriptor_is_deterministic(self):
        key = ChunkKey(0, 0)
        a = generate_chunk_descriptor(self.macro, key, 4, 4)
        b = generate_chunk_descriptor(self.macro, key, 4, 4)
        self.assertEqual(a, b)
        self.assertEqual(a["descriptor_hash"], b["descriptor_hash"])

    def test_descriptor_request_order_does_not_change_hash(self):
        keys = [ChunkKey(0, 0), ChunkKey(-1, 0), ChunkKey(1, 0), ChunkKey(0, -1)]
        forward = {key: generate_chunk_descriptor(self.macro, key, 4, 4) for key in keys}
        reverse = {key: generate_chunk_descriptor(self.macro, key, 4, 4) for key in reversed(keys)}
        self.assertEqual({k: v["descriptor_hash"] for k, v in forward.items()},
                         {k: v["descriptor_hash"] for k, v in reverse.items()})

    def test_landmark_descriptor_has_exactly_one_half_open_owner(self):
        landmark = {"landmark_id": "landmark_municipal_hall", "district_id": "district_commercial",
                    "archetype_id": "building.municipal_hall", "x": 8.0, "z": 1.5}
        macro = generate_macro_world("landmark-world", SEED, landmarks=(landmark,))
        owner = generate_chunk_descriptor(macro, ChunkKey(2, 0), 4, 4)
        neighbor = generate_chunk_descriptor(macro, ChunkKey(1, 0), 4, 4)
        self.assertEqual(owner["landmark_descriptors"], [{
            "landmark_id": "landmark_municipal_hall",
            "district_id": "district_commercial",
            "archetype_id": "building.municipal_hall",
            "position": [8.0, 1.5],
        }])
        self.assertEqual(neighbor["landmark_descriptors"], [])
        self.assertTrue(owner["feature_descriptors"])
        self.assertEqual(owner["descriptor_hash"], generate_chunk_descriptor(macro, ChunkKey(2, 0), 4, 4)["descriptor_hash"])

    def test_descriptor_features_have_unique_stable_ids(self):
        descriptor = generate_chunk_descriptor(self.macro, ChunkKey(0, 0), 4, 4)
        ids = [item["feature_id"] for item in descriptor["feature_descriptors"]]
        self.assertEqual(ids, sorted(set(ids)))

    def test_descriptor_tampering_is_rejected(self):
        descriptor = generate_chunk_descriptor(self.macro, ChunkKey(0, 0), 4, 4)
        descriptor["generator_version"] = "tampered"
        from p2_chunk_world import validate_chunk_descriptor
        with self.assertRaises(ChunkValidationError):
            validate_chunk_descriptor(descriptor)

    def test_seam_connectors_are_unique_and_stable(self):
        descriptor = generate_chunk_descriptor(self.macro, ChunkKey(0, 0), 4, 4)
        ids = [item["connector_id"] for item in descriptor["seam_connectors"]]
        self.assertEqual(ids, sorted(set(ids)))

    def test_seam_connector_ids_match_across_neighboring_chunks(self):
        left = generate_chunk_descriptor(self.macro, ChunkKey(-1, 0), 4, 4)
        right = generate_chunk_descriptor(self.macro, ChunkKey(0, 0), 4, 4)
        left_ids = {item["connector_id"] for item in left["seam_connectors"]}
        right_ids = {item["connector_id"] for item in right["seam_connectors"]}
        self.assertTrue(left_ids.intersection(right_ids))

    def test_empty_delta_is_valid_and_sealed(self):
        delta = empty_chunk_delta(ChunkKey(0, 0))
        validate_chunk_delta(delta)
        self.assertEqual(delta["revision"], 0)

    def test_delta_records_are_canonicalized(self):
        delta = empty_chunk_delta(ChunkKey(0, 0))
        delta.update({
            "mutations": [
                {"mutation_id": "z", "mutation_type_id": "container", "state_schema_version": 1, "payload": {"opened": True}},
                {"mutation_id": "a", "mutation_type_id": "pickup", "state_schema_version": 1, "payload": {"collected": True}},
            ],
            "tombstones": ["z_entity", "a_entity"],
        })
        sealed = seal_chunk_delta(delta)
        self.assertEqual([x["mutation_id"] for x in sealed["mutations"]], ["a", "z"])
        self.assertEqual(sealed["tombstones"], ["a_entity", "z_entity"])

    def test_duplicate_mutation_ids_rejected(self):
        delta = empty_chunk_delta(ChunkKey(0, 0))
        delta["mutations"] = [
            {"mutation_id": "dup", "mutation_type_id": "container", "state_schema_version": 1, "payload": {}},
            {"mutation_id": "dup", "mutation_type_id": "container", "state_schema_version": 1, "payload": {}},
        ]
        with self.assertRaises(ChunkValidationError):
            seal_chunk_delta(delta)

    def test_unknown_mutation_schema_rejected(self):
        delta = empty_chunk_delta(ChunkKey(0, 0))
        delta["mutations"] = [
            {"mutation_id": "bad", "mutation_type_id": "container", "state_schema_version": 0, "payload": {}}
        ]
        with self.assertRaises(ChunkValidationError):
            seal_chunk_delta(delta)

    def test_delta_integrity_detects_payload_mutation(self):
        delta = empty_chunk_delta(ChunkKey(0, 0))
        tampered = copy.deepcopy(delta)
        tampered["revision"] = 1
        with self.assertRaises(ChunkValidationError):
            validate_chunk_delta(tampered)

    def test_delta_commit_uses_compare_and_swap_revision(self):
        current = empty_chunk_delta(ChunkKey(0, 0))
        candidate = copy.deepcopy(current)
        candidate["revision"] = 1
        candidate["last_simulation_time_usec"] = 100
        candidate = seal_chunk_delta(candidate)
        committed = commit_chunk_delta(current, candidate, expected_revision=0)
        self.assertEqual(committed["revision"], 1)
        with self.assertRaises(ChunkValidationError):
            commit_chunk_delta(current, candidate, expected_revision=1)

    def test_delta_commit_rejects_time_regression(self):
        current = empty_chunk_delta(ChunkKey(0, 0))
        current["last_simulation_time_usec"] = 200
        current = seal_chunk_delta(current)
        candidate = copy.deepcopy(current)
        candidate["revision"] = 1
        candidate["last_simulation_time_usec"] = 100
        candidate = seal_chunk_delta(candidate)
        with self.assertRaises(ChunkValidationError):
            commit_chunk_delta(current, candidate, expected_revision=0)

    def test_delta_applies_without_mutating_generated_base(self):
        descriptor = generate_chunk_descriptor(self.macro, ChunkKey(0, 0), 4, 4)
        delta = empty_chunk_delta(ChunkKey(0, 0))
        delta["mutations"] = [
            {"mutation_id": "container_01", "mutation_type_id": "container", "state_schema_version": 1, "payload": {"opened": True}}
        ]
        delta = seal_chunk_delta(delta)
        effective = apply_chunk_delta(descriptor, delta)
        self.assertEqual(len(effective["generated_features"]), len(descriptor["feature_descriptors"]))
        self.assertEqual(descriptor["feature_descriptors"], effective["generated_features"])
        self.assertTrue(effective["mutations_by_id"]["container_01"]["payload"]["opened"])

    def test_delta_rejects_wrong_chunk_key(self):
        descriptor = generate_chunk_descriptor(self.macro, ChunkKey(0, 0), 4, 4)
        delta = empty_chunk_delta(ChunkKey(1, 0))
        with self.assertRaises(ChunkValidationError):
            apply_chunk_delta(descriptor, delta)

    def test_world_entity_registry_builds_derived_index(self):
        records = {
            "entity_a": {"world_id": "w", "entity_id": "entity_a", "entity_type_id": "zombie", "entity_schema_version": 1,
                         "state_revision": 0, "position": [-0.1, 0.0, 0.0]},
            "entity_b": {"world_id": "w", "entity_id": "entity_b", "entity_type_id": "vehicle", "entity_schema_version": 1,
                         "state_revision": 2, "position": [10.0, 0.0, 10.0]},
        }
        index = build_entity_spatial_index(records, "w", 10, 10)
        self.assertIn("-1,0", index)
        self.assertIn("1,1", index)
        self.assertEqual(index["-1,0"][0]["entity_id"], "entity_a")

    def test_cross_chunk_entity_move_is_atomic_and_revisioned(self):
        records = {
            "entity_a": {"world_id": "w", "entity_id": "entity_a", "entity_type_id": "zombie", "entity_schema_version": 1,
                         "state_revision": 4, "position": [-0.1, 0.0, 0.0]},
        }
        before = copy.deepcopy(records)
        result = move_entity_transaction(records, "w", "entity_a", 4, [10.1, 0.0, 0.0], 10, 10)
        self.assertEqual(records, before)
        self.assertEqual(result["records"]["entity_a"]["state_revision"], 5)
        self.assertEqual(result["records"]["entity_a"]["owner_chunk"], {"x": 1, "z": 0})
        self.assertNotIn("-1,0", result["spatial_index"])
        self.assertIn("1,0", result["spatial_index"])

    def test_stale_entity_revision_rejected_without_mutation(self):
        records = {
            "entity_a": {"world_id": "w", "entity_id": "entity_a", "entity_type_id": "zombie", "entity_schema_version": 1,
                         "state_revision": 4, "position": [0.0, 0.0, 0.0]},
        }
        before = copy.deepcopy(records)
        with self.assertRaises(ChunkValidationError):
            move_entity_transaction(records, "w", "entity_a", 3, [20.0, 0.0, 0.0], 10, 10)
        self.assertEqual(records, before)

    def test_duplicate_or_cross_world_entity_identity_rejected(self):
        records = {
            "entity_a": {"world_id": "other", "entity_id": "entity_a", "entity_type_id": "zombie", "entity_schema_version": 1,
                         "state_revision": 0, "position": [0.0, 0.0, 0.0]},
        }
        with self.assertRaises(ChunkValidationError):
            build_entity_spatial_index(records, "w", 10, 10)

    def test_lifecycle_load_requires_all_stages_in_order(self):
        coordinator = ChunkLifecycleCoordinator()
        key = ChunkKey(0, 0)
        token = coordinator.request_load(key)
        self.assertEqual(coordinator.state(key), "QUEUED")
        for stage in ("GENERATING_DATA", "VALIDATING_DATA", "INSTANTIATING", "APPLYING_PERSISTENT_DELTA", "ACTIVE"):
            self.assertTrue(coordinator.transition(key, token, stage))
        self.assertFalse(coordinator.transition(key, token, "UNLOADED"))

    def test_stale_request_token_cannot_publish(self):
        coordinator = ChunkLifecycleCoordinator()
        key = ChunkKey(0, 0)
        token = coordinator.request_load(key)
        self.assertTrue(coordinator.cancel_load(key, token))
        self.assertFalse(coordinator.transition(key, token, "GENERATING_DATA"))
        self.assertEqual(coordinator.state(key), "UNLOADED")

    def test_cancel_is_rejected_after_activation_or_during_save(self):
        coordinator = ChunkLifecycleCoordinator()
        key = ChunkKey(0, 0)
        token = coordinator.request_load(key)
        for stage in ("GENERATING_DATA", "VALIDATING_DATA", "INSTANTIATING", "APPLYING_PERSISTENT_DELTA", "ACTIVE"):
            coordinator.transition(key, token, stage)
        self.assertFalse(coordinator.cancel_load(key, token))
        for stage in ("QUIESCING", "CAPTURING_DELTA", "SAVING"):
            self.assertTrue(coordinator.transition(key, token, stage))
        self.assertFalse(coordinator.cancel_load(key, token))
        self.assertTrue(coordinator.transition(key, token, "UNLOADED"))


    def test_dirty_chunk_cannot_unload_or_snapshot_before_delta_commit(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        key = ChunkKey(0, 0)
        store.load_chunk(key, 4, 4)
        store.mark_chunk_dirty(key)
        self.assertFalse(store.unload_chunk(key))
        with self.assertRaises(ChunkValidationError):
            store.snapshot()
        candidate = empty_chunk_delta(key)
        candidate["revision"] = 1
        candidate = seal_chunk_delta(candidate)
        store.commit_delta(key, candidate, 0)
        self.assertTrue(store.unload_chunk(key))
        self.assertTrue(store.snapshot())

    def test_chunk_unload_reload_preserves_committed_delta(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        key = ChunkKey(0, 0)
        store.load_chunk(key, 4, 4)
        candidate = empty_chunk_delta(key)
        candidate["revision"] = 1
        candidate["mutations"] = [
            {"mutation_id": "container_01", "mutation_type_id": "container", "state_schema_version": 1, "payload": {"opened": True}}
        ]
        candidate = seal_chunk_delta(candidate)
        store.commit_delta(key, candidate, 0)
        self.assertTrue(store.unload_chunk(key))
        reloaded = store.load_chunk(key, 4, 4)
        self.assertTrue(reloaded["mutations_by_id"]["container_01"]["payload"]["opened"])

    def test_world_snapshot_round_trip_preserves_macro_chunks_and_deltas(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        key = ChunkKey(0, 0)
        store.load_chunk(key, 4, 4)
        candidate = empty_chunk_delta(key)
        candidate["revision"] = 1
        candidate["last_simulation_time_usec"] = 500
        candidate = seal_chunk_delta(candidate)
        store.commit_delta(key, candidate, 0)
        raw = store.snapshot()
        restored = WorldPersistenceStore.restore_snapshot(
            raw, expected_world_id="fixture-world",
            expected_macro_hash=self.macro.canonical_model_hash,
        )
        self.assertEqual(restored.snapshot(), raw)
        self.assertEqual(restored.deltas["0,0"]["revision"], 1)
        self.assertEqual(restored.load_chunk(key, 4, 4)["last_simulation_time_usec"], 500)

    def test_world_snapshot_integrity_detects_tampering(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        store.load_chunk(ChunkKey(0, 0), 4, 4)
        raw = store.snapshot()
        tampered = raw.replace(b'"snapshot_revision":0', b'"snapshot_revision":1')
        with self.assertRaises(ChunkValidationError):
            WorldPersistenceStore.restore_snapshot(tampered)

    def test_world_snapshot_restore_rejects_expected_identity_mismatch(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        raw = store.snapshot()
        with self.assertRaises(ChunkValidationError):
            WorldPersistenceStore.restore_snapshot(raw, expected_world_id="other-world")
        with self.assertRaises(ChunkValidationError):
            WorldPersistenceStore.restore_snapshot(raw, expected_macro_hash="0" * 64)

    def test_stored_descriptor_rejects_changed_chunk_dimensions(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        key = ChunkKey(0, 0)
        store.load_chunk(key, 4, 4)
        with self.assertRaises(ChunkValidationError):
            store.load_chunk(key, 8, 8)

    def test_world_entity_registry_snapshot_rebuilds_derived_index(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        store.register_entity({
            "world_id": "fixture-world", "entity_id": "persistent_zombie",
            "entity_type_id": "zombie", "entity_schema_version": 1,
            "state_revision": 0, "position": [-0.1, 0.0, 0.0],
        }, 10, 10)
        restored = WorldPersistenceStore.restore_snapshot(store.snapshot())
        self.assertEqual(restored.entity_spatial_index, {})
        index = restored.rebuild_entity_index(10, 10)
        self.assertIn("-1,0", index)
        self.assertEqual(index["-1,0"][0]["entity_id"], "persistent_zombie")

    def test_cross_chunk_entity_move_survives_world_snapshot(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        store.register_entity({
            "world_id": "fixture-world", "entity_id": "persistent_vehicle",
            "entity_type_id": "vehicle", "entity_schema_version": 1,
            "state_revision": 2, "position": [-0.1, 0.0, 0.0],
        }, 10, 10)
        store.move_entity("persistent_vehicle", 2, [10.1, 0.0, 0.0], 10, 10)
        restored = WorldPersistenceStore.restore_snapshot(store.snapshot())
        self.assertEqual(restored.entity_registry["persistent_vehicle"]["state_revision"], 3)
        self.assertEqual(restored.entity_registry["persistent_vehicle"]["position"], [10.1, 0.0, 0.0])
        self.assertIn("1,0", restored.rebuild_entity_index(10, 10))


if __name__ == "__main__":
    unittest.main(verbosity=2)
