import copy
import unittest

from p2_district_local_street_generator import (
    _polygon_inside_polygon as _local_polygon_inside_polygon,
    _valid_polygon as _local_valid_polygon,
)
from p2_district_site_generator import (
    _point_in_polygon_closed, _polygon_inside_polygon, _valid_polygon, generate_candidate_sites, validate_generation,
)
from p2_macro_world import MacroGenerationError, generate_macro_world, sample_authored_catalog

SEED = "00000000000000000000000000000001"


class P2DistrictSiteGeneratorTests(unittest.TestCase):
    def setUp(self):
        anchors, constraints, version, _ = sample_authored_catalog()
        self.model = generate_macro_world("world_sites", SEED, "macro_ref_v1", "catalog_v1",
                                          anchors, constraints, version)
        self.catalog = {"catalog_version": "catalog_v1", "archetype_ids": ["building.home", "building.shop"]}
        self.regions = [{
            "district_id": "district_residential", "family": "residential",
            "polygon": [[-20.0, -20.0], [20.0, -20.0], [20.0, 20.0], [-20.0, 20.0]],
            "content_options": [{"id": "building.home", "weight": 3}, {"id": "building.shop", "weight": 1}],
        }]

    def test_geometry_derived_sites_are_repeatable_and_inside_authored_polygon(self):
        first = generate_candidate_sites(self.model, self.catalog, self.regions, 2.0, 1.0, 1.0, 1000)
        second = generate_candidate_sites(self.model, self.catalog, list(reversed(self.regions)), 2.0, 1.0, 1.0, 1000)
        self.assertEqual(first, second)
        validate_generation(first, self.model, self.catalog, self.regions)
        self.assertTrue(first["candidate_sites"])
        polygon = self.regions[0]["polygon"]
        for site in first["candidate_sites"]:
            x, z = site["position"]
            self.assertGreaterEqual(x, -20.0)
            self.assertLessEqual(x, 20.0)
            self.assertGreaterEqual(z, -20.0)
            self.assertLessEqual(z, 20.0)

    def test_generated_local_street_corridors_have_the_authored_width_and_area(self):
        from types import SimpleNamespace
        from p2_district_local_street_generator import generate_local_streets

        model = SimpleNamespace(
            road_edges=[{"edge_id": "road_horizontal", "points": [[0.0, 0.0], [20.0, 0.0]]}],
            canonical_model_hash="a" * 64,
        )
        regions = [{
            "district_id": "district_fixture",
            "polygon": [[-5.0, -15.0], [25.0, -15.0], [25.0, 15.0], [-5.0, 15.0]],
        }]
        generated = generate_local_streets(model, regions, 10.0, 5.0, 4.0, 8)
        self.assertEqual(generated["local_street_generation_version"], 2)
        self.assertEqual(len(generated["local_streets"]), 4)
        for street in generated["local_streets"]:
            corridor = street["corridor_polygon"]
            width = ((corridor[1][0] - corridor[0][0]) ** 2
                     + (corridor[1][1] - corridor[0][1]) ** 2) ** 0.5
            length = ((corridor[2][0] - corridor[1][0]) ** 2
                      + (corridor[2][1] - corridor[1][1]) ** 2) ** 0.5
            self.assertAlmostEqual(width, 4.0)
            self.assertAlmostEqual(length, 5.0)
            self.assertTrue(_local_polygon_inside_polygon(corridor, regions[0]["polygon"]))

    def test_local_street_generator_rejects_malformed_and_self_intersecting_regions(self):
        from types import SimpleNamespace
        from p2_district_local_street_generator import generate_local_streets

        model = SimpleNamespace(
            road_edges=[{"edge_id": "road_horizontal", "points": [[0.0, 0.0], [20.0, 0.0]]}],
            canonical_model_hash="a" * 64,
        )
        with self.assertRaises(MacroGenerationError):
            generate_local_streets(model, [{"district_id": "bad", "polygon": "not-a-polygon"}], 10.0, 5.0, 4.0, 8)
        self_intersecting = [[0.0, 0.0], [6.0, 6.0], [6.0, 0.0], [0.0, 6.0]]
        with self.assertRaises(MacroGenerationError):
            generate_local_streets(model, [{"district_id": "bad", "polygon": self_intersecting}], 10.0, 5.0, 4.0, 8)
        adjacent_backtracking = [[0.0, 0.0], [4.0, 0.0], [2.0, 0.0],
                                 [4.0, 4.0], [0.0, 4.0]]
        with self.assertRaises(MacroGenerationError):
            generate_local_streets(model, [{"district_id": "bad", "polygon": adjacent_backtracking}], 10.0, 5.0, 4.0, 8)
        self.assertFalse(_local_valid_polygon(adjacent_backtracking))
        self_touching = [[0.0, 0.0], [4.0, 0.0], [2.0, 2.0],
                         [4.0, 4.0], [0.0, 4.0], [2.0, 2.0]]
        with self.assertRaises(MacroGenerationError):
            generate_local_streets(model, [{"district_id": "bad", "polygon": self_touching}], 10.0, 5.0, 4.0, 8)
        self.assertFalse(_local_valid_polygon(self_touching))

    def test_local_street_corridor_containment_rejects_concave_notch_crossing(self):
        concave = [[0.0, 0.0], [6.0, 0.0], [6.0, 6.0], [4.0, 6.0],
                   [4.0, 2.0], [2.0, 2.0], [2.0, 6.0], [0.0, 6.0]]
        crossing = [[1.0, 3.0], [5.0, 3.0], [5.0, 5.0], [1.0, 5.0]]
        self.assertTrue(all(_point_in_polygon_closed(tuple(point), concave) for point in crossing))
        self.assertFalse(_local_polygon_inside_polygon(crossing, concave))
        contained = [[0.5, 3.0], [1.5, 3.0], [1.5, 5.0], [0.5, 5.0]]
        self.assertTrue(_local_polygon_inside_polygon(contained, concave))

    def test_parcel_containment_rejects_concave_notch_crossing_with_all_corners_inside(self):
        # A U-shaped region: all four parcel corners lie in its arms, but the
        # parcel's top/bottom edges cross the excluded notch between the arms.
        concave = [[0.0, 0.0], [6.0, 0.0], [6.0, 6.0], [4.0, 6.0],
                   [4.0, 2.0], [2.0, 2.0], [2.0, 6.0], [0.0, 6.0]]
        crossing = [[1.0, 3.0], [5.0, 3.0], [5.0, 5.0], [1.0, 5.0]]
        self.assertTrue(all(_point_in_polygon_closed(tuple(point), concave) for point in crossing))
        self.assertFalse(_polygon_inside_polygon(crossing, concave))
        contained = [[0.5, 3.0], [1.5, 3.0], [1.5, 5.0], [0.5, 5.0]]
        self.assertTrue(_polygon_inside_polygon(contained, concave))

    def test_explicit_spacing_changes_site_set(self):
        dense = generate_candidate_sites(self.model, self.catalog, self.regions, 2.0, 1.0, 1.0, 1000)
        sparse = generate_candidate_sites(self.model, self.catalog, self.regions, 4.0, 1.0, 1.0, 1000)
        self.assertNotEqual([s["site_id"] for s in dense["candidate_sites"]],
                            [s["site_id"] for s in sparse["candidate_sites"]])

    def test_bad_catalog_region_and_dimensions_fail_closed(self):
        with self.assertRaises(MacroGenerationError):
            generate_candidate_sites(self.model, dict(self.catalog, catalog_version="wrong"),
                                     self.regions, 2.0, 1.0, 1.0, 1000)
        bad_region = copy.deepcopy(self.regions)
        bad_region[0]["district_id"] = "district_unknown"
        with self.assertRaises(MacroGenerationError):
            generate_candidate_sites(self.model, self.catalog, bad_region, 2.0, 1.0, 1.0, 1000)
        with self.assertRaises(MacroGenerationError):
            generate_candidate_sites(self.model, self.catalog, self.regions, 0.0, 1.0, 1.0, 1000)

    def test_self_intersecting_polygon_and_duplicate_content_options_fail_closed(self):
        bad_polygon = copy.deepcopy(self.regions)
        bad_polygon[0]["polygon"] = [[-20.0, -20.0], [20.0, 20.0], [20.0, -20.0], [-20.0, 20.0]]
        with self.assertRaises(MacroGenerationError):
            generate_candidate_sites(self.model, self.catalog, bad_polygon, 2.0, 1.0, 1.0, 1000)
        bad_options = copy.deepcopy(self.regions)
        bad_options[0]["content_options"].append(dict(bad_options[0]["content_options"][0]))
        with self.assertRaises(MacroGenerationError):
            generate_candidate_sites(self.model, self.catalog, bad_options, 2.0, 1.0, 1.0, 1000)

    def test_polygon_validator_rejects_non_adjacent_vertex_touch_and_adjacent_backtracking(self):
        self_touching = [[0.0, 0.0], [4.0, 0.0], [2.0, 2.0],
                         [4.0, 4.0], [0.0, 4.0], [2.0, 2.0]]
        adjacent_backtracking = [[0.0, 0.0], [4.0, 0.0], [2.0, 0.0],
                                 [4.0, 4.0], [0.0, 4.0]]
        self.assertFalse(_valid_polygon(self_touching))
        self.assertFalse(_valid_polygon(adjacent_backtracking))

    def test_explicit_site_budget_is_enforced(self):
        with self.assertRaises(MacroGenerationError):
            generate_candidate_sites(self.model, self.catalog, self.regions, 2.0, 1.0, 1.0, 1)

    def test_rehashed_site_forgery_fails_derivation_check(self):
        result = generate_candidate_sites(self.model, self.catalog, self.regions, 2.0, 1.0, 1.0, 1000)
        forged = copy.deepcopy(result)
        forged["candidate_sites"][0]["position"][0] += 0.25
        from p2_macro_world import canonical_json
        import hashlib
        forged["site_generation_hash"] = hashlib.sha256(canonical_json(
            {k: v for k, v in forged.items() if k != "site_generation_hash"}
        )).hexdigest()
        with self.assertRaises(MacroGenerationError):
            validate_generation(forged, self.model, self.catalog, self.regions)


if __name__ == "__main__":
    unittest.main(verbosity=2)
