import copy
import hashlib
import json
import unittest

from p2_chunk_benchmark import split_segment_geometry
from p2_chunk_world import (
    ChunkKey,
    ChunkLifecycleCoordinator,
    ChunkValidationError,
    P2WorldEventQueue,
    P2RegionAggregateStore,
    P2DistantSimulationCoordinator,
    WorldPersistenceStore,
    apply_chunk_delta,
    build_entity_spatial_index,
    chunk_bounds,
    chunk_key_for_position,
    commit_chunk_delta,
    empty_chunk_delta,
    generate_chunk_descriptor,
    project_district_placements,
    project_district_surfaces,
    project_local_streets,
    move_entity_transaction,
    seal_chunk_delta,
    validate_chunk_delta,
)
from p2_macro_world import canonical_json, generate_macro_world
from p2_district_composer import compose_district

SEED = "00000000000000000000000000000001"


class ChunkWorldFixtures(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.macro = generate_macro_world("fixture-world", SEED)

    def test_world_persistence_constructor_rejects_macro_identity_mismatch(self):
        with self.assertRaisesRegex(ChunkValidationError, "WORLD_IDENTITY_MISMATCH"):
            WorldPersistenceStore("different-world", self.macro)





    def test_district_surfaces_clip_to_chunk_bounds_with_stable_area(self):
        regions = [
            {"district_id": "district_inside", "family": "residential",
             "polygon": [[-10, -10], [10, -10], [10, 10], [-10, 10]]},
            {"district_id": "district_outside", "family": "industrial",
             "polygon": [[20, 20], [30, 20], [30, 30], [20, 30]]},
        ]
        projected = project_district_surfaces(regions, ChunkKey(0, 0), 4.0, 4.0)
        self.assertEqual([item["district_id"] for item in projected["surfaces"]], ["district_inside"])
        surface = projected["surfaces"][0]
        self.assertAlmostEqual(surface["area"], 16.0)
        self.assertEqual(
            {tuple(point) for point in surface["points"]},
            {(0.0, 0.0), (4.0, 0.0), (4.0, 4.0), (0.0, 4.0)},
        )

    def test_district_surface_projection_rejects_invalid_region(self):
        with self.assertRaisesRegex(ChunkValidationError, "INVALID_DISTRICT_SURFACE_POLYGON"):
            project_district_surfaces(
                [{"district_id": "bad", "family": "residential", "polygon": [[0, 0], [float("nan"), 1], [1, 0]]}],
                ChunkKey(0, 0), 4.0, 4.0,
            )

    def test_local_street_segments_clip_cleanly_at_chunk_boundaries(self):
        generation = {
            "local_street_generation_version": 2,
            "macro_model_hash": "fixture-macro-hash",
            "street_spacing": 10.0, "street_length": 10.0,
            "road_width": 3.5, "max_segments": 10,
            "local_streets": [{
                "street_id": "local_street_fixture", "district_id": "district_fixture",
                "source_road_id": "road_fixture", "road_width": 3.5,
                "points": [[35.0, 5.0], [45.0, 5.0]],
            }],
        }
        generation["local_street_generation_hash"] = hashlib.sha256(canonical_json(generation)).hexdigest()
        left = project_local_streets(generation, ChunkKey(0, 0), 40.0, 40.0, "fixture-macro-hash")
        right = project_local_streets(generation, ChunkKey(1, 0), 40.0, 40.0, "fixture-macro-hash")
        self.assertEqual(left["streets"][0]["points"], [[35.0, 5.0], [40.0, 5.0]])
        self.assertEqual(right["streets"][0]["points"], [[40.0, 5.0], [45.0, 5.0]])
        legacy_generation = copy.deepcopy(generation)
        legacy_generation["local_street_generation_version"] = 1
        legacy_generation.pop("local_street_generation_hash")
        legacy_generation["local_street_generation_hash"] = hashlib.sha256(canonical_json(legacy_generation)).hexdigest()
        with self.assertRaisesRegex(ChunkValidationError, "LOCAL_STREET_GENERATION_PROVENANCE_MISMATCH"):
            project_local_streets(legacy_generation, ChunkKey(0, 0), 40.0, 40.0, "fixture-macro-hash")

    def test_district_placements_project_to_exact_half_open_chunk_owner(self):
        sites = [
            {"site_id": "site_left", "district_id": "district_residential", "family": "residential",
             "position": [8.0, 2.0], "content_options": [{"id": "placeholder.residential.v1", "weight": 1}]},
            {"site_id": "site_right", "district_id": "district_residential", "family": "residential",
             "position": [12.0, 2.0], "content_options": [{"id": "placeholder.residential.v1", "weight": 1}]},
        ]
        composition = compose_district(SEED, "macro_ref_v1", "placeholder_content_v1",
                                        "district_residential", "residential", sites)
        left_owner = project_district_placements([composition], ChunkKey(2, 0), 4.0, 4.0)
        right_owner = project_district_placements([composition], ChunkKey(3, 0), 4.0, 4.0)
        self.assertEqual([item["site_id"] for item in left_owner["placements"]], ["site_left"])
        self.assertEqual([item["site_id"] for item in right_owner["placements"]], ["site_right"])

    def test_district_placement_projection_rejects_tampered_composition(self):
        sites = [{"site_id": "site_one", "district_id": "district_residential", "family": "residential",
                  "position": [8.0, 2.0], "content_options": [{"id": "placeholder.residential.v1", "weight": 1}]}]
        composition = compose_district(SEED, "macro_ref_v1", "placeholder_content_v1",
                                        "district_residential", "residential", sites)
        composition["placements"][0]["position"][0] = 9.0
        with self.assertRaises(ChunkValidationError):
            project_district_placements([composition], ChunkKey(2, 0), 4.0, 4.0)

    def test_bounded_distant_region_catch_up_commits_and_defers_remaining_time(self):
        store = WorldPersistenceStore("catchup-world", generate_macro_world("catchup-world", SEED))
        initial = P2RegionAggregateStore.seal_aggregate({
            "world_id": "catchup-world", "domain_namespace": "p3.zombie_ecology",
            "region_id": "region_a", "aggregate_schema_version": 1, "revision": 1,
            "last_simulation_time_usec": 0, "payload": {"ticks": 0},
        })
        store.commit_region_aggregate(initial, 0)
        coordinator = P2DistantSimulationCoordinator(store)

        def adapter(current, target, budget):
            steps = min(budget, (target - current["last_simulation_time_usec"]) // 1_000_000)
            next_time = current["last_simulation_time_usec"] + steps * 1_000_000
            candidate = copy.deepcopy(current)
            candidate["revision"] += 1
            candidate["last_simulation_time_usec"] = next_time
            candidate["payload"]["ticks"] += steps
            return {"ok": True, "aggregate": P2RegionAggregateStore.seal_aggregate(candidate),
                    "steps_processed": steps, "next_time_usec": next_time}

        self.assertTrue(coordinator.register_catch_up_adapter("p3.zombie_ecology", adapter))
        first = coordinator.reconcile_region("p3.zombie_ecology", "region_a", 5_000_000, 2)
        self.assertTrue(first["committed"])
        self.assertTrue(first["deferred"])
        self.assertEqual(first["next_time_usec"], 2_000_000)
        second = coordinator.reconcile_region("p3.zombie_ecology", "region_a", 5_000_000, 5)
        self.assertFalse(second["deferred"])
        self.assertEqual(second["next_time_usec"], 5_000_000)
        self.assertEqual(second["aggregate"]["payload"]["ticks"], 5)

    def test_distant_region_catch_up_rejects_overbudget_adapter_without_mutation(self):
        store = WorldPersistenceStore("catchup-world", generate_macro_world("catchup-world", SEED))
        initial = P2RegionAggregateStore.seal_aggregate({
            "world_id": "catchup-world", "domain_namespace": "p4.community",
            "region_id": "region_b", "aggregate_schema_version": 1, "revision": 1,
            "last_simulation_time_usec": 0, "payload": {"ticks": 0},
        })
        store.commit_region_aggregate(initial, 0)
        coordinator = P2DistantSimulationCoordinator(store)

        def invalid_adapter(current, target, budget):
            candidate = copy.deepcopy(current)
            candidate["revision"] += 1
            candidate["last_simulation_time_usec"] = target
            return {"ok": True, "aggregate": P2RegionAggregateStore.seal_aggregate(candidate),
                    "steps_processed": budget + 1, "next_time_usec": target}

        coordinator.register_catch_up_adapter("p4.community", invalid_adapter)
        before_revision = store.snapshot_revision
        with self.assertRaises(ChunkValidationError) as error:
            coordinator.reconcile_region("p4.community", "region_b", 3_000_000, 2)
        self.assertEqual(error.exception.code, "CATCH_UP_BUDGET_OR_PROGRESS_VIOLATION")
        self.assertEqual(store.snapshot_revision, before_revision)
        self.assertEqual(store.get_region_aggregate("p4.community", "region_b")["revision"], 1)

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

    def test_rehashed_road_geometry_outside_chunk_is_rejected(self):
        from copy import deepcopy
        from p2_chunk_world import validate_chunk_descriptor
        descriptor = generate_chunk_descriptor(self.macro, ChunkKey(0, 0), 4, 4)
        if not descriptor["feature_descriptors"]:
            self.skipTest("fixture has no road features")
        invalid = deepcopy(descriptor)
        invalid["feature_descriptors"][0]["geometry"][0] = [9999.0, 9999.0]
        invalid.pop("descriptor_hash")
        invalid["descriptor_hash"] = hashlib.sha256(canonical_json(invalid)).hexdigest()
        with self.assertRaises(ChunkValidationError):
            validate_chunk_descriptor(invalid)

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
        captured = store.capture_chunk_delta(key)
        self.assertEqual(captured["delta"], candidate)
        self.assertEqual(captured["revision"], 1)
        self.assertTrue(store.unload_chunk(key))
        reloaded = store.load_chunk(key, 4, 4)
        self.assertTrue(reloaded["mutations_by_id"]["container_01"]["payload"]["opened"])

    def test_world_snapshot_rejects_descriptor_index_and_macro_provenance_drift(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        store.load_chunk(ChunkKey(0, 0), 10.0, 10.0)
        descriptor = copy.deepcopy(store.descriptors["0,0"])
        store.descriptors["wrong-index"] = descriptor
        with self.assertRaisesRegex(ChunkValidationError, "CHUNK_DESCRIPTOR_IDENTITY_INDEX_MISMATCH"):
            store.snapshot()

        store = WorldPersistenceStore("fixture-world", self.macro)
        store.load_chunk(ChunkKey(0, 0), 10.0, 10.0)
        descriptor = store.descriptors["0,0"]
        descriptor["content_catalog_version"] = "forged_catalog"
        base = {key: value for key, value in descriptor.items() if key != "descriptor_hash"}
        descriptor["descriptor_hash"] = hashlib.sha256(canonical_json(base)).hexdigest()
        with self.assertRaisesRegex(ChunkValidationError, "CHUNK_DESCRIPTOR_MACRO_MISMATCH"):
            store.snapshot()

    def test_world_snapshot_rejects_mutated_store_world_identity(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        store.world_id = "different-world"
        with self.assertRaisesRegex(ChunkValidationError, "WORLD_IDENTITY_MISMATCH"):
            store.snapshot()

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

    def test_world_restore_rejects_rehashed_descriptor_not_derived_from_macro(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        store.load_chunk(ChunkKey(0, 0), 4, 4)
        envelope = json.loads(store.snapshot().decode("utf-8"))
        descriptor = envelope["chunk_descriptors"][0]
        descriptor["district_refs"].append("forged_district")
        descriptor.pop("descriptor_hash")
        descriptor["descriptor_hash"] = hashlib.sha256(canonical_json(descriptor)).hexdigest()
        envelope["record_manifest"] = WorldPersistenceStore._build_record_manifest(envelope)
        envelope.pop("integrity_hash")
        envelope["integrity_hash"] = hashlib.sha256(canonical_json(envelope)).hexdigest()
        with self.assertRaises(ChunkValidationError) as raised:
            WorldPersistenceStore.restore_snapshot(canonical_json(envelope))
        self.assertEqual(raised.exception.code, "STORED_CHUNK_DESCRIPTOR_MACRO_MISMATCH")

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


    @staticmethod
    def _event(event_id, due_at=10):
        return {
            "event_id": event_id,
            "event_type_namespace": "p2.world",
            "event_type_id": "world.maintenance",
            "event_schema_version": 1,
            "envelope_schema_version": P2WorldEventQueue.ENVELOPE_SCHEMA_VERSION,
            "producer_id": "p2.scheduler",
            "consumer_id": "p2.world.adapter",
            "created_at_sim_usec": 0,
            "due_at_sim_usec": due_at,
            "scope": {"kind": "world", "world_id": "fixture-world"},
            "payload": {"operation": "fixture"},
            "status": "scheduled",
            "attempt_count": 0,
        }



    def test_region_aggregate_snapshot_rejects_malformed_live_index_state(self):
        store = P2RegionAggregateStore("fixture-world")
        store.aggregates[1] = {}
        with self.assertRaisesRegex(ChunkValidationError, "INVALID_REGION_AGGREGATE_STATE"):
            store.snapshot_records()

        store = P2RegionAggregateStore("fixture-world")
        store.aggregates["malformed"] = "not-a-dictionary"
        with self.assertRaisesRegex(ChunkValidationError, "INVALID_REGION_AGGREGATE"):
            store.snapshot_records()

    def test_region_aggregate_cas_time_and_snapshot_round_trip(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        base = {
            "world_id": "fixture-world",
            "domain_namespace": "p3.zombie_ecology",
            "region_id": "region_north",
            "aggregate_schema_version": 1,
            "revision": 1,
            "last_simulation_time_usec": 100,
            "payload": {"opaque": "domain-owned"},
        }
        candidate = P2RegionAggregateStore.seal_aggregate(base)
        store.commit_region_aggregate(candidate, 0)
        self.assertEqual(store.get_region_aggregate("p3.zombie_ecology", "region_north")["revision"], 1)
        with self.assertRaises(ChunkValidationError):
            store.commit_region_aggregate(candidate, 0)
        regression = dict(base, revision=2, last_simulation_time_usec=99)
        with self.assertRaises(ChunkValidationError):
            store.commit_region_aggregate(P2RegionAggregateStore.seal_aggregate(regression), 1)
        unknown = dict(base, domain_namespace="p9.unknown")
        with self.assertRaises(ChunkValidationError):
            P2RegionAggregateStore.validate_aggregate(P2RegionAggregateStore.seal_aggregate(unknown), "fixture-world")
        restored = WorldPersistenceStore.restore_snapshot(store.snapshot())
        self.assertEqual(restored.get_region_aggregate("p3.zombie_ecology", "region_north"), candidate)

    def test_distant_simulation_coordinator_is_bounded_and_quarantines_unknown_adapter(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        event_a = self._event("distant-event-a", 100)
        event_a["event_type_namespace"] = "p3.zombie_ecology"
        event_a["consumer_id"] = "p3.region.adapter"
        event_b = self._event("distant-event-b", 200)
        event_b["event_type_namespace"] = "p4.community"
        event_b["consumer_id"] = "p4.region.adapter"
        store.schedule_event(event_a)
        store.schedule_event(event_b)
        coordinator = P2DistantSimulationCoordinator(store)

        def handler(event):
            aggregate = P2RegionAggregateStore.seal_aggregate({
                "world_id": "fixture-world",
                "domain_namespace": "p3.zombie_ecology",
                "region_id": "region_distant",
                "aggregate_schema_version": 1,
                "revision": 1,
                "last_simulation_time_usec": event["due_at_sim_usec"],
                "payload": {"last_event_id": event["event_id"]},
            })
            return {
                "ok": True, "aggregate": aggregate, "expected_revision": 0,
                "resolution_id": "resolution_" + event["event_id"],
            }

        self.assertTrue(coordinator.register_adapter("p3.region.adapter", handler))
        first_pass = coordinator.process_due_events(500, 1)
        self.assertEqual(first_pass["processed"], ["distant-event-a"])
        self.assertEqual(first_pass["deferred"], ["distant-event-b"])
        second_pass = coordinator.process_due_events(500, 1)
        self.assertEqual(second_pass["quarantined"], ["distant-event-b"])
        self.assertEqual(store.event_queue.events["distant-event-b"]["status"], "quarantined")
        self.assertEqual(store.event_queue.events["distant-event-a"]["status"], "resolved")
        self.assertEqual(store.get_region_aggregate("p3.zombie_ecology", "region_distant")["revision"], 1)

    def test_region_aggregate_and_event_outbox_inbox_commit_atomically(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        aggregate_v1 = P2RegionAggregateStore.seal_aggregate({
            "world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
            "region_id": "region_north", "aggregate_schema_version": 1,
            "revision": 1, "last_simulation_time_usec": 100, "payload": {"stage": 1},
        })
        store.commit_region_aggregate(aggregate_v1, 0)
        event = self._event("region-event", 200)
        event["event_type_namespace"] = "p3.zombie_ecology"
        event["consumer_id"] = "p3.region.adapter"
        aggregate_v2 = P2RegionAggregateStore.seal_aggregate({
            "world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
            "region_id": "region_north", "aggregate_schema_version": 1,
            "revision": 2, "last_simulation_time_usec": 200, "payload": {"stage": 2},
        })
        revision_before = store.snapshot_revision
        store.commit_region_aggregate_and_event(aggregate_v2, 1, event)
        self.assertEqual(store.snapshot_revision, revision_before + 1)
        failed_revision = store.snapshot_revision
        aggregate_v3 = P2RegionAggregateStore.seal_aggregate({
            "world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
            "region_id": "region_north", "aggregate_schema_version": 1,
            "revision": 3, "last_simulation_time_usec": 300, "payload": {"stage": 3},
        })
        with self.assertRaises(ChunkValidationError):
            store.commit_region_aggregate_and_event(aggregate_v3, 2, event)
        self.assertEqual(store.snapshot_revision, failed_revision)
        self.assertEqual(store.get_region_aggregate("p3.zombie_ecology", "region_north"), aggregate_v2)
        store.mark_event_dispatched("region-event")
        aggregate_v3 = P2RegionAggregateStore.seal_aggregate({
            "world_id": "fixture-world", "domain_namespace": "p3.zombie_ecology",
            "region_id": "region_north", "aggregate_schema_version": 1,
            "revision": 3, "last_simulation_time_usec": 300, "payload": {"stage": 3},
        })
        failed_revision = store.snapshot_revision
        with self.assertRaises(ChunkValidationError):
            store.commit_region_aggregate_and_receipt(
                aggregate_v3, 2, "wrong.consumer", "region-event", "invalid-resolution"
            )
        self.assertEqual(store.snapshot_revision, failed_revision)
        self.assertEqual(store.get_region_aggregate("p3.zombie_ecology", "region_north"), aggregate_v2)
        self.assertEqual(store.event_queue.events["region-event"]["status"], "dispatched")
        revision_before = store.snapshot_revision
        result = store.commit_region_aggregate_and_receipt(
            aggregate_v3, 2, "p3.region.adapter", "region-event", "region-resolution"
        )
        self.assertEqual(store.snapshot_revision, revision_before + 1)
        self.assertEqual(result["event"]["status"], "resolved")
        restored = WorldPersistenceStore.restore_snapshot(store.snapshot())
        self.assertEqual(restored.get_region_aggregate("p3.zombie_ecology", "region_north"), aggregate_v3)
        self.assertEqual(restored.event_queue.events["region-event"]["status"], "resolved")


    def test_DB19_restore_preserves_stored_generator_without_regeneration(self):
        stored_macro = generate_macro_world(
            "fixture-world", SEED, generator_version="generator_legacy_v1"
        )
        store = WorldPersistenceStore("fixture-world", stored_macro)
        raw_snapshot = store.snapshot()
        restored = WorldPersistenceStore.restore_snapshot(raw_snapshot)
        self.assertEqual(restored.macro_model.generator_version, "generator_legacy_v1")
        self.assertEqual(
            restored.macro_model.canonical_model_hash,
            stored_macro.canonical_model_hash,
        )
        self.assertEqual(restored.snapshot(), raw_snapshot)

    def test_legacy_macro_v1_snapshot_migrates_chunk_descriptor_hashes(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        store.load_chunk(ChunkKey(0, 0), 4, 4)
        envelope = json.loads(store.snapshot().decode("utf-8"))
        macro_envelope = json.loads(envelope["macro_snapshot"])
        legacy_model = macro_envelope["model"]
        legacy_model["macro_schema_version"] = 1
        legacy_model.pop("canonical_model_hash")
        legacy_hash = hashlib.sha256(canonical_json(legacy_model)).hexdigest()
        legacy_model["canonical_model_hash"] = legacy_hash
        macro_envelope["macro_schema_version"] = 1
        envelope["macro_snapshot"] = canonical_json(macro_envelope).decode("utf-8")
        envelope["macro_model_hash"] = legacy_hash
        for descriptor in envelope["chunk_descriptors"]:
            descriptor["macro_model_hash"] = legacy_hash
            descriptor.pop("descriptor_hash")
            descriptor["descriptor_hash"] = hashlib.sha256(canonical_json(descriptor)).hexdigest()
        envelope["record_manifest"] = WorldPersistenceStore._build_record_manifest(envelope)
        envelope.pop("integrity_hash")
        envelope["integrity_hash"] = hashlib.sha256(canonical_json(envelope)).hexdigest()
        migrated = WorldPersistenceStore.restore_snapshot(canonical_json(envelope))
        self.assertEqual(migrated.macro_model.macro_schema_version, 2)
        self.assertEqual(
            migrated.descriptors["0,0"]["macro_model_hash"],
            migrated.macro_model.canonical_model_hash,
        )
        self.assertEqual(migrated.descriptors["0,0"]["landmark_descriptors"], [])


    def test_event_envelope_rejects_unknown_versions_and_invalid_time(self):
        bad_namespace = self._event("bad-namespace")
        bad_namespace["event_type_namespace"] = "p9.unknown"
        with self.assertRaises(ChunkValidationError):
            P2WorldEventQueue.validate_event(bad_namespace)
        bad_version = self._event("bad-version")
        bad_version["envelope_schema_version"] = 99
        with self.assertRaises(ChunkValidationError):
            P2WorldEventQueue.validate_event(bad_version)
        bad_time = self._event("bad-time")
        bad_time["due_at_sim_usec"] = -1
        with self.assertRaises(ChunkValidationError):
            P2WorldEventQueue.validate_event(bad_time)

    def test_event_schedule_is_idempotent_and_conflicts_fail_closed(self):
        queue = P2WorldEventQueue()
        self.assertTrue(queue.schedule(self._event("event-a"))["created"])
        self.assertFalse(queue.schedule(self._event("event-a"))["created"])
        conflict = self._event("event-a")
        conflict["payload"] = {"operation": "different"}
        with self.assertRaises(ChunkValidationError):
            queue.schedule(conflict)

    def test_due_event_batch_has_stable_event_id_order(self):
        queue = P2WorldEventQueue()
        queue.schedule(self._event("event-z"))
        queue.schedule(self._event("event-b"))
        queue.schedule(self._event("event-a"))
        self.assertEqual(
            [item["event_id"] for item in queue.due_batch(10)],
            ["event-a", "event-b", "event-z"],
        )
        self.assertEqual(queue.due_batch(9), [])

    def test_dispatch_redelivery_and_consumer_receipt_are_idempotent(self):
        queue = P2WorldEventQueue()
        queue.schedule(self._event("event-a"))
        queue.mark_dispatched("event-a")
        self.assertEqual([item["event_id"] for item in queue.pending_redelivery_batch()], ["event-a"])
        self.assertEqual(queue.mark_dispatched("event-a")["attempt_count"], 2)
        receipt = queue.record_inbox_receipt("p2.world.adapter", "event-a", "resolution-a", "a" * 64)
        self.assertFalse(receipt["duplicate"])
        self.assertTrue(queue.record_inbox_receipt("p2.world.adapter", "event-a", "resolution-a", "a" * 64)["duplicate"])
        with self.assertRaises(ChunkValidationError):
            queue.record_inbox_receipt("p2.world.adapter", "event-a", "other", "b" * 64)
        queue.acknowledge_resolution("event-a")
        self.assertEqual(queue.events["event-a"]["status"], "resolved")
        self.assertTrue(queue.record_inbox_receipt("p2.world.adapter", "event-a", "resolution-a", "a" * 64)["duplicate"])
        self.assertEqual(queue.pending_redelivery_batch(), [])

    def test_event_cancel_and_quarantine_preserve_terminal_semantics(self):
        queue = P2WorldEventQueue()
        queue.schedule(self._event("cancel-me"))
        queue.schedule(self._event("quarantine-me"))
        self.assertTrue(queue.cancel_before_dispatch("cancel-me"))
        self.assertFalse(queue.cancel_before_dispatch("cancel-me"))
        self.assertTrue(queue.quarantine("quarantine-me", "UNKNOWN_ADAPTER"))
        self.assertEqual(queue.events["quarantine-me"]["last_error_code"], "UNKNOWN_ADAPTER")

    def test_event_queue_snapshot_rejects_malformed_live_receipts(self):
        queue = P2WorldEventQueue()
        queue.schedule(self._event("receipt-integrity"))
        queue.mark_dispatched("receipt-integrity")
        queue.record_inbox_receipt("p2.world.adapter", "receipt-integrity", "resolution-a", "a" * 64)
        receipt_key = next(iter(queue.inbox_receipts))
        queue.inbox_receipts[receipt_key]["result_hash"] = "bad"
        with self.assertRaisesRegex(ChunkValidationError, "INVALID_INBOX_RECEIPT"):
            queue.snapshot()

        queue = P2WorldEventQueue()
        queue.schedule(self._event("receipt-key"))
        queue.mark_dispatched("receipt-key")
        queue.record_inbox_receipt("p2.world.adapter", "receipt-key", "resolution-b", "b" * 64)
        receipt = copy.deepcopy(next(iter(queue.inbox_receipts.values())))
        queue.inbox_receipts["forged-key"] = receipt
        with self.assertRaisesRegex(ChunkValidationError, "INBOX_EVENT_STATE_MISMATCH"):
            queue.snapshot()

        queue = P2WorldEventQueue()
        queue.events["broken-index"] = {"payload": "missing event envelope"}
        with self.assertRaisesRegex(ChunkValidationError, "EVENT_FIELD_MISSING"):
            queue.snapshot()

        queue = P2WorldEventQueue()
        queue.events[1] = self._event("1")
        with self.assertRaisesRegex(ChunkValidationError, "EVENT_IDENTITY_INDEX_MISMATCH"):
            queue.snapshot()

    def test_event_queue_snapshot_round_trip_and_order_validation(self):
        queue = P2WorldEventQueue()
        queue.schedule(self._event("event-a"))
        queue.schedule(self._event("event-b"))
        queue.mark_dispatched("event-b")
        queue.record_inbox_receipt("p2.world.adapter", "event-b", "resolution-b", "c" * 64)
        expected = queue.snapshot()
        restored = P2WorldEventQueue.restore_snapshot(expected)
        self.assertEqual(restored.snapshot(), expected)
        reordered = copy.deepcopy(expected)
        reordered["events"].reverse()
        with self.assertRaises(ChunkValidationError):
            P2WorldEventQueue.restore_snapshot(reordered)

    def test_world_snapshot_persists_event_queue_and_migrates_schema_v1(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        revision_before_event = store.snapshot_revision
        store.schedule_event(self._event("persisted-event"))
        self.assertEqual(store.snapshot_revision, revision_before_event + 1)
        raw = store.snapshot()
        restored = WorldPersistenceStore.restore_snapshot(raw)
        self.assertIn("persisted-event", restored.event_queue.events)
        self.assertEqual(restored.snapshot(), raw)

        legacy = json.loads(raw.decode("utf-8"))
        legacy["snapshot_schema_version"] = 1
        legacy.pop("event_queue")
        legacy.pop("region_aggregates")
        legacy.pop("district_region_catalog", None)
        legacy.pop("optional_records", None)
        legacy.pop("record_manifest", None)
        legacy.pop("integrity_hash")
        legacy["integrity_hash"] = hashlib.sha256(canonical_json(legacy)).hexdigest()
        migrated = WorldPersistenceStore.restore_snapshot(canonical_json(legacy))
        self.assertEqual(migrated.event_queue.events, {})
        self.assertEqual(migrated.region_aggregate_store.aggregates, {})
        self.assertEqual(json.loads(migrated.snapshot().decode("utf-8"))["snapshot_schema_version"], 5)

        legacy_v2 = json.loads(raw.decode("utf-8"))
        legacy_v2["snapshot_schema_version"] = 2
        legacy_v2.pop("region_aggregates")
        legacy_v2.pop("district_region_catalog", None)
        legacy_v2.pop("optional_records", None)
        legacy_v2.pop("record_manifest", None)
        legacy_v2.pop("integrity_hash")
        legacy_v2["integrity_hash"] = hashlib.sha256(canonical_json(legacy_v2)).hexdigest()
        migrated_v2 = WorldPersistenceStore.restore_snapshot(canonical_json(legacy_v2))
        self.assertIn("persisted-event", migrated_v2.event_queue.events)
        self.assertEqual(migrated_v2.region_aggregate_store.aggregates, {})
        self.assertEqual(json.loads(migrated_v2.snapshot().decode("utf-8"))["snapshot_schema_version"], 5)



    def test_world_snapshot_v3_migrates_with_empty_region_catalog(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        envelope = json.loads(store.snapshot().decode("utf-8"))
        envelope["snapshot_schema_version"] = 3
        envelope.pop("district_region_catalog", None)
        envelope.pop("optional_records", None)
        envelope.pop("record_manifest", None)
        base = {key: value for key, value in envelope.items() if key != "integrity_hash"}
        envelope["integrity_hash"] = hashlib.sha256(canonical_json(base)).hexdigest()
        restored = WorldPersistenceStore.restore_snapshot(canonical_json(envelope))
        self.assertEqual(restored.district_region_catalog, {})
        self.assertEqual(json.loads(restored.snapshot().decode("utf-8"))["snapshot_schema_version"], 5)



    def test_record_manifest_detects_record_mutation_after_outer_rehash(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        store.optional_records = {"future_record": {"schema_version": 7, "payload": {"value": "stable"}}}
        envelope = json.loads(store.snapshot().decode("utf-8"))
        self.assertGreater(envelope["record_manifest"]["header"]["record_count"], 8)
        envelope["optional_records"]["future_record"]["payload"]["value"] = "tampered"
        base = {key: value for key, value in envelope.items() if key != "integrity_hash"}
        envelope["integrity_hash"] = hashlib.sha256(canonical_json(base)).hexdigest()
        with self.assertRaisesRegex(ChunkValidationError, "WORLD_RECORD_MANIFEST_MISMATCH"):
            WorldPersistenceStore.restore_snapshot(canonical_json(envelope))

    def test_region_aggregate_manifest_keys_use_domain_and_region_identity(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        for namespace in ("p3.zombie_ecology", "p4.community"):
            record = P2RegionAggregateStore.seal_aggregate({
                "world_id": "fixture-world",
                "domain_namespace": namespace,
                "region_id": "shared-region",
                "aggregate_schema_version": 1,
                "revision": 1,
                "last_simulation_time_usec": 100,
                "payload": {"value": namespace},
            })
            store.region_aggregate_store.commit(record, 0)
        envelope = json.loads(store.snapshot().decode("utf-8"))
        entries = [
            item for item in envelope["record_manifest"]["records"]
            if item["record_type"] == "region_aggregates"
        ]
        expected = sorted(
            canonical_json([namespace, "shared-region"]).decode("utf-8")
            for namespace in ("p3.zombie_ecology", "p4.community")
        )
        actual = [item["stable_key"] for item in entries]
        self.assertEqual(envelope["record_manifest"]["header"]["manifest_schema_version"], 2)
        self.assertEqual(actual, expected)
        self.assertEqual(len(set(actual)), 2)

    def test_legacy_v1_region_manifest_restores_and_resnapshots_with_v2_identity(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        for namespace in ("p3.zombie_ecology", "p4.community"):
            record = P2RegionAggregateStore.seal_aggregate({
                "world_id": "fixture-world",
                "domain_namespace": namespace,
                "region_id": "shared-region",
                "aggregate_schema_version": 1,
                "revision": 1,
                "last_simulation_time_usec": 100,
                "payload": {"value": namespace},
            })
            store.region_aggregate_store.commit(record, 0)
        current = json.loads(store.snapshot().decode("utf-8"))
        legacy_base = {key: value for key, value in current.items() if key != "integrity_hash"}
        legacy_base["record_manifest"] = WorldPersistenceStore._build_record_manifest(legacy_base, 1)
        legacy_envelope = {
            **legacy_base,
            "integrity_hash": hashlib.sha256(canonical_json(legacy_base)).hexdigest(),
        }
        restored = WorldPersistenceStore.restore_snapshot(canonical_json(legacy_envelope))
        migrated = json.loads(restored.snapshot().decode("utf-8"))
        self.assertEqual(migrated["record_manifest"]["header"]["manifest_schema_version"], 2)
        keys = [
            item["stable_key"] for item in migrated["record_manifest"]["records"]
            if item["record_type"] == "region_aggregates"
        ]
        self.assertEqual(len(keys), 2)
        self.assertEqual(len(set(keys)), 2)

    def test_unknown_optional_records_roundtrip_and_manifest_order_is_canonical(self):
        left = WorldPersistenceStore("fixture-world", self.macro)
        right = WorldPersistenceStore("fixture-world", self.macro)
        left.optional_records = {
            "future_z": {"schema_version": 9, "payload": {"z": 1}},
            "future_a": {"schema_version": 3, "payload": {"a": 2}},
        }
        right.optional_records = {
            "future_a": {"schema_version": 3, "payload": {"a": 2}},
            "future_z": {"schema_version": 9, "payload": {"z": 1}},
        }
        left_snapshot = left.snapshot()
        self.assertEqual(left_snapshot, right.snapshot())
        restored = WorldPersistenceStore.restore_snapshot(left_snapshot)
        self.assertEqual(restored.optional_records, left.optional_records)



    def test_record_manifest_rejects_missing_required_record_type(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        envelope = json.loads(store.snapshot().decode("utf-8"))
        manifest = envelope["record_manifest"]
        manifest["records"] = [item for item in manifest["records"] if item["record_type"] != "event_queue"]
        manifest["header"]["record_count"] = len(manifest["records"])
        root_payload = {"header": manifest["header"], "records": manifest["records"]}
        manifest["manifest_root"] = hashlib.sha256(canonical_json(root_payload)).hexdigest()
        base = {key: value for key, value in envelope.items() if key != "integrity_hash"}
        envelope["integrity_hash"] = hashlib.sha256(canonical_json(base)).hexdigest()
        with self.assertRaisesRegex(ChunkValidationError, "WORLD_RECORD_MANIFEST_MISMATCH"):
            WorldPersistenceStore.restore_snapshot(canonical_json(envelope))



    def test_optional_record_requires_explicit_schema_version(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        store.optional_records = {"future_record": {"schema_version": "seven", "payload": {}}}
        with self.assertRaisesRegex(ChunkValidationError, "INVALID_OPTIONAL_RECORDS"):
            store.snapshot()



    def test_district_region_catalog_v1_migrates_to_v2_without_losing_authored_regions(self):
        store = WorldPersistenceStore("fixture-world", self.macro)
        regions = []
        for index, district in enumerate(self.macro.districts):
            center_x = index * 120.0
            regions.append({
                "district_id": district["district_id"],
                "family": district["family"],
                "polygon": [
                    [center_x - 56.0, -56.0], [center_x + 56.0, -56.0],
                    [center_x + 56.0, 56.0], [center_x - 56.0, 56.0],
                ],
            })
        legacy_catalog = {
            "catalog_version": "district_regions_v1",
            "content_catalog_version": self.macro.content_catalog_version,
            "frontage_spacing": 12.0, "road_half_width": 2.5, "setback": 2.0,
            "max_candidate_sites": 512, "regions": regions,
        }
        legacy_catalog["canonical_catalog_hash"] = hashlib.sha256(canonical_json(legacy_catalog)).hexdigest()
        store.district_region_catalog = legacy_catalog
        restored = WorldPersistenceStore.restore_snapshot(store.snapshot())
        migrated = restored.district_region_catalog
        self.assertEqual(migrated["catalog_version"], "district_regions_v2")
        self.assertEqual(migrated["max_candidate_sites"], 2048)
        self.assertEqual(migrated["parcel_frontage_width"], 10.0)
        self.assertEqual(migrated["local_street_spacing"], 36.0)
        self.assertEqual(
            sorted(item["district_id"] for item in migrated["regions"]),
            sorted(item["district_id"] for item in self.macro.districts),
        )
        digest = migrated["canonical_catalog_hash"]
        base = {key: value for key, value in migrated.items() if key != "canonical_catalog_hash"}
        self.assertEqual(hashlib.sha256(canonical_json(base)).hexdigest(), digest)



if __name__ == "__main__":
    unittest.main(verbosity=2)
