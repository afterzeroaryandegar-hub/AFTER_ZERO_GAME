"""Deterministic connected local-street spur generation."""
from __future__ import annotations

import hashlib
import math
from typing import Any

from p2_macro_world import MacroGenerationError, canonical_json, stable_id

GENERATION_VERSION = 2
EPSILON = 1e-9


def generate_local_streets(
    macro_model: Any, district_regions: list[dict[str, Any]],
    street_spacing: float, street_length: float, road_width: float, max_segments: int,
) -> dict[str, Any]:
    if (not all(type(value) in (int, float) and math.isfinite(value)
                for value in (street_spacing, street_length, road_width))
            or street_spacing <= 0 or street_length <= 0 or road_width <= 0
            or type(max_segments) is not int or max_segments <= 0):
        raise MacroGenerationError("INVALID_LOCAL_STREET_POLICY")
    edges = sorted(macro_model.road_edges, key=lambda item: item["edge_id"])
    if not isinstance(district_regions, list):
        raise MacroGenerationError("INVALID_LOCAL_STREET_REGION")
    for region in district_regions:
        if (not isinstance(region, dict) or not isinstance(region.get("district_id"), str)
                or not region["district_id"] or not _valid_polygon(region.get("polygon"))):
            raise MacroGenerationError("INVALID_LOCAL_STREET_REGION")
    regions = sorted(district_regions, key=lambda item: item["district_id"])
    streets, rejected, corridors = [], [], {}
    attempts = 0
    for region in regions:
        district_id, polygon = region["district_id"], region["polygon"]
        for edge in edges:
            for segment_index, (start, finish) in enumerate(zip(edge["points"], edge["points"][1:])):
                dx, dz = float(finish[0]) - float(start[0]), float(finish[1]) - float(start[1])
                length = math.hypot(dx, dz)
                if not math.isfinite(length) or length <= EPSILON:
                    raise MacroGenerationError("INVALID_MACRO_ROAD_SEGMENT", (edge["edge_id"],))
                slot_count = math.floor(length / street_spacing)
                for slot in range(slot_count):
                    t = (slot + 0.5) / slot_count
                    origin = (float(start[0]) + dx * t, float(start[1]) + dz * t)
                    for side in (-1, 1):
                        attempts += 1
                        if attempts > max_segments:
                            raise MacroGenerationError("LOCAL_STREET_BUDGET_EXCEEDED", (district_id,))
                        normal = (-dz / length * side, dx / length * side)
                        tangent = (dx / length, dz / length)
                        destination = (origin[0] + normal[0] * street_length,
                                       origin[1] + normal[1] * street_length)
                        half = road_width / 2
                        corridor = [
                            [origin[0] - tangent[0] * half, origin[1] - tangent[1] * half],
                            [origin[0] + tangent[0] * half, origin[1] + tangent[1] * half],
                            [destination[0] + tangent[0] * half, destination[1] + tangent[1] * half],
                            [destination[0] - tangent[0] * half, destination[1] - tangent[1] * half],
                        ]
                        inside = _polygon_inside_polygon(corridor, polygon)
                        street_id = stable_id("local_street", district_id, edge["edge_id"],
                                              str(segment_index), str(side), str(slot))
                        if not inside:
                            rejected.append({"street_id": street_id, "district_id": district_id,
                                              "reason": "LOCAL_STREET_OUTSIDE_REGION"})
                            continue
                        existing = corridors.setdefault(district_id, [])
                        if any(_polygons_overlap(corridor, previous) for previous in existing):
                            rejected.append({"street_id": street_id, "district_id": district_id,
                                              "reason": "LOCAL_STREET_OVERLAP"})
                            continue
                        existing.append(corridor)
                        streets.append({
                            "street_id": street_id, "district_id": district_id,
                            "source_road_id": edge["edge_id"], "source_segment_index": segment_index,
                            "side": side, "road_class": "local_street", "road_width": road_width,
                            "connected_at": [origin[0], origin[1]],
                            "points": [[origin[0], origin[1]], [destination[0], destination[1]]],
                            "corridor_polygon": corridor,
                        })
    streets.sort(key=lambda item: item["street_id"])
    rejected.sort(key=lambda item: item["street_id"])
    if not streets:
        raise MacroGenerationError("LOCAL_STREET_SET_EMPTY")
    result = {
        "local_street_generation_version": GENERATION_VERSION,
        "macro_model_hash": macro_model.canonical_model_hash,
        "street_spacing": street_spacing, "street_length": street_length,
        "road_width": road_width, "max_segments": max_segments,
        "local_streets": streets, "rejected_streets": rejected,
    }
    result["local_street_generation_hash"] = hashlib.sha256(canonical_json(result)).hexdigest()
    return result


