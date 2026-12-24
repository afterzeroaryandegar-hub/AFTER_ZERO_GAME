"""Deterministic P2 local-content composition over explicit authored candidate sites."""
from __future__ import annotations

from copy import deepcopy
import hashlib
import math
from typing import Any

from p2_macro_world import MacroGenerationError, canonical_json, next_u32, stable_id, stream_state

COMPOSITION_ALGORITHM_VERSION = 1
DISTRICT_FAMILIES = {"residential", "commercial", "industrial", "medical", "military", "outskirts"}


def _bounded_int(state: tuple[int, int, int, int], bound: int) -> int:
    if type(bound) is not int or bound <= 0 or bound > 2**32:
        raise MacroGenerationError("DISTRICT_SITE_OPTIONS_INVALID")
    limit = 2**32 - (2**32 % bound)
    current = state
    while True:
        value, current = next_u32(current)
        if value < limit:
            return value % bound


def _weighted_choice(state: tuple[int, int, int, int], options: list[dict[str, Any]]) -> str:
    if not isinstance(options, list) or not options:
        raise MacroGenerationError("DISTRICT_SITE_CONTENT_OPTIONS_REQUIRED")
    normalized = []
    seen = set()
    total = 0
    for option in options:
        if not isinstance(option, dict):
            raise MacroGenerationError("DISTRICT_SITE_OPTIONS_INVALID")
        identity, weight = option.get("id"), option.get("weight")
        if not isinstance(identity, str) or not identity or identity in seen or type(weight) is not int or weight <= 0:
            raise MacroGenerationError("DISTRICT_SITE_OPTIONS_INVALID")
        seen.add(identity)
        total += weight
        if total > 2**32:
            raise MacroGenerationError("DISTRICT_SITE_OPTIONS_INVALID")
        normalized.append((identity, weight))
    roll = _bounded_int(state, total)
    cumulative = 0
    for identity, weight in sorted(normalized):
        cumulative += weight
        if roll < cumulative:
            return identity
    raise MacroGenerationError("DISTRICT_SITE_OPTIONS_INVALID")


def compose_district(
    world_seed: str,
    generator_version: str,
    content_catalog_version: str,
    district_id: str,
    family: str,
    candidate_sites: list[dict[str, Any]],
) -> dict[str, Any]:
    if not all(isinstance(value, str) and value for value in
               (world_seed, generator_version, content_catalog_version, district_id)):
        raise MacroGenerationError("INVALID_DISTRICT_COMPOSITION_PROVENANCE")
    if len(world_seed) != 32 or world_seed.lower() != world_seed:
        raise MacroGenerationError("INVALID_WORLD_SEED")
    try:
        seed_bytes = bytes.fromhex(world_seed)
    except ValueError as exc:
        raise MacroGenerationError("INVALID_WORLD_SEED") from exc
    if len(seed_bytes) != 16:
        raise MacroGenerationError("INVALID_WORLD_SEED")
    if family not in DISTRICT_FAMILIES:
        raise MacroGenerationError("UNSUPPORTED_DISTRICT_FAMILY", (family,))
    if not isinstance(candidate_sites, list):
        raise MacroGenerationError("INVALID_DISTRICT_SITE")

    sites = sorted(candidate_sites, key=lambda item: str(item.get("site_id", "")) if isinstance(item, dict) else "")
    seen: set[str] = set()
    placements = []
    for site in sites:
        if not isinstance(site, dict):
            raise MacroGenerationError("INVALID_DISTRICT_SITE")
        site_id = site.get("site_id")
        if not isinstance(site_id, str) or not site_id or site_id in seen:
            raise MacroGenerationError("DUPLICATE_OR_INVALID_DISTRICT_SITE", (str(site_id or ""),))
        seen.add(site_id)
        if site.get("district_id") != district_id or site.get("family") != family:
            raise MacroGenerationError("DISTRICT_SITE_SCOPE_MISMATCH", (site_id,))
        position = site.get("position")
        if (not isinstance(position, list) or len(position) != 2
                or any(type(value) not in (int, float) or not math.isfinite(value) for value in position)):
            raise MacroGenerationError("INVALID_DISTRICT_SITE_POSITION", (site_id,))
        options = site.get("content_options")
        if not isinstance(options, list) or not options:
            raise MacroGenerationError("DISTRICT_SITE_CONTENT_OPTIONS_REQUIRED", (site_id,))
        state = stream_state(world_seed, generator_version, content_catalog_version,
                             "district_detail", f"{district_id}/{site_id}")
        archetype_id = _weighted_choice(state, options)
        placement = {
            "placement_id": stable_id("placement", district_id, site_id),
            "site_id": site_id,
            "district_id": district_id,
            "family": family,
            "archetype_id": archetype_id,
            "position": [float(position[0]), float(position[1])],
        }
        if "frontage_position" in site:
            placement["frontage_position"] = deepcopy(site["frontage_position"])
        if "parcel_polygon" in site:
            placement["parcel_polygon"] = deepcopy(site["parcel_polygon"])
        placements.append(placement)
    composition = {
        "composition_algorithm_version": COMPOSITION_ALGORITHM_VERSION,
        "world_seed": world_seed,
        "generator_version": generator_version,
        "content_catalog_version": content_catalog_version,
        "district_id": district_id,
        "family": family,
        "placements": placements,
    }
    composition["composition_hash"] = hashlib.sha256(canonical_json(composition)).hexdigest()
    return composition


