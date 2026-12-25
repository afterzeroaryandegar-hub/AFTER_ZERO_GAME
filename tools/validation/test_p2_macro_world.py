import dataclasses
import hashlib
import json
from pathlib import Path

from p2_district_site_generator import generate_candidate_sites, validate_region_catalog
from p2_district_world_composer import compose_candidate_sites
from p2_chunk_world import WorldPersistenceStore
import unittest

from p2_chunk_benchmark import split_segment_geometry
from p2_chunk_world import ChunkKey, generate_chunk_descriptor
from p2_macro_world import (
    Anchor,
    MacroGenerationError,
    RouteConstraint,
    canonical_json,
    generate_macro_world,
    restore_macro_snapshot,
    sample_authored_catalog,
    serialize_macro_snapshot,
    stream_state,
    validate_model,
    validate_content_catalog_references,
)

SEED = "00000000000000000000000000000001"


class MacroFixtures(unittest.TestCase):
    def test_canonical_json_normalizes_integral_floats_for_godot_variant_parity(self):
        value = {"x": -8.0, "nested": [0.0, 1.25, {"weight": 2.0}]}
        self.assertEqual(
            canonical_json(value),
            b'{"nested":[0,1.25,{"weight":2}],"x":-8}',
        )
        # Simulate Godot's JSON parser exposing integer tokens as floats.
        parsed_like_godot = {"x": -8.0, "nested": [0.0, 1.25, {"weight": 2.0}]}
        self.assertEqual(canonical_json(parsed_like_godot), canonical_json(value))
        with self.assertRaises(ValueError):
            canonical_json({"unsafe_integer": 9_007_199_254_740_992})





    def test_gdscript_sources_share_numeric_normalization_and_baked_curve_contract(self):
        root = Path(__file__).resolve().parents[2]
        macro_source = (root / "scripts" / "p2_macro_world.gd").read_text(encoding="utf-8")
        time_source = (root / "scripts" / "p2_world_time_presentation_config.gd").read_text(encoding="utf-8")
        self.assertIn("floor(float(value)) == float(value)", macro_source)
        self.assertIn("9007199254740991.0", macro_source)
        self.assertIn("_cached_daylight_curve.bake()", time_source)

    def test_world_snapshot_v5_roundtrips_exact_district_region_catalog(self):
        root = Path(__file__).resolve().parents[2]
        catalog = json.loads((root / "data" / "p2_authored_macro_catalog_v2.json").read_text(encoding="utf-8"))
        anchors = tuple(Anchor(**item) for item in catalog["anchors"])
        constraints = tuple(RouteConstraint(**item) for item in catalog["constraints"])
        model = generate_macro_world(
            "p2-persistence-region-fixture", SEED, "macro_ref_v1", "placeholder_content_v1",
            anchors, constraints, catalog["catalog_version"], catalog["canonical_catalog_hash"],
            catalog["landmarks"],
        )
        store = WorldPersistenceStore(model.world_id, model, catalog["district_region_catalog"])
        raw = store.snapshot()
        restored = WorldPersistenceStore.restore_snapshot(raw)
        self.assertEqual(restored.district_region_catalog, catalog["district_region_catalog"])
        self.assertEqual(json.loads(raw.decode("utf-8"))["snapshot_schema_version"], 5)

    def test_six_district_authored_catalog_and_persisted_region_contract(self):
        root = Path(__file__).resolve().parents[2]
        catalog = json.loads((root / "data" / "p2_authored_macro_catalog_v2.json").read_text(encoding="utf-8"))
        macro_payload = {key: catalog[key] for key in ("anchors", "constraints", "landmarks")}
        macro_hash = hashlib.sha256(canonical_json(macro_payload)).hexdigest()
        self.assertEqual(macro_hash, catalog["canonical_catalog_hash"])
        region_catalog = catalog["district_region_catalog"]
        region_base = dict(region_catalog)
        region_hash = region_base.pop("canonical_catalog_hash")
        self.assertEqual(hashlib.sha256(canonical_json(region_base)).hexdigest(), region_hash)
        anchors = tuple(Anchor(**item) for item in catalog["anchors"])
        constraints = tuple(RouteConstraint(**item) for item in catalog["constraints"])
        model = generate_macro_world(
            "p2-six-district-fixture", SEED, "macro_ref_v1", "placeholder_content_v1",
            anchors, constraints, catalog["catalog_version"], macro_hash, catalog["landmarks"],
        )
        self.assertEqual({item["family"] for item in model.districts},
                         {"residential", "commercial", "industrial", "medical", "military", "outskirts"})
        content_catalog = {
            "catalog_version": "placeholder_content_v1",
            "archetype_ids": [
                "placeholder.residential.v1", "placeholder.commercial.v1", "placeholder.industrial.v1",
                "placeholder.medical.v1", "placeholder.military.v1", "placeholder.outskirts.v1",
            ],
        }
        validate_region_catalog(region_catalog, model, content_catalog)
        sites = generate_candidate_sites(
            model, content_catalog, region_catalog["regions"],
            region_catalog["frontage_spacing"], region_catalog["road_half_width"],
            region_catalog["setback"], region_catalog["max_candidate_sites"],
            region_catalog["parcel_frontage_width"], region_catalog["parcel_depth"],
            region_catalog["local_street_spacing"], region_catalog["local_street_length"],
            region_catalog["local_road_width"], region_catalog["max_local_street_segments"],
            region_catalog["catalog_version"], region_catalog["canonical_catalog_hash"],
        )
        composition = compose_candidate_sites(model, content_catalog, sites, region_catalog["regions"])
        self.assertEqual(len(composition["district_compositions"]), 6)
        self.assertGreater(sum(len(item["placements"]) for item in composition["district_compositions"]), 0)
        all_placements = [placement for district in composition["district_compositions"] for placement in district["placements"]]
        self.assertTrue(all(len(placement.get("parcel_polygon", [])) == 4 for placement in all_placements))
        self.assertGreater(len(sites["local_street_generation"]["local_streets"]), 0)

    def test_authored_city_catalog_asset_hash_and_macro_generation(self):
        catalog_path = Path(__file__).resolve().parents[2] / "data" / "p2_authored_macro_catalog_v1.json"
        catalog = json.loads(catalog_path.read_text(encoding="utf-8"))
        payload = {key: catalog[key] for key in ("anchors", "constraints", "landmarks")}
        digest = hashlib.sha256(canonical_json(payload)).hexdigest()
        self.assertEqual(digest, catalog["canonical_catalog_hash"])
        anchors = tuple(Anchor(**item) for item in catalog["anchors"])
        constraints = tuple(RouteConstraint(**item) for item in catalog["constraints"])
        model = generate_macro_world(
            "p2-catalog-fixture", SEED, "macro_ref_v1", "placeholder_content_v1",
            anchors, constraints, catalog["catalog_version"], digest, catalog["landmarks"],
        )
        validate_model(model)
        validate_content_catalog_references(
            model, "placeholder_content_v1",
            ["placeholder.residential.v1", "placeholder.commercial.v1", "placeholder.industrial.v1",
             "placeholder.medical.v1", "placeholder.military.v1", "placeholder.outskirts.v1"],
        )
        self.assertEqual(len(model.landmark_anchors), 3)

    def test_MAC001_reproducible_bytes(self):
        a = generate_macro_world("w", SEED)
        b = generate_macro_world("w", SEED)
        self.assertEqual(canonical_json(dataclasses.asdict(a)), canonical_json(dataclasses.asdict(b)))

    def test_MAC002_seed_changes_procedural_roads_not_authored_anchors(self):
        a = generate_macro_world("w", SEED)
        b = generate_macro_world("w", "00000000000000000000000000000002")
        self.assertNotEqual(a.road_edges, b.road_edges)
        self.assertEqual(
            [(n["node_id"], n["x"], n["z"]) for n in a.road_nodes],
            [(n["node_id"], n["x"], n["z"]) for n in b.road_nodes],
        )

    def test_MAC003_catalog_version_provenance_and_hash_mismatch(self):
        a = generate_macro_world("w", SEED)
        b = generate_macro_world("w", SEED, authored_catalog_version="future")
        self.assertNotEqual(a.canonical_model_hash, b.canonical_model_hash)
        with self.assertRaises(MacroGenerationError) as error:
            generate_macro_world("w", SEED, authored_catalog_hash="0" * 64)
        self.assertEqual(error.exception.code, "AUTHORED_CATALOG_HASH_MISMATCH")

    def test_MAC004_directional_districts_and_south_exit(self):
        model = generate_macro_world("w", SEED)
        self.assertEqual(
            {(d["family"], d["conceptual_side"]) for d in model.districts},
            {("residential", "west"), ("commercial", "east"), ("industrial", "north")},
        )
        self.assertEqual(len(model.expansion_anchors), 1)
        self.assertTrue(model.expansion_anchors[0]["continuation"])

    def test_MAC005_required_district_connectivity_and_alternate_route(self):
        model = generate_macro_world("w", SEED)
        graph = {node["node_id"]: set() for node in model.road_nodes}
        for edge in model.road_edges:
            graph[edge["start_node_id"]].add(edge["end_node_id"])
            graph[edge["end_node_id"]].add(edge["start_node_id"])
        seen = set()
        todo = [model.districts[0]["anchor_id"]]
        while todo:
            node = todo.pop()
            if node not in seen:
                seen.add(node)
                todo.extend(graph[node] - seen)
        self.assertTrue(all(district["anchor_id"] in seen for district in model.districts))
        core = {district["anchor_id"] for district in model.districts}
        core_edges = [edge for edge in model.road_edges
                      if edge["start_node_id"] in core and edge["end_node_id"] in core]
        self.assertGreaterEqual(len(core_edges), len(core))

    def test_MAC006_road_access(self):
        model = generate_macro_world("w", SEED)
        self.assertTrue(all(node["connected_edge_ids"] for node in model.road_nodes))

    def test_MAC007_hard_conflict_fails_closed(self):
        anchors, _, version, catalog_hash = sample_authored_catalog()
        blocked = RouteConstraint(
            "blocked", "anchor_residential_west", "anchor_commercial_east", True, False
        )
        with self.assertRaises(MacroGenerationError) as error:
            generate_macro_world(
                "w", SEED, anchors=anchors, constraints=(blocked,),
                authored_catalog_version=version,
                authored_catalog_hash=None,
            )
        self.assertEqual(error.exception.code, "HARD_ROUTE_CONSTRAINT_CONFLICT")

    def test_MAC008_soft_constraint_alternative_is_deterministic_and_recorded(self):
        anchors, constraints, version, _ = sample_authored_catalog()
        soft = RouteConstraint(
            "soft_alternative", "anchor_commercial_east", "anchor_industrial_north",
            hard=False, allowed=False, priority=2,
        )
        model = generate_macro_world(
            "w", SEED, anchors=anchors, constraints=constraints + (soft,),
            authored_catalog_version=version,
        )
        resolved = next(item for item in model.protected_constraints
                        if item["constraint_id"] == "soft_alternative")
        self.assertEqual(resolved["resolution"], "alternate_path")
        self.assertGreaterEqual(len(resolved["resolved_edge_ids"]), 2)
        self.assertEqual(
            model.canonical_model_hash,
            generate_macro_world(
                "w", SEED, anchors=anchors, constraints=constraints + (soft,),
                authored_catalog_version=version,
            ).canonical_model_hash,
        )

    def test_MAC009_catalog_insertion_order_independent(self):
        anchors, constraints, version, catalog_hash = sample_authored_catalog()
        a = generate_macro_world(
            "w", SEED, anchors=anchors, constraints=constraints,
            authored_catalog_version=version, authored_catalog_hash=catalog_hash,
        )
        b = generate_macro_world(
            "w", SEED, anchors=tuple(reversed(anchors)),
            constraints=tuple(reversed(constraints)),
            authored_catalog_version=version, authored_catalog_hash=catalog_hash,
        )
        self.assertEqual(a.canonical_model_hash, b.canonical_model_hash)

    def test_MAC010_named_streams_are_isolated(self):
        district = stream_state(SEED, "g", "c", "district_macro")
        _ = stream_state(SEED, "g", "c", "road_topology")
        self.assertEqual(district, stream_state(SEED, "g", "c", "district_macro"))

    def test_MAC011_graph_hash_endpoints_and_adjacency(self):
        validate_model(generate_macro_world("w", SEED))

    def test_MAC012_global_roads_clip_without_gaps_or_duplicate_ownership(self):
        model = generate_macro_world("w", SEED)
        for edge in model.road_edges:
            for segment_index, (start, end) in enumerate(zip(edge["points"], edge["points"][1:])):
                pieces = split_segment_geometry(
                    edge["edge_id"], segment_index, tuple(start), tuple(end), 4, 4
                )
                self.assertTrue(pieces)
                self.assertAlmostEqual(pieces[0]["t0"], 0.0)
                self.assertAlmostEqual(pieces[-1]["t1"], 1.0)
                self.assertTrue(all(piece["t1"] > piece["t0"] for piece in pieces))
                for left, right in zip(pieces, pieces[1:]):
                    self.assertAlmostEqual(left["t1"], right["t0"])
                    self.assertEqual(left["end"], right["start"])
                self.assertEqual([piece["piece_index"] for piece in pieces], list(range(len(pieces))))
                self.assertEqual(
                    len({(piece["piece_index"], piece["chunk"]) for piece in pieces}),
                    len(pieces),
                )

    def test_MAC013_chunk_request_order_preserves_seam_connectors(self):
        model = generate_macro_world("w", SEED)

        def clipped(edges):
            output = []
            for edge in edges:
                for segment_index, (start, end) in enumerate(zip(edge["points"], edge["points"][1:])):
                    output.extend(split_segment_geometry(
                        edge["edge_id"], segment_index, tuple(start), tuple(end), 4, 4
                    ))
            return sorted(output, key=lambda p: (
                p["road_id"], p["segment_index"], p["piece_index"]
            ))

        forward = clipped(model.road_edges)
        reverse = clipped(tuple(reversed(model.road_edges)))
        self.assertEqual(canonical_json(forward), canonical_json(reverse))
        by_road_segment = {}
        for piece in forward:
            by_road_segment.setdefault((piece["road_id"], piece["segment_index"]), []).append(piece)
        for edge in model.road_edges:
            for index in range(len(edge["points"]) - 2):
                left = by_road_segment[(edge["edge_id"], index)][-1]
                right = by_road_segment[(edge["edge_id"], index + 1)][0]
                self.assertEqual(left["end"], right["start"])
                self.assertTrue(left["end_connectors"])
                self.assertEqual(left["end_connectors"], right["start_connectors"])

    def test_MAC014_retry_equivalence(self):
        self.assertEqual(
            generate_macro_world("w", SEED).canonical_model_hash,
            generate_macro_world("w", SEED).canonical_model_hash,
        )

    def test_MAC015_stored_macro_snapshot_is_not_mutated_by_regeneration(self):
        original = generate_macro_world("w", SEED)
        stored_bytes = serialize_macro_snapshot(original)
        stored_digest = original.canonical_model_hash
        generate_macro_world("w", "00000000000000000000000000000002")
        restored = restore_macro_snapshot(stored_bytes)
        self.assertEqual(restored.canonical_model_hash, stored_digest)
        self.assertEqual(serialize_macro_snapshot(restored), stored_bytes)

    def test_MAC016_canonical_hash_detects_model_mutation(self):
        model = generate_macro_world("w", SEED)
        with self.assertRaises(MacroGenerationError) as error:
            validate_model(dataclasses.replace(model, world_id="tampered"))
        self.assertEqual(error.exception.code, "MACRO_HASH_MISMATCH")

    def test_macro_snapshot_rejects_noncanonical_and_corrupt_records(self):
        record = serialize_macro_snapshot(generate_macro_world("w", SEED))
        with self.assertRaises(MacroGenerationError):
            restore_macro_snapshot(record + b"\n")
        envelope = json.loads(record)
        envelope["model"]["world_id"] = "tampered"
        with self.assertRaises(MacroGenerationError):
            restore_macro_snapshot(canonical_json(envelope))

    def test_macro_snapshot_rejects_unsupported_schema(self):
        envelope = {"macro_schema_version": 99, "model": {}}
        with self.assertRaises(MacroGenerationError) as error:
            restore_macro_snapshot(canonical_json(envelope))
        self.assertEqual(error.exception.code, "UNSUPPORTED_MACRO_SCHEMA")

    def test_MAC019_content_catalog_resolves_landmark_archetypes(self):
        landmark = {"landmark_id": "landmark_municipal_hall", "district_id": "district_commercial",
                    "archetype_id": "building.municipal_hall", "x": 8.0, "z": 1.5}
        model = generate_macro_world("w", SEED, landmarks=(landmark,))
        validate_content_catalog_references(model, "catalog_v1", ["building.municipal_hall"])
        with self.assertRaises(MacroGenerationError) as error:
            validate_content_catalog_references(model, "wrong_version", ["building.municipal_hall"])
        self.assertEqual(error.exception.code, "CONTENT_CATALOG_VERSION_MISMATCH")
        with self.assertRaises(MacroGenerationError) as error:
            validate_content_catalog_references(model, "catalog_v1", ["building.market"])
        self.assertEqual(error.exception.code, "UNKNOWN_LANDMARK_ARCHETYPE")
        with self.assertRaises(MacroGenerationError) as error:
            validate_content_catalog_references(model, "catalog_v1", ["building.market", "building.market"])
        self.assertEqual(error.exception.code, "INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")

    def test_MAC017_landmarks_are_canonical_and_validated(self):
        landmark = {"landmark_id": "landmark_municipal_hall", "district_id": "district_commercial",
                    "archetype_id": "building.municipal_hall", "x": 8.0, "z": 1.5}
        landmark_b = {"landmark_id": "landmark_market", "district_id": "district_commercial",
                      "archetype_id": "building.market", "x": 7.5, "z": 2.0}
        model = generate_macro_world("w", SEED, landmarks=(landmark, landmark_b))
        self.assertEqual(model.macro_schema_version, 2)
        self.assertEqual(model.landmark_anchors, (landmark_b, landmark))
        reverse = generate_macro_world("w", SEED, landmarks=(landmark_b, landmark))
        self.assertEqual(model.canonical_model_hash, reverse.canonical_model_hash)
        with self.assertRaises(MacroGenerationError) as error:
            generate_macro_world("w", SEED, landmarks=(
                landmark, {**landmark, "district_id": "missing_district", "landmark_id": "landmark_bad"}))
        self.assertEqual(error.exception.code, "INVALID_LANDMARK_REFERENCE")
        with self.assertRaises(MacroGenerationError) as error:
            generate_macro_world("w", SEED, landmarks=(landmark, landmark))
        self.assertEqual(error.exception.code, "NONCANONICAL_LANDMARK_ORDER")

    def test_MAC018_v1_snapshot_migrates_to_v2(self):
        import hashlib
        model = generate_macro_world("w", SEED)
        legacy = dataclasses.asdict(model)
        legacy["macro_schema_version"] = 1
        legacy["landmark_anchors"] = []
        legacy.pop("canonical_model_hash")
        legacy["canonical_model_hash"] = hashlib.sha256(canonical_json(legacy)).hexdigest()
        record = canonical_json({"macro_schema_version": 1, "model": legacy})
        restored = restore_macro_snapshot(record)
        self.assertEqual(restored.macro_schema_version, 2)
        self.assertEqual(restored.landmark_anchors, ())
        self.assertEqual(serialize_macro_snapshot(restored),
                         canonical_json({"macro_schema_version": 2, "model": dataclasses.asdict(restored)}))


    def test_MAC020_secondary_district_families_attach_to_connected_macro_graph(self):
        anchors, constraints, version, _ = sample_authored_catalog()
        secondary = (
            Anchor("anchor_medical", "district_medical", "medical", -12, -8, "southwest"),
            Anchor("anchor_military", "district_military", "military", 12, -8, "southeast"),
            Anchor("anchor_outskirts", "district_outskirts", "outskirts", 0, 16, "north"),
        )
        model = generate_macro_world("w-six", SEED, anchors=anchors + secondary,
                                     constraints=constraints, authored_catalog_version=version)
        self.assertEqual({item["family"] for item in model.districts},
                         {"residential", "commercial", "industrial", "medical", "military", "outskirts"})
        validate_model(model)
        adjacency = {node["node_id"]: node["connected_edge_ids"] for node in model.road_nodes}
        for district in model.districts:
            self.assertTrue(adjacency[district["anchor_id"]])
        self.assertTrue(any(edge["road_class"] == "district_connector" for edge in model.road_edges))

    def test_invalid_seed_rejected(self):
        with self.assertRaises(MacroGenerationError):
            generate_macro_world("w", "bad")


    def test_DB17_provisional_scale_profiles_preserve_topology_and_single_landmark_ownership(self):
        base_anchors, constraints, catalog_version, _ = sample_authored_catalog()
        profiles = (
            ("small", 1, 1),
            ("medium", 2, 2),
            ("large", 3, 3),
        )
        topology_signatures = []
        for name, scale, landmark_count in profiles:
            anchors = tuple(dataclasses.replace(anchor, x=anchor.x * scale, z=anchor.z * scale)
                            for anchor in base_anchors)
            landmarks = tuple({
                "landmark_id": f"fixture_{name}_landmark_{index:02d}",
                "district_id": "district_commercial",
                "archetype_id": "fixture.landmark",
                "x": 8 * scale,
                "z": (index + 1) * scale,
            } for index in range(landmark_count))
            model = generate_macro_world(
                f"db17-{name}", SEED, anchors=anchors, constraints=constraints,
                authored_catalog_version=catalog_version, landmarks=landmarks,
            )
            repeated = generate_macro_world(
                f"db17-{name}", SEED, anchors=anchors, constraints=constraints,
                authored_catalog_version=catalog_version, landmarks=landmarks,
            )
            validate_model(model)
            self.assertEqual(model.canonical_model_hash, repeated.canonical_model_hash, name)
            self.assertEqual(len(model.landmark_anchors), landmark_count)
            topology_signatures.append(tuple(
                (edge["edge_id"], edge["start_node_id"], edge["end_node_id"])
                for edge in model.road_edges
            ))
            width = depth = 4.0 * scale
            ownership = {item["landmark_id"]: 0 for item in landmarks}
            for chunk_x in range(1, 4):
                for chunk_z in range(-1, 2):
                    descriptor = generate_chunk_descriptor(
                        model, ChunkKey(chunk_x, chunk_z), width, depth
                    )
                    for item in descriptor["landmark_descriptors"]:
                        ownership[item["landmark_id"]] += 1
            self.assertTrue(all(count == 1 for count in ownership.values()), name)
        self.assertEqual(topology_signatures[0], topology_signatures[1])
        self.assertEqual(topology_signatures[1], topology_signatures[2])


if __name__ == "__main__":
    unittest.main(verbosity=2)
