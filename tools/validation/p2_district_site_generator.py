"""Deterministic road-frontage candidate-site generation from explicit district polygons."""
from __future__ import annotations

import hashlib
import math
from typing import Any

from p2_macro_world import MacroGenerationError, canonical_json, stable_id, validate_model

GENERATION_VERSION = 2
BOUNDARY_EPSILON = 1e-9


def validate_region_catalog(
    region_catalog: dict[str, Any], macro_model: Any, content_catalog: dict[str, Any]
) -> dict[str, Any]:
    base = dict(region_catalog)
    digest = base.pop("canonical_catalog_hash", None)
    if (not region_catalog.get("catalog_version") or not isinstance(digest, str) or len(digest) != 64
            or hashlib.sha256(canonical_json(base)).hexdigest() != digest):
        raise MacroGenerationError("DISTRICT_REGION_CATALOG_HASH_MISMATCH")
    if (region_catalog.get("content_catalog_version") != content_catalog.get("catalog_version")
            or region_catalog.get("content_catalog_version") != macro_model.content_catalog_version):
        raise MacroGenerationError("DISTRICT_REGION_CATALOG_CONTENT_VERSION_MISMATCH")
    regions = region_catalog.get("regions")
    if not isinstance(regions, list):
        raise MacroGenerationError("INVALID_DISTRICT_REGION_CATALOG")
    expected_ids = sorted(item["district_id"] for item in macro_model.districts)
    actual_ids = sorted(item.get("district_id", "") for item in regions if isinstance(item, dict))
    if len(actual_ids) != len(regions) or actual_ids != expected_ids:
        raise MacroGenerationError("DISTRICT_REGION_CATALOG_COVERAGE_MISMATCH")
    generated = generate_candidate_sites(
        macro_model, content_catalog, regions,
        region_catalog.get("frontage_spacing", 0),
        region_catalog.get("road_half_width", -1),
        region_catalog.get("setback", -1),
        region_catalog.get("max_candidate_sites", 0),
        region_catalog.get("parcel_frontage_width", 0.0), region_catalog.get("parcel_depth", 0.0),
        region_catalog.get("local_street_spacing", 0.0), region_catalog.get("local_street_length", 0.0),
        region_catalog.get("local_road_width", 0.0), region_catalog.get("max_local_street_segments", 0),
        region_catalog.get("catalog_version", ""), region_catalog.get("canonical_catalog_hash", ""),
    )
    return {"candidate_site_count": len(generated["candidate_sites"]), "catalog_hash": digest}



def _point_in_polygon_closed(point: tuple[float, float], polygon: list[list[float]]) -> bool:
    for index, start_raw in enumerate(polygon):
        finish_raw = polygon[(index + 1) % len(polygon)]
        start = (float(start_raw[0]), float(start_raw[1]))
        finish = (float(finish_raw[0]), float(finish_raw[1]))
        edge = (finish[0] - start[0], finish[1] - start[1])
        offset = (point[0] - start[0], point[1] - start[1])
        cross = edge[0] * offset[1] - edge[1] * offset[0]
        dot = offset[0] * edge[0] + offset[1] * edge[1]
        if abs(cross) <= BOUNDARY_EPSILON and -BOUNDARY_EPSILON <= dot <= edge[0] ** 2 + edge[1] ** 2 + BOUNDARY_EPSILON:
            return True
    return _point_in_polygon(point, polygon)


def _polygon_inside_polygon(inner: list[list[float]], outer: list[list[float]]) -> bool:
    """Return true only when every edge segment of inner stays in outer."""
    if len(inner) < 3 or len(outer) < 3:
        return False
    for index, raw_start in enumerate(inner):
        raw_finish = inner[(index + 1) % len(inner)]
        start = (float(raw_start[0]), float(raw_start[1]))
        finish = (float(raw_finish[0]), float(raw_finish[1]))
        if (not _point_in_polygon_closed(start, outer)
                or not _segment_inside_polygon(start, finish, outer)):
            return False
    return True