def validate_composition(composition: dict[str, Any]) -> None:
    if not isinstance(composition, dict):
        raise MacroGenerationError("INVALID_DISTRICT_COMPOSITION")
    digest = composition.get("composition_hash")
    base = dict(composition)
    base.pop("composition_hash", None)
    if not isinstance(digest, str) or len(digest) != 64 or hashlib.sha256(canonical_json(base)).hexdigest() != digest:
        raise MacroGenerationError("DISTRICT_COMPOSITION_HASH_MISMATCH")
    if type(composition.get("composition_algorithm_version")) is not int or composition["composition_algorithm_version"] != COMPOSITION_ALGORITHM_VERSION:
        raise MacroGenerationError("UNSUPPORTED_DISTRICT_COMPOSITION_VERSION")
    seed = composition.get("world_seed")
    if (not isinstance(seed, str) or len(seed) != 32 or seed.lower() != seed
            or any(character not in "0123456789abcdef" for character in seed)):
        raise MacroGenerationError("INVALID_DISTRICT_COMPOSITION_SEED")
    family = composition.get("family")
    district_id = composition.get("district_id")
    if family not in DISTRICT_FAMILIES:
        raise MacroGenerationError("UNSUPPORTED_DISTRICT_FAMILY")
    if (not isinstance(district_id, str) or not district_id
            or not isinstance(composition.get("generator_version"), str) or not composition["generator_version"]
            or not isinstance(composition.get("content_catalog_version"), str) or not composition["content_catalog_version"]):
        raise MacroGenerationError("INVALID_DISTRICT_COMPOSITION_PROVENANCE")
    placements = composition.get("placements")
    if not isinstance(placements, list):
        raise MacroGenerationError("INVALID_DISTRICT_PLACEMENTS")
    previous = ""
    for placement in placements:
        if not isinstance(placement, dict):
            raise MacroGenerationError("INVALID_DISTRICT_PLACEMENT")
        site_id = placement.get("site_id")
        if not isinstance(site_id, str) or not site_id or (previous and site_id <= previous):
            raise MacroGenerationError("NONCANONICAL_DISTRICT_PLACEMENT_ORDER", (str(site_id or ""),))
        previous = site_id
        if (placement.get("district_id") != district_id
                or placement.get("family") != family
                or not isinstance(placement.get("archetype_id"), str)
                or not placement["archetype_id"]):
            raise MacroGenerationError("DISTRICT_PLACEMENT_SCOPE_MISMATCH", (site_id,))
        if placement.get("placement_id") != stable_id("placement", district_id, site_id):
            raise MacroGenerationError("DISTRICT_PLACEMENT_ID_MISMATCH", (site_id,))
        position = placement.get("position")
        if (not isinstance(position, list) or len(position) != 2
                or any(type(value) not in (int, float) or not math.isfinite(value) for value in position)):
            raise MacroGenerationError("INVALID_DISTRICT_PLACEMENT_POSITION", (site_id,))
        if "parcel_polygon" in placement:
            from p2_district_site_generator import _point_in_polygon, _valid_polygon
            frontage_position = placement.get("frontage_position")
            parcel_polygon = placement.get("parcel_polygon")
            if (not isinstance(frontage_position, list) or len(frontage_position) != 2
                    or any(type(value) not in (int, float) or not math.isfinite(value) for value in frontage_position)
                    or not isinstance(parcel_polygon, list) or len(parcel_polygon) != 4
                    or any(not isinstance(point, list) or len(point) != 2
                           or any(type(value) not in (int, float) or not math.isfinite(value) for value in point)
                           for point in parcel_polygon)
                    or not _valid_polygon(parcel_polygon)
                    or not _point_in_polygon(tuple(position), parcel_polygon)):
                raise MacroGenerationError("INVALID_DISTRICT_PARCEL_GEOMETRY", (site_id,))