def validate_local_streets(
    generation: dict[str, Any], macro_model: Any, district_regions: list[dict[str, Any]],
) -> None:
    base = dict(generation)
    digest = base.pop("local_street_generation_hash", None)
    if (not isinstance(digest, str) or len(digest) != 64
            or hashlib.sha256(canonical_json(base)).hexdigest() != digest):
        raise MacroGenerationError("LOCAL_STREET_GENERATION_HASH_MISMATCH")
    if (generation.get("local_street_generation_version") != GENERATION_VERSION
            or generation.get("macro_model_hash") != macro_model.canonical_model_hash):
        raise MacroGenerationError("LOCAL_STREET_GENERATION_PROVENANCE_MISMATCH")
    expected = generate_local_streets(
        macro_model, district_regions, generation["street_spacing"],
        generation["street_length"], generation["road_width"], generation["max_segments"],
    )
    if canonical_json(expected) != canonical_json(generation):
        raise MacroGenerationError("LOCAL_STREET_GENERATION_DERIVATION_MISMATCH")



def _valid_polygon(polygon: Any) -> bool:
    if not isinstance(polygon, list) or len(polygon) < 3:
        return False
    points = []
    for point in polygon:
        if (not isinstance(point, list) or len(point) != 2
                or any(type(value) not in (int, float) or not math.isfinite(value) for value in point)):
            return False
        points.append((float(point[0]), float(point[1])))
    area = 0.0
    for index, current in enumerate(points):
        previous = points[(index - 1) % len(points)]
        following = points[(index + 1) % len(points)]
        if math.dist(current, following) <= EPSILON:
            return False
        incoming = (current[0] - previous[0], current[1] - previous[1])
        outgoing = (following[0] - current[0], following[1] - current[1])
        cross = incoming[0] * outgoing[1] - incoming[1] * outgoing[0]
        dot = incoming[0] * outgoing[0] + incoming[1] * outgoing[1]
        if abs(cross) <= EPSILON and dot < -EPSILON:
            return False
        area += current[0] * following[1] - following[0] * current[1]
    if abs(area) <= EPSILON:
        return False
    for left_index in range(len(points)):
        left_next = (left_index + 1) % len(points)
        for right_index in range(left_index + 1, len(points)):
            right_next = (right_index + 1) % len(points)
            if left_next == right_index or right_next == left_index:
                continue
            if _segments_intersect(points[left_index], points[left_next], points[right_index], points[right_next]):
                return False
    return True


def _segments_intersect(a: tuple[float, float], b: tuple[float, float],
                        c: tuple[float, float], d: tuple[float, float]) -> bool:
    def orient(p, q, r):
        return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])
    ab_c, ab_d = orient(a, b, c), orient(a, b, d)
    cd_a, cd_b = orient(c, d, a), orient(c, d, b)
    proper_crossing = (
        ((ab_c > EPSILON and ab_d < -EPSILON) or (ab_c < -EPSILON and ab_d > EPSILON))
        and ((cd_a > EPSILON and cd_b < -EPSILON) or (cd_a < -EPSILON and cd_b > EPSILON))
    )
    if proper_crossing:
        return True
    if abs(ab_c) <= EPSILON and (c[0] - a[0]) * (c[0] - b[0]) + (c[1] - a[1]) * (c[1] - b[1]) <= EPSILON:
        return True
    if abs(ab_d) <= EPSILON and (d[0] - a[0]) * (d[0] - b[0]) + (d[1] - a[1]) * (d[1] - b[1]) <= EPSILON:
        return True
    if abs(cd_a) <= EPSILON and (a[0] - c[0]) * (a[0] - d[0]) + (a[1] - c[1]) * (a[1] - d[1]) <= EPSILON:
        return True
    if abs(cd_b) <= EPSILON and (b[0] - c[0]) * (b[0] - d[0]) + (b[1] - c[1]) * (b[1] - d[1]) <= EPSILON:
        return True
    return False


