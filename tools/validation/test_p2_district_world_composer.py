import copy
import dataclasses
import hashlib
import unittest

from p2_district_world_composer import compose_authored_landmarks, validate_world_composition
from p2_macro_world import (
    Anchor, MacroGenerationError, RouteConstraint, canonical_json,
    generate_macro_world, sample_authored_catalog,
)

SEED = "00000000000000000000000000000001"


class P2DistrictWorldComposerTests(unittest.TestCase):
    def setUp(self):
        anchors, constraints, authored_version, _ = sample_authored_catalog()
        self.model = generate_macro_world(
            "world_fixture", SEED, "macro_ref_v1", "catalog_v1",
            anchors, constraints, authored_version,
            landmarks=(
                {"landmark_id": "landmark_clinic", "district_id": "district_residential",
                 "archetype_id": "building.clinic", "x": -7.0, "z": 1.0},
                {"landmark_id": "landmark_store", "district_id": "district_commercial",
                 "archetype_id": "building.store", "x": 7.0, "z": 1.0},
            ),
        )
        self.catalog = {"catalog_version": "catalog_v1",
                        "archetype_ids": ["building.clinic", "building.store"]}

    def test_authored_landmarks_compose_and_validate_against_exact_macro_and_catalog(self):
        result = compose_authored_landmarks(self.model, self.catalog)
        validate_world_composition(result, self.model, self.catalog)
        self.assertEqual([item["district_id"] for item in result["district_compositions"]],
                         ["district_commercial", "district_residential"])
        self.assertEqual(sum(len(item["placements"]) for item in result["district_compositions"]), 2)

    def test_catalog_mismatch_fails_closed(self):
        bad = dict(self.catalog, catalog_version="catalog_other")
        with self.assertRaises(MacroGenerationError):
            compose_authored_landmarks(self.model, bad)

    def test_unresolved_archetype_fails_closed(self):
        bad = dict(self.catalog, archetype_ids=["building.clinic"])
        with self.assertRaises(MacroGenerationError):
            compose_authored_landmarks(self.model, bad)

    def test_tampering_and_macro_substitution_fail_closed(self):
        result = compose_authored_landmarks(self.model, self.catalog)
        forged = copy.deepcopy(result)
        forged["district_compositions"][0]["district_id"] = "forged"
        forged["world_composition_hash"] = hashlib.sha256(canonical_json(
            {k: v for k, v in forged.items() if k != "world_composition_hash"}
        )).hexdigest()
        with self.assertRaises(MacroGenerationError):
            validate_world_composition(forged, self.model, self.catalog)


if __name__ == "__main__":
    unittest.main(verbosity=2)
