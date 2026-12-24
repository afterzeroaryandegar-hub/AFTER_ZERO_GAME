"""Macro-to-district composition bridge for explicit authored landmark sites."""
from __future__ import annotations

import dataclasses
from copy import deepcopy
import hashlib
from typing import Any

from p2_district_composer import compose_district, validate_composition
from p2_macro_world import MacroGenerationError, canonical_json, validate_model

WORLD_COMPOSITION_VERSION = 2


def compose_authored_landmarks(macro_model: Any, content_catalog: dict[str, Any]) -> dict[str, Any]:
    validate_model(macro_model)
    catalog_version = content_catalog.get("catalog_version")
    archetype_ids = content_catalog.get("archetype_ids")
    if catalog_version != macro_model.content_catalog_version or not isinstance(archetype_ids, list):
        raise MacroGenerationError("CONTENT_CATALOG_VERSION_MISMATCH")
    if any(not isinstance(item, str) or not item for item in archetype_ids) or len(set(archetype_ids)) != len(archetype_ids):
        raise MacroGenerationError("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
    allowed = set(archetype_ids)
    districts = {item["district_id"]: item["family"] for item in macro_model.districts}
    grouped: dict[str, dict[str, Any]] = {}
    for landmark in macro_model.landmark_anchors:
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
            macro_model.world_seed, macro_model.generator_version, catalog_version,
            district_id, entry["family"], entry["sites"],
        )
        validate_composition(result)
        if any(item["archetype_id"] not in allowed for item in result["placements"]):
            raise MacroGenerationError("COMPOSED_ARCHETYPE_UNRESOLVED")
        compositions.append(result)
    result = {
        "world_composition_version": WORLD_COMPOSITION_VERSION,
        "world_id": macro_model.world_id,
        "macro_model_hash": macro_model.canonical_model_hash,
        "content_catalog_version": catalog_version,
        "district_compositions": compositions,
    }
    result["world_composition_hash"] = hashlib.sha256(canonical_json(result)).hexdigest()
    return result


def validate_world_composition(
    composition: dict[str, Any], macro_model: Any, content_catalog: dict[str, Any]
) -> None:
    base = dict(composition)
    digest = base.pop("world_composition_hash", None)
    if not isinstance(digest, str) or len(digest) != 64 or hashlib.sha256(canonical_json(base)).hexdigest() != digest:
        raise MacroGenerationError("WORLD_COMPOSITION_HASH_MISMATCH")
    if type(composition.get("world_composition_version")) is not int or composition["world_composition_version"] != WORLD_COMPOSITION_VERSION:
        raise MacroGenerationError("UNSUPPORTED_WORLD_COMPOSITION_VERSION")
    if composition.get("world_id") != macro_model.world_id or composition.get("macro_model_hash") != macro_model.canonical_model_hash:
        raise MacroGenerationError("WORLD_COMPOSITION_MACRO_MISMATCH")
    expected = compose_authored_landmarks(macro_model, content_catalog)
    if canonical_json(expected) != canonical_json(composition):
        raise MacroGenerationError("WORLD_COMPOSITION_DERIVATION_MISMATCH")



def compose_candidate_sites(
    macro_model: Any, content_catalog: dict[str, Any], site_generation: dict[str, Any],
    district_regions: list[dict[str, Any]],
) -> dict[str, Any]:
    validate_model(macro_model)
    from p2_district_site_generator import validate_generation
    validate_generation(site_generation, macro_model, content_catalog, district_regions)
    site_base = dict(site_generation)
    site_digest = site_base.pop("site_generation_hash", None)
    if (not isinstance(site_digest, str) or len(site_digest) != 64
            or hashlib.sha256(canonical_json(site_base)).hexdigest() != site_digest):
        raise MacroGenerationError("DISTRICT_SITE_GENERATION_HASH_MISMATCH")
    if (site_generation.get("world_id") != macro_model.world_id
            or site_generation.get("macro_model_hash") != macro_model.canonical_model_hash):
        raise MacroGenerationError("DISTRICT_SITE_GENERATION_MACRO_MISMATCH")
    catalog_version = content_catalog.get("catalog_version")
    if (catalog_version != macro_model.content_catalog_version
            or site_generation.get("content_catalog_version") != catalog_version):
        raise MacroGenerationError("CONTENT_CATALOG_VERSION_MISMATCH")
    archetype_ids = content_catalog.get("archetype_ids")
    if (not isinstance(archetype_ids, list) or any(not isinstance(item, str) or not item for item in archetype_ids)
            or len(set(archetype_ids)) != len(archetype_ids)):
        raise MacroGenerationError("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
    allowed = set(archetype_ids)
    districts = {item["district_id"]: item["family"] for item in macro_model.districts}
    grouped: dict[str, dict[str, Any]] = {}
    for site in site_generation.get("candidate_sites", []):
        district_id, family = site.get("district_id"), site.get("family")
        if districts.get(district_id) != family:
            raise MacroGenerationError("DISTRICT_SITE_SCOPE_MISMATCH", (site.get("site_id", ""),))
        for option in site.get("content_options", []):
            if option.get("id") not in allowed:
                raise MacroGenerationError("DISTRICT_SITE_ARCHETYPE_UNRESOLVED", (site.get("site_id", ""),))
        entry = grouped.setdefault(district_id, {"family": family, "sites": []})
        entry["sites"].append(site)
    compositions = []
    for district_id in sorted(grouped):
        entry = grouped[district_id]
        result = compose_district(
            macro_model.world_seed, macro_model.generator_version, catalog_version,
            district_id, entry["family"], entry["sites"],
        )
        validate_composition(result)
        compositions.append(result)
    result = {
        "world_composition_version": WORLD_COMPOSITION_VERSION,
        "world_id": macro_model.world_id,
        "macro_model_hash": macro_model.canonical_model_hash,
        "content_catalog_version": catalog_version,
        "site_generation_hash": site_digest,
        "local_street_generation_hash": site_generation.get("local_street_generation", {}).get("local_street_generation_hash", ""),
        "local_streets": deepcopy(site_generation.get("local_street_generation", {}).get("local_streets", [])),
        "district_compositions": compositions,
    }
    result["world_composition_hash"] = hashlib.sha256(canonical_json(result)).hexdigest()
    return result



def validate_candidate_world_composition(
    district_content: dict[str, Any], macro_model: Any,
    content_catalog: dict[str, Any], district_regions: list[dict[str, Any]],
) -> None:
    site_generation = district_content.get("site_generation")
    world_composition = district_content.get("world_composition")
    if not isinstance(site_generation, dict) or not isinstance(world_composition, dict):
        raise MacroGenerationError("INVALID_DISTRICT_CONTENT_ENVELOPE")
    expected = compose_candidate_sites(macro_model, content_catalog, site_generation, district_regions)
    if canonical_json(expected) != canonical_json(world_composition):
        raise MacroGenerationError("DISTRICT_CONTENT_DERIVATION_MISMATCH")