def _segment_inside_polygon(start: tuple[float, float], finish: tuple[float, float],
                            polygon: list[list[float]]) -> bool:
    if not _point_in_polygon_closed(finish, polygon):
        return False
    direction = (finish[0] - start[0], finish[1] - start[1])
    length_squared = direction[0] ** 2 + direction[1] ** 2
    if length_squared <= BOUNDARY_EPSILON:
        return False
    parameters = [0.0, 1.0]
    for index, raw_edge_start in enumerate(polygon):
        raw_edge_finish = polygon[(index + 1) % len(polygon)]
        edge_start = (float(raw_edge_start[0]), float(raw_edge_start[1]))
        edge_finish = (float(raw_edge_finish[0]), float(raw_edge_finish[1]))
        edge = (edge_finish[0] - edge_start[0], edge_finish[1] - edge_start[1])
        offset = (edge_start[0] - start[0], edge_start[1] - start[1])
        denominator = direction[0] * edge[1] - direction[1] * edge[0]
        if abs(denominator) > BOUNDARY_EPSILON:
            t = (offset[0] * edge[1] - offset[1] * edge[0]) / denominator
            u = (offset[0] * direction[1] - offset[1] * direction[0]) / denominator
            if (-BOUNDARY_EPSILON <= t <= 1.0 + BOUNDARY_EPSILON
                    and -BOUNDARY_EPSILON <= u <= 1.0 + BOUNDARY_EPSILON):
                parameters.append(min(1.0, max(0.0, t)))
        elif abs(offset[0] * direction[1] - offset[1] * direction[0]) <= BOUNDARY_EPSILON:
            first_t = (offset[0] * direction[0] + offset[1] * direction[1]) / length_squared
            finish_offset = (edge_finish[0] - start[0], edge_finish[1] - start[1])
            second_t = (finish_offset[0] * direction[0] + finish_offset[1] * direction[1]) / length_squared
            if -BOUNDARY_EPSILON <= first_t <= 1.0 + BOUNDARY_EPSILON:
                parameters.append(min(1.0, max(0.0, first_t)))
            if -BOUNDARY_EPSILON <= second_t <= 1.0 + BOUNDARY_EPSILON:
                parameters.append(min(1.0, max(0.0, second_t)))
    parameters.sort()
    previous_t = -1.0
    for parameter in parameters:
        if previous_t >= 0.0 and parameter - previous_t > BOUNDARY_EPSILON:
            midpoint = (
                start[0] + direction[0] * (previous_t + parameter) * 0.5,
                start[1] + direction[1] * (previous_t + parameter) * 0.5,
            )
            if not _point_in_polygon_closed(midpoint, polygon):
                return False
        previous_t = parameter
    return True


def _polygons_overlap(left: list[list[float]], right: list[list[float]]) -> bool:
    for polygon in (left, right):
        for index, start in enumerate(polygon):
            finish = polygon[(index + 1) % len(polygon)]
            edge = (finish[0] - start[0], finish[1] - start[1])
            length = math.hypot(*edge)
            if length <= BOUNDARY_EPSILON:
                continue
            axis = (-edge[1] / length, edge[0] / length)
            left_projection = [point[0] * axis[0] + point[1] * axis[1] for point in left]
            right_projection = [point[0] * axis[0] + point[1] * axis[1] for point in right]
            if (max(left_projection) <= min(right_projection) + BOUNDARY_EPSILON
                    or max(right_projection) <= min(left_projection) + BOUNDARY_EPSILON):
                return False
    return True


