"""Macro-to-district composition bridge for explicit authored landmark sites."""
from __future__ import annotations

import hashlib
from typing import Any

from p2_district_composer import compose_district, validate_composition
from p2_macro_world import MacroGenerationError, canonical_json, validate_macro_model

WORLD_COMPOSITION_VERSION = 1


def compose_authored_landmarks(macro_model: dict[str, Any], content_catalog: dict[str, Any]) -> dict[str, Any]:
    validate_macro_model(macro_model)
    catalog_version = content_catalog.get("catalog_version")
    archetype_ids = content_catalog.get("archetype_ids")
    if catalog_version != macro_model.get("content_catalog_version") or not isinstance(archetype_ids, list):
        raise MacroGenerationError("CONTENT_CATALOG_VERSION_MISMATCH")
    if any(not isinstance(item, str) or not item for item in archetype_ids) or len(set(archetype_ids)) != len(archetype_ids):
        raise MacroGenerationError("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
    allowed = set(archetype_ids)
    districts = {item["district_id"]: item["family"] for item in macro_model.get("districts", [])}
    grouped: dict[str, dict[str, Any]] = {}
    for landmark in macro_model.get("landmark_anchors", []):
        district_id = landmark["district_id"]
        archetype_id = landmark["archetype_id"]
        if district_id not in districts or archetype_id not in allowed:
            raise MacroGenerationError("AUTHORED_LANDMARK_CONTENT_UNRESOLVED",
                                       (landmark.get("landmark_id", ""), archetype_id))
        entry = grouped.setdefault(district_id, {"family": districts[district_id], "sites": []})
        entry["sites"].append({
            "site_id": landmark["landmark_id"],
            "district_id": district_id,
            "family": districts[district_id],
            "position": [float(landmark["x"]), float(landmark["z"])],
            "content_options": [{"id": archetype_id, "weight": 1}],
        })
    compositions = []
    for district_id in sorted(grouped):
        entry = grouped[district_id]
        result = compose_district(
            macro_model["world_seed"], macro_model["generator_version"], catalog_version,
            district_id, entry["family"], entry["sites"],
        )
        validate_composition(result)
        if any(item["archetype_id"] not in allowed for item in result["placements"]):
            raise MacroGenerationError("COMPOSED_ARCHETYPE_UNRESOLVED")
        compositions.append(result)
    result = {
        "world_composition_version": WORLD_COMPOSITION_VERSION,
        "world_id": macro_model["world_id"],
        "macro_model_hash": macro_model["canonical_model_hash"],
        "content_catalog_version": catalog_version,
        "district_compositions": compositions,
    }
    result["world_composition_hash"] = hashlib.sha256(canonical_json(result)).hexdigest()
    return result


def validate_world_composition(
    composition: dict[str, Any], macro_model: dict[str, Any], content_catalog: dict[str, Any]
) -> None:
    base = dict(composition)
    digest = base.pop("world_composition_hash", None)
    if not isinstance(digest, str) or len(digest) != 64 or hashlib.sha256(canonical_json(base)).hexdigest() != digest:
        raise MacroGenerationError("WORLD_COMPOSITION_HASH_MISMATCH")
    if type(composition.get("world_composition_version")) is not int or composition["world_composition_version"] != WORLD_COMPOSITION_VERSION:
        raise MacroGenerationError("UNSUPPORTED_WORLD_COMPOSITION_VERSION")
    if composition.get("world_id") != macro_model.get("world_id") or composition.get("macro_model_hash") != macro_model.get("canonical_model_hash"):
        raise MacroGenerationError("WORLD_COMPOSITION_MACRO_MISMATCH")
    expected = compose_authored_landmarks(macro_model, content_catalog)
    if canonical_json(expected) != canonical_json(composition):
        raise MacroGenerationError("WORLD_COMPOSITION_DERIVATION_MISMATCH")