def _polygon_inside_polygon(inner: list[list[float]], outer: list[list[float]]) -> bool:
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
    if length_squared <= EPSILON:
        return False
    parameters = [0.0, 1.0]
    for index, raw_edge_start in enumerate(polygon):
        raw_edge_finish = polygon[(index + 1) % len(polygon)]
        edge_start = (float(raw_edge_start[0]), float(raw_edge_start[1]))
        edge_finish = (float(raw_edge_finish[0]), float(raw_edge_finish[1]))
        edge = (edge_finish[0] - edge_start[0], edge_finish[1] - edge_start[1])
        offset = (edge_start[0] - start[0], edge_start[1] - start[1])
        denominator = direction[0] * edge[1] - direction[1] * edge[0]
        if abs(denominator) > EPSILON:
            t = (offset[0] * edge[1] - offset[1] * edge[0]) / denominator
            u = (offset[0] * direction[1] - offset[1] * direction[0]) / denominator
            if (-EPSILON <= t <= 1.0 + EPSILON
                    and -EPSILON <= u <= 1.0 + EPSILON):
                parameters.append(min(1.0, max(0.0, t)))
        elif abs(offset[0] * direction[1] - offset[1] * direction[0]) <= EPSILON:
            first_t = (offset[0] * direction[0] + offset[1] * direction[1]) / length_squared
            finish_offset = (edge_finish[0] - start[0], edge_finish[1] - start[1])
            second_t = (finish_offset[0] * direction[0] + finish_offset[1] * direction[1]) / length_squared
            if -EPSILON <= first_t <= 1.0 + EPSILON:
                parameters.append(min(1.0, max(0.0, first_t)))
            if -EPSILON <= second_t <= 1.0 + EPSILON:
                parameters.append(min(1.0, max(0.0, second_t)))
    parameters.sort()
    previous_t = -1.0
    for parameter in parameters:
        if previous_t >= 0.0 and parameter - previous_t > EPSILON:
            midpoint = (
                start[0] + direction[0] * (previous_t + parameter) * 0.5,
                start[1] + direction[1] * (previous_t + parameter) * 0.5,
            )
            if not _point_in_polygon_closed(midpoint, polygon):
                return False
        previous_t = parameter
    return True


def _point_in_polygon_closed(point: tuple[float, float], polygon: list[list[float]]) -> bool:
    for index, start in enumerate(polygon):
        finish = polygon[(index + 1) % len(polygon)]
        edge = (finish[0] - start[0], finish[1] - start[1])
        offset = (point[0] - start[0], point[1] - start[1])
        dot = offset[0] * edge[0] + offset[1] * edge[1]
        cross = edge[0] * offset[1] - edge[1] * offset[0]
        if abs(cross) <= EPSILON and -EPSILON <= dot <= edge[0] ** 2 + edge[1] ** 2 + EPSILON:
            return True
    return _point_in_polygon(point, polygon)


def _point_in_polygon(point: tuple[float, float], polygon: list[list[float]]) -> bool:
    x, z = point
    inside = False
    for index, start in enumerate(polygon):
        finish = polygon[(index + 1) % len(polygon)]
        if (start[1] > z) != (finish[1] > z):
            intersection_x = (finish[0] - start[0]) * (z - start[1]) / (finish[1] - start[1]) + start[0]
            if x < intersection_x:
                inside = not inside
    return inside


def _polygons_overlap(left: list[list[float]], right: list[list[float]]) -> bool:
    for polygon in (left, right):
        for index, start in enumerate(polygon):
            finish = polygon[(index + 1) % len(polygon)]
            edge = (finish[0] - start[0], finish[1] - start[1])
            length = math.hypot(*edge)
            if length <= EPSILON:
                continue
            axis = (-edge[1] / length, edge[0] / length)
            left_values = [point[0] * axis[0] + point[1] * axis[1] for point in left]
            right_values = [point[0] * axis[0] + point[1] * axis[1] for point in right]
            if max(left_values) <= min(right_values) + EPSILON or max(right_values) <= min(left_values) + EPSILON:
                return False
    return True
