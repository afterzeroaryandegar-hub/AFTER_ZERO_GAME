import copy
import unittest

from p2_district_composer import compose_district, validate_composition
from p2_macro_world import MacroGenerationError

SEED = "00000000000000000000000000000001"


class P2DistrictComposerTests(unittest.TestCase):
    def setUp(self):
        self.sites = [
            {
                "site_id": "site_hospital",
                "district_id": "district_medical",
                "family": "medical",
                "position": [12.0, 4.0],
                "content_options": [
                    {"id": "building.clinic", "weight": 2},
                    {"id": "building.hospital", "weight": 1},
                ],
            },
            {
                "site_id": "site_pharmacy",
                "district_id": "district_medical",
                "family": "medical",
                "position": [16.0, 5.0],
                "content_options": [
                    {"id": "building.pharmacy", "weight": 1},
                    {"id": "building.clinic", "weight": 1},
                ],
            },
        ]

    def test_seeded_composition_is_repeatable_and_canonical(self):
        first = compose_district(SEED, "macro_ref_v1", "catalog_v1",
                                 "district_medical", "medical", self.sites)
        second = compose_district(SEED, "macro_ref_v1", "catalog_v1",
                                  "district_medical", "medical", list(reversed(self.sites)))
        self.assertEqual(first, second)
        self.assertEqual([p["site_id"] for p in first["placements"]],
                         ["site_hospital", "site_pharmacy"])
        validate_composition(first)

    def test_seed_changes_local_content_choice_without_changing_site_identity(self):
        site = [{
            "site_id": "site_a", "district_id": "district_medical", "family": "medical",
            "position": [1.0, 2.0],
            "content_options": [
                {"id": "building.clinic", "weight": 1},
                {"id": "building.hospital", "weight": 1},
            ],
        }]
        first = compose_district(SEED, "macro_ref_v1", "catalog_v1", "district_medical", "medical", site)
        changed = compose_district(
            "00000000000000000000000000000004", "macro_ref_v1", "catalog_v1",
            "district_medical", "medical", site,
        )
        self.assertNotEqual(first["placements"][0]["archetype_id"], changed["placements"][0]["archetype_id"])
        self.assertEqual(first["placements"][0]["placement_id"], changed["placements"][0]["placement_id"])

    def test_placement_identity_is_seed_independent_and_scope_preserving(self):
        first = compose_district(SEED, "macro_ref_v1", "catalog_v1",
                                 "district_medical", "medical", self.sites)
        second = compose_district("00000000000000000000000000000002", "macro_ref_v1", "catalog_v1",
                                  "district_medical", "medical", self.sites)
        self.assertEqual(
            [p["placement_id"] for p in first["placements"]],
            [p["placement_id"] for p in second["placements"]],
        )
        self.assertTrue(all(p["district_id"] == "district_medical" and p["family"] == "medical"
                            for p in first["placements"]))

    def test_invalid_site_scope_duplicate_ids_and_unknown_family_fail_closed(self):
        bad_scope = copy.deepcopy(self.sites)
        bad_scope[0]["district_id"] = "district_other"
        with self.assertRaises(MacroGenerationError):
            compose_district(SEED, "g1", "c1", "district_medical", "medical", bad_scope)
        duplicate = self.sites + [copy.deepcopy(self.sites[0])]
        with self.assertRaises(MacroGenerationError):
            compose_district(SEED, "g1", "c1", "district_medical", "medical", duplicate)
        with self.assertRaises(MacroGenerationError):
            compose_district(SEED, "g1", "c1", "district_unknown", "unknown", [])

    def test_invalid_weighted_options_and_nonfinite_position_fail_closed(self):
        bad_options = copy.deepcopy(self.sites)
        bad_options[0]["content_options"] = [{"id": "building.x", "weight": 0}]
        with self.assertRaises(MacroGenerationError):
            compose_district(SEED, "g1", "c1", "district_medical", "medical", bad_options)
        bad_position = copy.deepcopy(self.sites)
        bad_position[0]["position"][0] = float("nan")
        with self.assertRaises(MacroGenerationError):
            compose_district(SEED, "g1", "c1", "district_medical", "medical", bad_position)

    def test_composition_hash_detects_tampering(self):
        result = compose_district(SEED, "macro_ref_v1", "catalog_v1",
                                  "district_medical", "medical", self.sites)
        result["placements"][0]["archetype_id"] = "building.unapproved"
        with self.assertRaises(MacroGenerationError) as error:
            validate_composition(result)
        self.assertEqual(error.exception.code, "DISTRICT_COMPOSITION_HASH_MISMATCH")


if __name__ == "__main__":
    unittest.main(verbosity=2)