def _segments_intersect(a: tuple[float, float], b: tuple[float, float],
                        c: tuple[float, float], d: tuple[float, float]) -> bool:
    def orient(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    ab_c, ab_d = orient(a, b, c), orient(a, b, d)
    cd_a, cd_b = orient(c, d, a), orient(c, d, b)
    proper_crossing = (
        ((ab_c > BOUNDARY_EPSILON and ab_d < -BOUNDARY_EPSILON)
         or (ab_c < -BOUNDARY_EPSILON and ab_d > BOUNDARY_EPSILON))
        and ((cd_a > BOUNDARY_EPSILON and cd_b < -BOUNDARY_EPSILON)
             or (cd_a < -BOUNDARY_EPSILON and cd_b > BOUNDARY_EPSILON))
    )
    if proper_crossing:
        return True
    if abs(ab_c) <= BOUNDARY_EPSILON and (c[0] - a[0]) * (c[0] - b[0]) + (c[1] - a[1]) * (c[1] - b[1]) <= BOUNDARY_EPSILON:
        return True
    if abs(ab_d) <= BOUNDARY_EPSILON and (d[0] - a[0]) * (d[0] - b[0]) + (d[1] - a[1]) * (d[1] - b[1]) <= BOUNDARY_EPSILON:
        return True
    if abs(cd_a) <= BOUNDARY_EPSILON and (a[0] - c[0]) * (a[0] - d[0]) + (a[1] - c[1]) * (a[1] - d[1]) <= BOUNDARY_EPSILON:
        return True
    if abs(cd_b) <= BOUNDARY_EPSILON and (b[0] - c[0]) * (b[0] - d[0]) + (b[1] - c[1]) * (b[1] - d[1]) <= BOUNDARY_EPSILON:
        return True
    return False


def _valid_polygon(polygon: list[list[float]]) -> bool:
    if len(polygon) < 3:
        return False
    points = [(float(point[0]), float(point[1])) for point in polygon]
    twice_area = 0.0
    for index, a in enumerate(points):
        previous = points[(index - 1) % len(points)]
        b = points[(index + 1) % len(points)]
        incoming = (a[0] - previous[0], a[1] - previous[1])
        outgoing = (b[0] - a[0], b[1] - a[1])
        if math.dist(a, b) <= BOUNDARY_EPSILON:
            return False
        cross = incoming[0] * outgoing[1] - incoming[1] * outgoing[0]
        dot = incoming[0] * outgoing[0] + incoming[1] * outgoing[1]
        if abs(cross) <= BOUNDARY_EPSILON and dot < -BOUNDARY_EPSILON:
            return False
        twice_area += a[0] * b[1] - b[0] * a[1]
    if abs(twice_area) <= BOUNDARY_EPSILON:
        return False
    for left_index in range(len(points)):
        left_next = (left_index + 1) % len(points)
        for right_index in range(left_index + 1, len(points)):
            right_next = (right_index + 1) % len(points)
            if left_index == right_index or left_next == right_index or right_next == left_index:
                continue
            if _segments_intersect(points[left_index], points[left_next],
                                   points[right_index], points[right_next]):
                return False
    return True


def _point_in_polygon(point: tuple[float, float], polygon: list[list[float]]) -> bool:
    x, y = point
    inside = False
    for index, raw_a in enumerate(polygon):
        raw_b = polygon[(index + 1) % len(polygon)]
        ax, ay = float(raw_a[0]), float(raw_a[1])
        bx, by = float(raw_b[0]), float(raw_b[1])
        cross = (x - ax) * (by - ay) - (y - ay) * (bx - ax)
        if (abs(cross) <= BOUNDARY_EPSILON
                and min(ax, bx) - BOUNDARY_EPSILON <= x <= max(ax, bx) + BOUNDARY_EPSILON
                and min(ay, by) - BOUNDARY_EPSILON <= y <= max(ay, by) + BOUNDARY_EPSILON):
            return True
        if (ay > y) != (by > y):
            crossing_x = (bx - ax) * (y - ay) / (by - ay) + ax
            if x < crossing_x:
                inside = not inside
    return inside


def generate_candidate_sites(
    macro_model: Any,
    content_catalog: dict[str, Any],
    district_regions: list[dict[str, Any]],
    frontage_spacing: float,
    road_half_width: float,
    setback: float,
    max_candidate_sites: int,
    parcel_frontage_width: float = 0.0,
    parcel_depth: float = 0.0,
    local_street_spacing: float = 0.0,
    local_street_length: float = 0.0,
    local_road_width: float = 0.0,
    max_local_street_segments: int = 0,
    region_catalog_version: str = "",
    region_catalog_hash: str = "",
) -> dict[str, Any]:
    validate_model(macro_model)
    if content_catalog.get("catalog_version") != macro_model.content_catalog_version:
        raise MacroGenerationError("CONTENT_CATALOG_VERSION_MISMATCH")
    archetype_ids = content_catalog.get("archetype_ids")
    if (not isinstance(archetype_ids, list) or not archetype_ids
            or any(not isinstance(item, str) or not item for item in archetype_ids)
            or len(set(archetype_ids)) != len(archetype_ids)):
        raise MacroGenerationError("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
    if (type(frontage_spacing) not in (int, float) or type(road_half_width) not in (int, float)
            or type(setback) not in (int, float)
            or not all(math.isfinite(value) for value in (frontage_spacing, road_half_width, setback))
            or frontage_spacing <= 0 or road_half_width < 0 or setback < 0
            or type(max_candidate_sites) is not int or max_candidate_sites <= 0
            or type(parcel_frontage_width) not in (int, float) or type(parcel_depth) not in (int, float)
            or not math.isfinite(parcel_frontage_width) or not math.isfinite(parcel_depth)
            or parcel_frontage_width < 0 or parcel_depth < 0
            or ((parcel_frontage_width == 0) != (parcel_depth == 0))
            or (parcel_frontage_width > 0 and (parcel_frontage_width > frontage_spacing or parcel_depth <= 0))
            or any(type(value) not in (int, float) or not math.isfinite(value) or value < 0
                   for value in (local_street_spacing, local_street_length, local_road_width))
            or ((local_street_spacing == 0 or local_street_length == 0 or local_road_width == 0 or max_local_street_segments == 0)
                and (local_street_spacing != 0 or local_street_length != 0 or local_road_width != 0 or max_local_street_segments != 0))
            or (local_street_spacing > 0 and (type(max_local_street_segments) is not int or max_local_street_segments <= 0))
            or ((not region_catalog_version) != (not region_catalog_hash))):
        raise MacroGenerationError("INVALID_SITE_GENERATION_DIMENSIONS")
    allowed = set(archetype_ids)
    macro_districts = {item["district_id"]: item["family"] for item in macro_model.districts}
    if any(not isinstance(item, dict) for item in district_regions):
        raise MacroGenerationError("INVALID_DISTRICT_REGION")
    regions = sorted(district_regions, key=lambda item: str(item.get("district_id", "")))
    seen_districts: set[str] = set()
    sites = []
    rejected_sites = []
    local_street_generation = {}
    if local_street_spacing > 0:
        from p2_district_local_street_generator import generate_local_streets
        local_street_generation = generate_local_streets(
            macro_model, regions, local_street_spacing, local_street_length,
            local_road_width, max_local_street_segments,
        )
    local_streets_by_district: dict[str, list[dict[str, Any]]] = {}
    for street in local_street_generation.get("local_streets", []):
        local_streets_by_district.setdefault(street["district_id"], []).append(street)
    parcel_polygons_by_district: dict[str, list[list[list[float]]]] = {}
    attempts = 0
    road_edges = sorted(macro_model.road_edges, key=lambda item: str(item.get("edge_id", "")))
    for region in regions:
        if not isinstance(region, dict):
            raise MacroGenerationError("INVALID_DISTRICT_REGION")
        district_id, family = region.get("district_id"), region.get("family")
        polygon, options = region.get("polygon"), region.get("content_options")
        if (not isinstance(district_id, str) or not district_id or district_id in seen_districts
                or macro_districts.get(district_id) != family):
            raise MacroGenerationError("DISTRICT_REGION_SCOPE_MISMATCH", (str(district_id or ""),))
        seen_districts.add(district_id)
        if not isinstance(polygon, list) or len(polygon) < 3 or not isinstance(options, list) or not options:
            raise MacroGenerationError("INVALID_DISTRICT_REGION_GEOMETRY", (district_id,))
        if any(not isinstance(point, list) or len(point) != 2
               or any(type(value) not in (int, float) or not math.isfinite(value) for value in point)
               for point in polygon):
            raise MacroGenerationError("INVALID_DISTRICT_REGION_GEOMETRY", (district_id,))
        if not _valid_polygon(polygon):
            raise MacroGenerationError("INVALID_DISTRICT_REGION_POLYGON", (district_id,))
        option_ids: set[str] = set()
        total_weight = 0
        for option in options:
            option_id = option.get("id") if isinstance(option, dict) else None
            if (not isinstance(option, dict) or option_id not in allowed or option_id in option_ids
                    or type(option.get("weight")) is not int or option["weight"] <= 0):
                raise MacroGenerationError("DISTRICT_REGION_CONTENT_OPTIONS_INVALID", (district_id,))
            option_ids.add(option_id)
            total_weight += option["weight"]
            if total_weight > 2**32:
                raise MacroGenerationError("DISTRICT_REGION_CONTENT_OPTIONS_INVALID", (district_id,))
        for edge in road_edges:
            points = edge["points"]
            for segment_index, (start, finish) in enumerate(zip(points, points[1:])):
                dx, dz = float(finish[0]) - float(start[0]), float(finish[1]) - float(start[1])
                length = math.hypot(dx, dz)
                if not math.isfinite(length) or length <= BOUNDARY_EPSILON:
                    raise MacroGenerationError("INVALID_MACRO_ROAD_SEGMENT", (edge["edge_id"],))
                slot_count = math.floor(length / frontage_spacing)
                for slot in range(slot_count):
                    t = (slot + 0.5) / slot_count
                    center_x, center_z = float(start[0]) + dx * t, float(start[1]) + dz * t
                    for side in (-1, 1):
                        attempts += 1
                        if attempts > max_candidate_sites:
                            raise MacroGenerationError("DISTRICT_SITE_BUDGET_EXCEEDED", (district_id,))
                        normal = (-dz / length * side, dx / length * side)
                        frontage_position = (center_x + normal[0] * (road_half_width + setback),
                                             center_z + normal[1] * (road_half_width + setback))
                        parcel_center = (frontage_position[0] + normal[0] * parcel_depth / 2,
                                         frontage_position[1] + normal[1] * parcel_depth / 2)
                        tangent = (dx / length, dz / length)
                        site_id = stable_id("district_site", district_id, edge["edge_id"],
                                            str(segment_index), str(side), str(slot))
                        site = {
                            "site_id": site_id, "district_id": district_id, "family": family,
                            "source_road_id": edge["edge_id"], "source_segment_index": segment_index,
                            "side": side, "position": [parcel_center[0], parcel_center[1]],
                            "frontage_position": [frontage_position[0], frontage_position[1]],
                            "content_options": [dict(option) for option in options],
                        }
                        if parcel_frontage_width > 0:
                            half_frontage, half_depth = parcel_frontage_width / 2, parcel_depth / 2
                            corners = [
                                (parcel_center[0] - tangent[0] * half_frontage - normal[0] * half_depth,
                                 parcel_center[1] - tangent[1] * half_frontage - normal[1] * half_depth),
                                (parcel_center[0] + tangent[0] * half_frontage - normal[0] * half_depth,
                                 parcel_center[1] + tangent[1] * half_frontage - normal[1] * half_depth),
                                (parcel_center[0] + tangent[0] * half_frontage + normal[0] * half_depth,
                                 parcel_center[1] + tangent[1] * half_frontage + normal[1] * half_depth),
                                (parcel_center[0] - tangent[0] * half_frontage + normal[0] * half_depth,
                                 parcel_center[1] - tangent[1] * half_frontage + normal[1] * half_depth),
                            ]
                            parcel_polygon = [[point[0], point[1]] for point in corners]
                            if not _polygon_inside_polygon(parcel_polygon, polygon):
                                rejected_sites.append({"site_id": site_id, "district_id": district_id,
                                                       "reason": "PARCEL_OUTSIDE_DISTRICT_REGION"})
                                continue
                            if any(_polygons_overlap(parcel_polygon, street["corridor_polygon"])
                                   for street in local_streets_by_district.get(district_id, [])):
                                rejected_sites.append({"site_id": site_id, "district_id": district_id,
                                                       "reason": "PARCEL_OVERLAPS_LOCAL_STREET"})
                                continue
                            existing = parcel_polygons_by_district.setdefault(district_id, [])
                            if any(_polygons_overlap(parcel_polygon, previous) for previous in existing):
                                rejected_sites.append({"site_id": site_id, "district_id": district_id,
                                                       "reason": "PARCEL_OVERLAP"})
                                continue
                            site["parcel_polygon"] = parcel_polygon
                            existing.append(parcel_polygon)
                        if _point_in_polygon(parcel_center, polygon):
                            sites.append(site)
                        else:
                            rejected_sites.append({"site_id": site_id, "district_id": district_id,
                                                   "reason": "SITE_CENTER_OUTSIDE_DISTRICT_REGION"})
    sites.sort(key=lambda item: item["site_id"])
    rejected_sites.sort(key=lambda item: item["site_id"])
    ids = [item["site_id"] for item in sites]
    if not sites or len(ids) != len(set(ids)):
        raise MacroGenerationError("DISTRICT_SITE_SET_EMPTY_OR_DUPLICATED")
    result = {
        "site_generation_version": GENERATION_VERSION,
        "world_id": macro_model.world_id,
        "macro_model_hash": macro_model.canonical_model_hash,
        "content_catalog_version": content_catalog["catalog_version"],
        "frontage_spacing": frontage_spacing,
        "road_half_width": road_half_width,
        "setback": setback,
        "parcel_frontage_width": parcel_frontage_width,
        "parcel_depth": parcel_depth,
        "local_street_spacing": local_street_spacing,
        "local_street_length": local_street_length,
        "local_road_width": local_road_width,
        "max_local_street_segments": max_local_street_segments,
        "local_street_generation": local_street_generation,
        "region_catalog_version": region_catalog_version,
        "region_catalog_hash": region_catalog_hash,
        "max_candidate_sites": max_candidate_sites,
        "candidate_sites": sites,
        "rejected_sites": rejected_sites,
    }
    result["site_generation_hash"] = hashlib.sha256(canonical_json(result)).hexdigest()
    return result


def validate_generation(
    generation: dict[str, Any], macro_model: Any, content_catalog: dict[str, Any],
    district_regions: list[dict[str, Any]],
) -> None:
    base = dict(generation)
    digest = base.pop("site_generation_hash", None)
    if not isinstance(digest, str) or len(digest) != 64 or hashlib.sha256(canonical_json(base)).hexdigest() != digest:
        raise MacroGenerationError("DISTRICT_SITE_GENERATION_HASH_MISMATCH")
    if type(generation.get("site_generation_version")) is not int or generation["site_generation_version"] != GENERATION_VERSION:
        raise MacroGenerationError("UNSUPPORTED_DISTRICT_SITE_GENERATION_VERSION")
    expected = generate_candidate_sites(
        macro_model, content_catalog, district_regions,
        generation.get("frontage_spacing", 0),
        generation.get("road_half_width", -1),
        generation.get("setback", -1), generation.get("max_candidate_sites", 0),
        generation.get("parcel_frontage_width", 0.0), generation.get("parcel_depth", 0.0),
        generation.get("local_street_spacing", 0.0), generation.get("local_street_length", 0.0),
        generation.get("local_road_width", 0.0), generation.get("max_local_street_segments", 0),
        generation.get("region_catalog_version", ""), generation.get("region_catalog_hash", ""),
    )
    if canonical_json(expected) != canonical_json(generation):
        raise MacroGenerationError("DISTRICT_SITE_GENERATION_DERIVATION_MISMATCH")
