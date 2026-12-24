#!/usr/bin/env python3
"""Engine-independent P2-D chunk descriptor, delta, registry and lifecycle reference."""

from __future__ import annotations

from copy import deepcopy
from dataclasses import asdict, dataclass
import hashlib
import json
import math
from typing import Any, Callable

from p2_chunk_benchmark import chunk_key, split_segment_geometry
from p2_macro_world import (MacroGenerationError, canonical_json, restore_macro_snapshot, serialize_macro_snapshot, stable_id, validate_model)
from p2_district_local_street_generator import GENERATION_VERSION as LOCAL_STREET_GENERATION_VERSION


class ChunkValidationError(ValueError):
    def __init__(self, code: str, refs: tuple[str, ...] = ()):
        self.code = code
        self.refs = tuple(sorted(refs))
        super().__init__(f"{code}: {','.join(self.refs)}")


@dataclass(frozen=True, order=True)
class ChunkKey:
    x: int
    z: int


def chunk_key_for_position(x: float, z: float, width: float, depth: float) -> ChunkKey:
    if not all(math.isfinite(value) for value in (x, z, width, depth)) or width <= 0 or depth <= 0:
        raise ChunkValidationError("INVALID_CHUNK_DIMENSIONS_OR_POSITION")
    cx, cz = chunk_key(x, z, width, depth)
    return ChunkKey(cx, cz)


def chunk_bounds(key: ChunkKey, width: float, depth: float) -> tuple[float, float, float, float]:
    if not math.isfinite(width) or not math.isfinite(depth) or width <= 0 or depth <= 0:
        raise ChunkValidationError("INVALID_CHUNK_DIMENSIONS")
    min_x, min_z = key.x * width, key.z * depth
    return min_x, min_z, min_x + width, min_z + depth


def _key_record(key: ChunkKey) -> dict[str, int]:
    return {"x": key.x, "z": key.z}


def _digest(value: Any) -> str:
    return hashlib.sha256(canonical_json(value)).hexdigest()


def generate_chunk_descriptor(
    macro_model: Any, key: ChunkKey, width: float, depth: float
) -> dict[str, Any]:
    try:
        validate_model(macro_model)
    except MacroGenerationError as exc:
        raise ChunkValidationError("INVALID_MACRO_SOURCE", (exc.code,)) from exc
    bounds = chunk_bounds(key, width, depth)
    min_x, min_z, max_x, max_z = bounds
    features: list[dict[str, Any]] = []
    seam_map: dict[str, dict[str, Any]] = {}

    for road in macro_model.road_edges:
        for segment_index, (start, end) in enumerate(zip(road["points"], road["points"][1:])):
            pieces = split_segment_geometry(
                road["edge_id"], segment_index, tuple(start), tuple(end), width, depth
            )
            for piece in pieces:
                if piece["chunk"] != (key.x, key.z):
                    continue
                feature_id = stable_id(
                    "chunk_road_piece",
                    road["edge_id"],
                    str(segment_index),
                    str(piece["piece_index"]),
                    str(key.x),
                    str(key.z),
                )
                features.append({
                    "feature_id": feature_id,
                    "feature_type_id": "road_segment",
                    "source_road_id": road["edge_id"],
                    "road_class": road["road_class"],
                    "source_segment_index": segment_index,
                    "piece_index": piece["piece_index"],
                    "geometry": [list(piece["start"]), list(piece["end"])],
                })
                for endpoint, connector_ids in (
                    (piece["start"], piece["start_connectors"]),
                    (piece["end"], piece["end_connectors"]),
                ):
                    for connector_id in connector_ids:
                        candidate = {
                            "connector_id": connector_id,
                            "source_road_id": road["edge_id"],
                            "position": list(endpoint),
                        }
                        previous = seam_map.get(connector_id)
                        if previous is not None and previous != candidate:
                            raise ChunkValidationError("SEAM_CONNECTOR_ID_COLLISION", (connector_id,))
                        seam_map[connector_id] = candidate

    landmark_descriptors = [
        {
            "landmark_id": str(item["landmark_id"]),
            "district_id": str(item["district_id"]),
            "archetype_id": str(item["archetype_id"]),
            "position": [float(item["x"]), float(item["z"])],
        }
        for item in macro_model.landmark_anchors
        if min_x <= float(item["x"]) < max_x and min_z <= float(item["z"]) < max_z
    ]
    landmark_descriptors.sort(key=lambda item: item["landmark_id"])
    features.sort(key=lambda item: item["feature_id"])
    seams = [seam_map[identity] for identity in sorted(seam_map)]
    district_refs = sorted(
        district["district_id"]
        for district in macro_model.districts
        if min_x <= district["x"] < max_x and min_z <= district["z"] < max_z
    )
    base = {
        "chunk_key": _key_record(key),
        "chunk_width": width,
        "chunk_depth": depth,
        "generator_version": macro_model.generator_version,
        "content_catalog_version": macro_model.content_catalog_version,
        "macro_model_hash": macro_model.canonical_model_hash,
        "district_refs": district_refs,
        "landmark_descriptors": landmark_descriptors,
        "feature_descriptors": features,
        "seam_connectors": seams,
        "navigation_metadata": {
            "road_feature_ids": [item["feature_id"] for item in features],
            "boundary_connector_ids": [item["connector_id"] for item in seams],
            "geometry_only": True,
        },
    }
    descriptor = {**base, "descriptor_hash": _digest(base)}
    validate_chunk_descriptor(descriptor)
    return descriptor




def project_district_placements(
    compositions: list[dict[str, Any]], key: ChunkKey, width: float, depth: float
) -> dict[str, Any]:
    min_x, min_z, max_x, max_z = chunk_bounds(key, width, depth)
    placements: list[dict[str, Any]] = []
    district_ids: set[str] = set()
    provenance: tuple[str, str, str] | None = None
    from p2_district_composer import validate_composition
    for composition in compositions:
        if not isinstance(composition, dict):
            raise ChunkValidationError("INVALID_DISTRICT_COMPOSITION")
        try:
            validate_composition(composition)
        except Exception as exc:
            raise ChunkValidationError("INVALID_DISTRICT_COMPOSITION") from exc
        current_provenance = (
            composition["world_seed"], composition["generator_version"],
            composition["content_catalog_version"],
        )
        if provenance is None:
            provenance = current_provenance
        elif current_provenance != provenance:
            raise ChunkValidationError("MIXED_DISTRICT_COMPOSITION_PROVENANCE")
        district_id = composition["district_id"]
        if district_id in district_ids:
            raise ChunkValidationError("DUPLICATE_DISTRICT_COMPOSITION", (district_id,))
        district_ids.add(district_id)
        for placement in composition["placements"]:
            x, z = placement["position"]
            if min_x <= x < max_x and min_z <= z < max_z:
                placements.append(deepcopy(placement))
    placements.sort(key=lambda item: item["placement_id"])
    ids = [item["placement_id"] for item in placements]
    if len(ids) != len(set(ids)):
        raise ChunkValidationError("DUPLICATE_CHUNK_DISTRICT_PLACEMENT")
    return {"chunk_key": _key_record(key), "placements": placements}




def project_local_streets(
    generation: dict[str, Any], key: ChunkKey, width: float, depth: float,
    expected_macro_hash: str,
) -> dict[str, Any]:
    bounds = chunk_bounds(key, width, depth)
    if not generation:
        return {"chunk_key": _key_record(key), "streets": []}
    base = dict(generation)
    digest = base.pop("local_street_generation_hash", None)
    if not isinstance(digest, str) or len(digest) != 64 or _digest(base) != digest:
        raise ChunkValidationError("LOCAL_STREET_GENERATION_HASH_MISMATCH")
    if (generation.get("local_street_generation_version") != LOCAL_STREET_GENERATION_VERSION
            or generation.get("macro_model_hash") != expected_macro_hash):
        raise ChunkValidationError("LOCAL_STREET_GENERATION_PROVENANCE_MISMATCH")
    projected = []
    min_x, min_z, max_x, max_z = bounds
    for street in generation.get("local_streets", []):
        if not isinstance(street, dict):
            raise ChunkValidationError("INVALID_LOCAL_STREET_RECORD")
        points, road_width = street.get("points"), street.get("road_width")
        if (not street.get("street_id") or not street.get("district_id")
                or not isinstance(points, list) or len(points) != 2
                or type(road_width) not in (int, float) or not math.isfinite(road_width) or road_width <= 0
                or any(not isinstance(point, list) or len(point) != 2
                       or any(type(value) not in (int, float) or not math.isfinite(value) for value in point)
                       for point in points)):
            raise ChunkValidationError("INVALID_LOCAL_STREET_RECORD")
        clipped = _clip_segment_to_bounds(points[0], points[1], bounds)
        if clipped is None:
            continue
        start, finish = clipped
        length = math.hypot(finish[0] - start[0], finish[1] - start[1])
        if length <= 1e-9:
            continue
        record = deepcopy(street)
        record["points"] = [start, finish]
        record["chunk_segment_length"] = length
        projected.append(record)
    projected.sort(key=lambda item: (item["street_id"], canonical_json(item["points"])))
    return {"chunk_key": _key_record(key), "streets": projected}



def project_district_surfaces(
    regions: list[dict[str, Any]], key: ChunkKey, width: float, depth: float,
) -> dict[str, Any]:
    min_x, min_z, max_x, max_z = chunk_bounds(key, width, depth)
    projected: list[dict[str, Any]] = []
    seen_ids: set[str] = set()
    for region in regions:
        if not isinstance(region, dict):
            raise ChunkValidationError("INVALID_DISTRICT_SURFACE_REGION")
        district_id = str(region.get("district_id", ""))
        family = str(region.get("family", ""))
        raw_polygon = region.get("polygon", [])
        if not district_id or not family or not isinstance(raw_polygon, list) or len(raw_polygon) < 3 or district_id in seen_ids:
            raise ChunkValidationError("INVALID_DISTRICT_SURFACE_REGION")
        seen_ids.add(district_id)
        polygon: list[tuple[float, float]] = []
        for point in raw_polygon:
            if (not isinstance(point, list) or len(point) != 2
                    or any(type(value) not in (int, float) or not math.isfinite(float(value)) for value in point)):
                raise ChunkValidationError("INVALID_DISTRICT_SURFACE_POLYGON")
            polygon.append((float(point[0]), float(point[1])))
        clipped = _clip_polygon_to_bounds(polygon, (min_x, min_z, max_x, max_z))
        clipped = _deduplicate_polygon_points(clipped)
        if len(clipped) < 3:
            continue
        area = _polygon_area(clipped)
        if not math.isfinite(area) or area <= 1e-9:
            continue
        projected.append({
            "district_id": district_id, "family": family,
            "points": [[point[0], point[1]] for point in clipped], "area": area,
        })
    projected.sort(key=lambda item: item["district_id"])
    return {"chunk_key": _key_record(key), "surfaces": projected}


def _clip_polygon_to_bounds(
    polygon: list[tuple[float, float]],
    bounds: tuple[float, float, float, float],
) -> list[tuple[float, float]]:
    min_x, min_z, max_x, max_z = bounds
    clipped = list(polygon)
    clipped = _clip_polygon_axis(clipped, 0, min_x, True)
    clipped = _clip_polygon_axis(clipped, 0, max_x, False)
    clipped = _clip_polygon_axis(clipped, 1, min_z, True)
    clipped = _clip_polygon_axis(clipped, 1, max_z, False)
    return clipped


def _clip_polygon_axis(
    polygon: list[tuple[float, float]], axis: int, limit: float, keep_greater: bool,
) -> list[tuple[float, float]]:
    output: list[tuple[float, float]] = []
    if len(polygon) < 3:
        return output
    for index, current in enumerate(polygon):
        previous = polygon[(index - 1) % len(polygon)]
        previous_value = previous[axis]
        current_value = current[axis]
        previous_inside = previous_value >= limit - 1e-9 if keep_greater else previous_value <= limit + 1e-9
        current_inside = current_value >= limit - 1e-9 if keep_greater else current_value <= limit + 1e-9
        if previous_inside and current_inside:
            output.append(current)
        elif previous_inside and not current_inside:
            output.append(_polygon_boundary_intersection(previous, current, axis, limit))
        elif not previous_inside and current_inside:
            output.append(_polygon_boundary_intersection(previous, current, axis, limit))
            output.append(current)
    return output


def _polygon_boundary_intersection(
    start: tuple[float, float], finish: tuple[float, float], axis: int, limit: float,
) -> tuple[float, float]:
    denominator = finish[axis] - start[axis]
    if abs(denominator) <= 1e-9:
        return start
    t = max(0.0, min(1.0, (limit - start[axis]) / denominator))
    return (start[0] + (finish[0] - start[0]) * t, start[1] + (finish[1] - start[1]) * t)


def _deduplicate_polygon_points(points: list[tuple[float, float]]) -> list[tuple[float, float]]:
    result: list[tuple[float, float]] = []
    for point in points:
        if not result or math.dist(result[-1], point) > 1e-9:
            result.append(point)
    if len(result) > 1 and math.dist(result[0], result[-1]) <= 1e-9:
        result.pop()
    return result


def _polygon_area(points: list[tuple[float, float]]) -> float:
    return abs(sum(
        points[index][0] * points[(index + 1) % len(points)][1]
        - points[(index + 1) % len(points)][0] * points[index][1]
        for index in range(len(points))
    )) * 0.5


def _clip_segment_to_bounds(start: list[float], finish: list[float], bounds: tuple[float, float, float, float]):
    x0, z0 = float(start[0]), float(start[1])
    dx, dz = float(finish[0]) - x0, float(finish[1]) - z0
    t_min, t_max = 0.0, 1.0
    p_values = (-dx, dx, -dz, dz)
    q_values = (x0 - bounds[0], bounds[2] - x0, z0 - bounds[1], bounds[3] - z0)
    for p_value, q_value in zip(p_values, q_values):
        if abs(p_value) <= 1e-9:
            if q_value < -1e-9:
                return None
            continue
        ratio = q_value / p_value
        if p_value < 0:
            if ratio > t_max:
                return None
            t_min = max(t_min, ratio)
        else:
            if ratio < t_min:
                return None
            t_max = min(t_max, ratio)
        if t_min > t_max:
            return None
    return ([x0 + dx * t_min, z0 + dz * t_min],
            [x0 + dx * t_max, z0 + dz * t_max])


def validate_chunk_descriptor(descriptor: dict[str, Any]) -> None:
    base = deepcopy(descriptor)
    digest = base.pop("descriptor_hash", None)
    if not isinstance(digest, str) or _digest(base) != digest:
        raise ChunkValidationError("CHUNK_DESCRIPTOR_HASH_MISMATCH")
    key = descriptor.get("chunk_key")
    if not isinstance(key, dict) or set(key) != {"x", "z"}:
        raise ChunkValidationError("INVALID_CHUNK_KEY")
    if type(key["x"]) is not int or type(key["z"]) is not int:
        raise ChunkValidationError("INVALID_CHUNK_KEY")
    for field in ("generator_version", "content_catalog_version", "macro_model_hash"):
        if not descriptor.get(field):
            raise ChunkValidationError("MISSING_CHUNK_PROVENANCE", (field,))
    if (not isinstance(descriptor.get("chunk_width"), (int, float))
        or not isinstance(descriptor.get("chunk_depth"), (int, float))
        or not math.isfinite(descriptor["chunk_width"]) or not math.isfinite(descriptor["chunk_depth"])
        or descriptor["chunk_width"] <= 0 or descriptor["chunk_depth"] <= 0):
        raise ChunkValidationError("INVALID_CHUNK_DIMENSIONS")
    bounds = chunk_bounds(ChunkKey(key["x"], key["z"]), descriptor["chunk_width"], descriptor["chunk_depth"])
    landmark_records = descriptor.get("landmark_descriptors", [])
    landmark_ids = [item.get("landmark_id", "") for item in landmark_records]
    if landmark_ids != sorted(set(landmark_ids)) or any(not identity for identity in landmark_ids):
        raise ChunkValidationError("NONCANONICAL_CHUNK_LANDMARK_ORDER")
    min_x, min_z, max_x, max_z = bounds
    for landmark in landmark_records:
        position = landmark.get("position", [])
        if (not landmark.get("district_id") or not landmark.get("archetype_id") or len(position) != 2
            or any(not isinstance(value, (int, float)) or not math.isfinite(value) for value in position)
            or not (min_x <= position[0] < max_x and min_z <= position[1] < max_z)):
            raise ChunkValidationError("INVALID_CHUNK_LANDMARK", (landmark.get("landmark_id", ""),))
    feature_ids = [item["feature_id"] for item in descriptor.get("feature_descriptors", [])]
    seam_ids = [item["connector_id"] for item in descriptor.get("seam_connectors", [])]
    if feature_ids != sorted(set(feature_ids)) or seam_ids != sorted(set(seam_ids)):
        raise ChunkValidationError("NONCANONICAL_CHUNK_DESCRIPTOR_ORDER")
    for feature in descriptor.get("feature_descriptors", []):
        if not feature.get("feature_id") or not feature.get("source_road_id") or not feature.get("road_class"):
            raise ChunkValidationError("INVALID_CHUNK_FEATURE")
        geometry = feature.get("geometry", [])
        if not isinstance(geometry, list) or len(geometry) != 2 or geometry[0] == geometry[1]:
            raise ChunkValidationError("INVALID_CHUNK_FEATURE_GEOMETRY", (feature["feature_id"],))
        for point in geometry:
            if (not isinstance(point, list) or len(point) != 2
                or any(not isinstance(value, (int, float)) or not math.isfinite(value) for value in point)
                or not (min_x <= point[0] <= max_x and min_z <= point[1] <= max_z)):
                raise ChunkValidationError("CHUNK_FEATURE_OUT_OF_BOUNDS", (feature["feature_id"],))
    for seam in descriptor.get("seam_connectors", []):
        position = seam.get("position", [])
        if (not isinstance(position, list) or len(position) != 2
            or any(not isinstance(value, (int, float)) or not math.isfinite(value) for value in position)):
            raise ChunkValidationError("INVALID_SEAM_CONNECTOR", (seam.get("connector_id", ""),))
        seam_x, seam_z = position
        on_boundary = (math.isclose(seam_x, min_x, rel_tol=0.0, abs_tol=1e-9) or math.isclose(seam_x, max_x, rel_tol=0.0, abs_tol=1e-9)
            or math.isclose(seam_z, min_z, rel_tol=0.0, abs_tol=1e-9) or math.isclose(seam_z, max_z, rel_tol=0.0, abs_tol=1e-9))
        if not on_boundary or not (min_x <= seam_x <= max_x and min_z <= seam_z <= max_z):
            raise ChunkValidationError("SEAM_CONNECTOR_OUT_OF_BOUNDS", (seam.get("connector_id", ""),))


def seal_chunk_delta(delta: dict[str, Any]) -> dict[str, Any]:
    candidate = deepcopy(delta)
    candidate.pop("integrity_hash", None)
    candidate["mutations"] = sorted(candidate.get("mutations", []), key=lambda item: item["mutation_id"])
    candidate["entity_records"] = sorted(candidate.get("entity_records", []), key=lambda item: item["entity_id"])
    candidate["tombstones"] = sorted(set(candidate.get("tombstones", [])))
    candidate["integrity_hash"] = _digest(candidate)
    validate_chunk_delta(candidate)
    return candidate


def empty_chunk_delta(key: ChunkKey) -> dict[str, Any]:
    return seal_chunk_delta({
        "chunk_key": _key_record(key),
        "delta_schema_version": 1,
        "revision": 0,
        "mutations": [],
        "entity_records": [],
        "tombstones": [],
        "last_simulation_time_usec": 0,
    })


def validate_chunk_delta(delta: dict[str, Any]) -> None:
    base = deepcopy(delta)
    digest = base.pop("integrity_hash", None)
    if not isinstance(digest, str) or _digest(base) != digest:
        raise ChunkValidationError("CHUNK_DELTA_INTEGRITY_MISMATCH")
    key = delta.get("chunk_key")
    if not isinstance(key, dict) or set(key) != {"x", "z"} or type(key["x"]) is not int or type(key["z"]) is not int:
        raise ChunkValidationError("INVALID_CHUNK_KEY")
    if type(delta.get("delta_schema_version")) is not int or delta["delta_schema_version"] != 1:
        raise ChunkValidationError("UNSUPPORTED_CHUNK_DELTA_SCHEMA")
    if type(delta.get("revision")) is not int or delta["revision"] < 0:
        raise ChunkValidationError("INVALID_CHUNK_DELTA_REVISION")
    if type(delta.get("last_simulation_time_usec")) is not int or delta["last_simulation_time_usec"] < 0:
        raise ChunkValidationError("INVALID_CHUNK_DELTA_TIME")
    mutations = delta.get("mutations", [])
    entity_records = delta.get("entity_records", [])
    tombstones = delta.get("tombstones", [])
    if not isinstance(mutations, list) or not isinstance(entity_records, list) or not isinstance(tombstones, list):
        raise ChunkValidationError("INVALID_CHUNK_DELTA_COLLECTIONS")
    if any(not isinstance(item, dict) for item in mutations + entity_records):
        raise ChunkValidationError("INVALID_CHUNK_DELTA_RECORD")
    mutation_ids = [item.get("mutation_id", "") for item in mutations]
    if mutation_ids != sorted(set(mutation_ids)) or any(not identity for identity in mutation_ids):
        raise ChunkValidationError("DUPLICATE_OR_NONCANONICAL_MUTATION_ID")
    for mutation in mutations:
        if not mutation.get("mutation_type_id") or type(mutation.get("state_schema_version")) is not int or mutation["state_schema_version"] < 1:
            raise ChunkValidationError("INVALID_MUTATION_SCHEMA", (mutation.get("mutation_id", ""),))
        if not isinstance(mutation.get("payload"), dict):
            raise ChunkValidationError("INVALID_MUTATION_PAYLOAD", (mutation.get("mutation_id", ""),))
        try:
            canonical_json(mutation["payload"])
        except (TypeError, ValueError) as exc:
            raise ChunkValidationError("NONCANONICAL_MUTATION_PAYLOAD", (mutation.get("mutation_id", ""),)) from exc
    entity_ids = [item.get("entity_id", "") for item in entity_records]
    if entity_ids != sorted(set(entity_ids)) or any(not identity for identity in entity_ids):
        raise ChunkValidationError("DUPLICATE_OR_NONCANONICAL_CHUNK_ENTITY_ID")
    for record in entity_records:
        if not record.get("entity_type_id") or type(record.get("entity_schema_version")) is not int or record["entity_schema_version"] < 1:
            raise ChunkValidationError("INVALID_CHUNK_ENTITY_SCHEMA", (record.get("entity_id", ""),))
        if type(record.get("state_revision")) is not int or record["state_revision"] < 0:
            raise ChunkValidationError("INVALID_CHUNK_ENTITY_REVISION", (record.get("entity_id", ""),))
    if tombstones != sorted(set(tombstones)) or any(not isinstance(identity, str) or not identity for identity in tombstones):
        raise ChunkValidationError("INVALID_CHUNK_TOMBSTONES")


def commit_chunk_delta(
    current: dict[str, Any], candidate: dict[str, Any], expected_revision: int
) -> dict[str, Any]:
    validate_chunk_delta(current)
    validate_chunk_delta(candidate)
    if current["chunk_key"] != candidate["chunk_key"]:
        raise ChunkValidationError("CHUNK_DELTA_KEY_MISMATCH")
    if current["revision"] != expected_revision or candidate["revision"] != expected_revision + 1:
        raise ChunkValidationError("CHUNK_DELTA_REVISION_CONFLICT")
    if candidate["last_simulation_time_usec"] < current["last_simulation_time_usec"]:
        raise ChunkValidationError("CHUNK_DELTA_TIME_REGRESSION")
    return deepcopy(candidate)


def apply_chunk_delta(descriptor: dict[str, Any], delta: dict[str, Any]) -> dict[str, Any]:
    validate_chunk_descriptor(descriptor)
    validate_chunk_delta(delta)
    if descriptor["chunk_key"] != delta["chunk_key"]:
        raise ChunkValidationError("CHUNK_DELTA_KEY_MISMATCH")
    return {
        "descriptor_hash": descriptor["descriptor_hash"],
        "generated_features": deepcopy(descriptor["feature_descriptors"]),
        "mutations_by_id": {item["mutation_id"]: deepcopy(item) for item in delta["mutations"]},
        "chunk_entities_by_id": {item["entity_id"]: deepcopy(item) for item in delta["entity_records"]},
        "tombstones": list(delta["tombstones"]),
        "revision": delta["revision"],
        "last_simulation_time_usec": delta["last_simulation_time_usec"],
    }


def validate_entity_registry(records: dict[str, dict[str, Any]], world_id: str) -> None:
    if not world_id:
        raise ChunkValidationError("INVALID_WORLD_ID")
    for entity_id, record in records.items():
        if entity_id != record.get("entity_id") or record.get("world_id") != world_id:
            raise ChunkValidationError("ENTITY_REGISTRY_IDENTITY_MISMATCH", (entity_id,))
        if not record.get("entity_type_id") or type(record.get("entity_schema_version")) is not int or record["entity_schema_version"] < 1:
            raise ChunkValidationError("INVALID_ENTITY_SCHEMA", (entity_id,))
        if type(record.get("state_revision")) is not int or record["state_revision"] < 0:
            raise ChunkValidationError("INVALID_ENTITY_REVISION", (entity_id,))
        position = record.get("position")
        if not isinstance(position, list) or len(position) != 3 or not all(
            isinstance(value, (int, float)) and math.isfinite(value) for value in position
        ):
            raise ChunkValidationError("INVALID_ENTITY_POSITION", (entity_id,))


def build_entity_spatial_index(
    records: dict[str, dict[str, Any]], world_id: str, width: float, depth: float
) -> dict[str, list[dict[str, Any]]]:
    validate_entity_registry(records, world_id)
    index: dict[str, list[dict[str, Any]]] = {}
    for entity_id, record in records.items():
        key = chunk_key_for_position(float(record["position"][0]), float(record["position"][2]), width, depth)
        encoded = f"{key.x},{key.z}"
        index.setdefault(encoded, []).append({
            "entity_id": entity_id,
            "state_revision": record["state_revision"],
        })
    return {
        key: sorted(values, key=lambda item: item["entity_id"])
        for key, values in sorted(index.items())
    }


def move_entity_transaction(
    records: dict[str, dict[str, Any]],
    world_id: str,
    entity_id: str,
    expected_revision: int,
    new_position: list[float],
    width: float,
    depth: float,
) -> dict[str, Any]:
    validate_entity_registry(records, world_id)
    if entity_id not in records:
        raise ChunkValidationError("ENTITY_NOT_FOUND", (entity_id,))
    if records[entity_id]["state_revision"] != expected_revision:
        raise ChunkValidationError("ENTITY_REVISION_CONFLICT", (entity_id,))
    if not isinstance(new_position, list) or len(new_position) != 3 or not all(
        isinstance(value, (int, float)) and math.isfinite(value) for value in new_position
    ):
        raise ChunkValidationError("INVALID_ENTITY_POSITION", (entity_id,))
    candidate = deepcopy(records)
    candidate[entity_id]["position"] = list(new_position)
    candidate[entity_id]["state_revision"] = expected_revision + 1
    key = chunk_key_for_position(float(new_position[0]), float(new_position[2]), width, depth)
    candidate[entity_id]["owner_chunk"] = _key_record(key)
    validate_entity_registry(candidate, world_id)
    return {
        "records": candidate,
        "spatial_index": build_entity_spatial_index(candidate, world_id, width, depth),
    }


class P2WorldEventQueue:
    """Generic deterministic at-least-once transport; adapters own atomic domain effects."""

    ENVELOPE_SCHEMA_VERSION = 1
    NAMESPACES = {"p2.world", "p3.zombie_ecology", "p4.community"}
    STATUSES = {"scheduled", "dispatched", "resolved", "cancelled", "quarantined"}

    def __init__(self) -> None:
        self.events: dict[str, dict[str, Any]] = {}
        self.inbox_receipts: dict[str, dict[str, Any]] = {}

    @classmethod
    def validate_event(cls, event: dict[str, Any]) -> None:
        required = {
            "event_id", "event_type_namespace", "event_type_id", "event_schema_version",
            "envelope_schema_version", "producer_id", "consumer_id", "created_at_sim_usec",
            "due_at_sim_usec", "scope", "payload", "status", "attempt_count",
        }
        if not isinstance(event, dict) or not required.issubset(event):
            raise ChunkValidationError("EVENT_FIELD_MISSING")
        for field in ("event_id", "event_type_id", "producer_id", "consumer_id"):
            if not isinstance(event[field], str) or not event[field]:
                raise ChunkValidationError("INVALID_EVENT_IDENTITY", (field,))
        if not isinstance(event["event_type_namespace"], str) or event["event_type_namespace"] not in cls.NAMESPACES:
            raise ChunkValidationError("UNKNOWN_EVENT_NAMESPACE")
        if type(event["event_schema_version"]) is not int or event["event_schema_version"] <= 0:
            raise ChunkValidationError("INVALID_EVENT_SCHEMA_VERSION")
        if type(event["envelope_schema_version"]) is not int or event["envelope_schema_version"] != cls.ENVELOPE_SCHEMA_VERSION:
            raise ChunkValidationError("UNSUPPORTED_EVENT_ENVELOPE_VERSION")
        if (
            type(event["created_at_sim_usec"]) is not int
            or type(event["due_at_sim_usec"]) is not int
            or event["created_at_sim_usec"] < 0
            or event["due_at_sim_usec"] < event["created_at_sim_usec"]
        ):
            raise ChunkValidationError("INVALID_EVENT_TIME")
        if not isinstance(event["scope"], dict) or not event["scope"]:
            raise ChunkValidationError("INVALID_EVENT_SCOPE")
        if not isinstance(event["status"], str) or event["status"] not in cls.STATUSES:
            raise ChunkValidationError("INVALID_EVENT_STATUS")
        if type(event["attempt_count"]) is not int or event["attempt_count"] < 0:
            raise ChunkValidationError("INVALID_EVENT_ATTEMPT_COUNT")
        if "resolution_id" in event and (not isinstance(event["resolution_id"], str) or not event["resolution_id"]):
            raise ChunkValidationError("INVALID_EVENT_RESOLUTION_ID")
        if event["status"] == "resolved" and "resolution_id" not in event:
            raise ChunkValidationError("RESOLVED_EVENT_MISSING_RESOLUTION_ID")
        if "causation_id" in event and not isinstance(event["causation_id"], str):
            raise ChunkValidationError("INVALID_EVENT_CAUSATION_ID")
        if "correlation_id" in event and not isinstance(event["correlation_id"], str):
            raise ChunkValidationError("INVALID_EVENT_CORRELATION_ID")
        if "last_error_code" in event and not isinstance(event["last_error_code"], str):
            raise ChunkValidationError("INVALID_EVENT_ERROR_CODE")
        try:
            canonical_json(event)
        except (TypeError, ValueError, MacroGenerationError) as exc:
            raise ChunkValidationError("NONCANONICAL_EVENT_PAYLOAD") from exc

    @staticmethod
    def _immutable_event(event: dict[str, Any]) -> dict[str, Any]:
        immutable = deepcopy(event)
        for field in ("status", "attempt_count", "resolution_id", "last_error_code"):
            immutable.pop(field, None)
        return immutable

    @staticmethod
    def _receipt_key(consumer_id: str, event_id: str) -> str:
        return canonical_json([consumer_id, event_id]).decode("utf-8")

    def schedule(self, event: dict[str, Any]) -> dict[str, Any]:
        candidate = deepcopy(event)
        self.validate_event(candidate)
        if candidate["status"] != "scheduled" or candidate["attempt_count"] != 0:
            raise ChunkValidationError("NEW_EVENT_MUST_BE_SCHEDULED")
        event_id = candidate["event_id"]
        current = self.events.get(event_id)
        if current is not None:
            if canonical_json(self._immutable_event(current)) == canonical_json(self._immutable_event(candidate)):
                return {"created": False, "event": deepcopy(current)}
            raise ChunkValidationError("EVENT_ID_CONTENT_CONFLICT", (event_id,))
        self.events[event_id] = candidate
        return {"created": True, "event": deepcopy(candidate)}

    def due_batch(self, simulation_time_usec: int) -> list[dict[str, Any]]:
        if type(simulation_time_usec) is not int or simulation_time_usec < 0:
            return []
        return [
            deepcopy(self.events[event_id])
            for event_id in sorted(self.events)
            if self.events[event_id]["status"] == "scheduled"
            and self.events[event_id]["due_at_sim_usec"] <= simulation_time_usec
        ]

    def pending_redelivery_batch(self) -> list[dict[str, Any]]:
        pending = []
        for event_id, event in self.events.items():
            key = self._receipt_key(event["consumer_id"], event_id)
            if event["status"] == "dispatched" and key not in self.inbox_receipts:
                pending.append(deepcopy(event))
        return sorted(pending, key=lambda item: (item["due_at_sim_usec"], item["event_id"]))

    def mark_dispatched(self, event_id: str) -> dict[str, Any]:
        event = self.events.get(event_id)
        if event is None:
            raise ChunkValidationError("UNKNOWN_EVENT")
        receipt_key = self._receipt_key(event["consumer_id"], event_id)
        if event["status"] == "scheduled":
            event["status"] = "dispatched"
        elif event["status"] != "dispatched" or receipt_key in self.inbox_receipts:
            raise ChunkValidationError("EVENT_NOT_DISPATCHABLE")
        event["attempt_count"] += 1
        return deepcopy(event)

    def record_inbox_receipt(
        self, consumer_id: str, event_id: str, resolution_id: str, result_hash: str
    ) -> dict[str, Any]:
        if (
            not consumer_id or not event_id or not resolution_id
            or not isinstance(result_hash, str) or len(result_hash) != 64
            or any(character not in "0123456789abcdef" for character in result_hash)
        ):
            raise ChunkValidationError("INVALID_INBOX_RECEIPT")
        event = self.events.get(event_id)
        if event is None or event["consumer_id"] != consumer_id:
            raise ChunkValidationError("INBOX_EVENT_CONSUMER_MISMATCH")
        key = self._receipt_key(consumer_id, event_id)
        receipt = {
            "consumer_id": consumer_id, "event_id": event_id,
            "resolution_id": resolution_id, "result_hash": result_hash,
        }
        current = self.inbox_receipts.get(key)
        if current is not None:
            if canonical_json(current) == canonical_json(receipt):
                return {"duplicate": True, "receipt": deepcopy(current)}
            raise ChunkValidationError("INBOX_RECEIPT_CONFLICT", (event_id,))
        if event["status"] != "dispatched":
            raise ChunkValidationError("INBOX_EVENT_CONSUMER_MISMATCH")
        self.inbox_receipts[key] = receipt
        return {"duplicate": False, "receipt": deepcopy(receipt)}

    def acknowledge_resolution(self, event_id: str) -> dict[str, Any]:
        event = self.events.get(event_id)
        if event is None:
            raise ChunkValidationError("UNKNOWN_EVENT")
        key = self._receipt_key(event["consumer_id"], event_id)
        if event["status"] != "dispatched" or key not in self.inbox_receipts:
            raise ChunkValidationError("DURABLE_INBOX_RECEIPT_REQUIRED")
        event["status"] = "resolved"
        event["resolution_id"] = self.inbox_receipts[key]["resolution_id"]
        return deepcopy(event)

    def cancel_before_dispatch(self, event_id: str) -> bool:
        event = self.events.get(event_id)
        if event is None or event["status"] != "scheduled":
            return False
        event["status"] = "cancelled"
        return True

    def quarantine(self, event_id: str, error_code: str) -> bool:
        event = self.events.get(event_id)
        if event is None or not error_code or event["status"] in {"resolved", "cancelled"}:
            return False
        if self._receipt_key(event["consumer_id"], event_id) in self.inbox_receipts:
            return False
        event["status"] = "quarantined"
        event["last_error_code"] = error_code
        return True

    def snapshot(self) -> dict[str, Any]:
        for event_id, event in self.events.items():
            self.validate_event(event)
            if event.get("event_id") != event_id:
                raise ChunkValidationError("EVENT_IDENTITY_INDEX_MISMATCH")
        for key, receipt in self.inbox_receipts.items():
            if not isinstance(receipt, dict):
                raise ChunkValidationError("INVALID_INBOX_RECEIPT")
            consumer_id, event_id = receipt.get("consumer_id"), receipt.get("event_id")
            resolution_id, result_hash = receipt.get("resolution_id"), receipt.get("result_hash")
            if (
                not isinstance(consumer_id, str) or not consumer_id
                or not isinstance(event_id, str) or not event_id
                or not isinstance(resolution_id, str) or not resolution_id
                or not isinstance(result_hash, str) or len(result_hash) != 64
                or any(character not in "0123456789abcdef" for character in result_hash)
            ):
                raise ChunkValidationError("INVALID_INBOX_RECEIPT")
            event = self.events.get(event_id)
            if (
                event is None or self._receipt_key(consumer_id, event_id) != key
                or event["consumer_id"] != consumer_id
                or event["status"] not in {"dispatched", "resolved"}
                or (event["status"] == "resolved" and event.get("resolution_id") != resolution_id)
            ):
                raise ChunkValidationError("INBOX_EVENT_STATE_MISMATCH")
        for event_id, event in self.events.items():
            key = self._receipt_key(event["consumer_id"], event_id)
            if event["status"] == "resolved" and key not in self.inbox_receipts:
                raise ChunkValidationError("RESOLVED_EVENT_MISSING_INBOX_RECEIPT")
        return {
            "envelope_schema_version": self.ENVELOPE_SCHEMA_VERSION,
            "events": [deepcopy(self.events[key]) for key in sorted(self.events)],
            "inbox_receipts": sorted(
                (deepcopy(receipt) for receipt in self.inbox_receipts.values()),
                key=lambda item: (item["consumer_id"], item["event_id"]),
            ),
        }

    @classmethod
    def restore_snapshot(cls, data: dict[str, Any]) -> "P2WorldEventQueue":
        if not isinstance(data, dict) or type(data.get("envelope_schema_version")) is not int or data.get("envelope_schema_version") != cls.ENVELOPE_SCHEMA_VERSION:
            raise ChunkValidationError("UNSUPPORTED_EVENT_QUEUE_SNAPSHOT")
        event_records, receipt_records = data.get("events"), data.get("inbox_receipts")
        if not isinstance(event_records, list) or not isinstance(receipt_records, list):
            raise ChunkValidationError("INVALID_EVENT_QUEUE_SNAPSHOT")
        queue = cls()
        previous_id = ""
        for event in event_records:
            cls.validate_event(event)
            event_id = event["event_id"]
            if event_id <= previous_id:
                raise ChunkValidationError("NONCANONICAL_EVENT_ORDER")
            previous_id = event_id
            queue.events[event_id] = deepcopy(event)
        previous_consumer = ""
        previous_event = ""
        for receipt in receipt_records:
            if not isinstance(receipt, dict):
                raise ChunkValidationError("INVALID_STORED_INBOX_RECEIPT")
            consumer_id, event_id = receipt.get("consumer_id"), receipt.get("event_id")
            resolution_id, result_hash = receipt.get("resolution_id"), receipt.get("result_hash")
            key = cls._receipt_key(consumer_id, event_id)
            if (
                not isinstance(consumer_id, str) or not consumer_id or not isinstance(event_id, str) or not event_id
                or not isinstance(resolution_id, str) or not resolution_id or not isinstance(result_hash, str) or len(result_hash) != 64 or any(ch not in "0123456789abcdef" for ch in result_hash)
                or event_id not in queue.events or queue.events[event_id]["consumer_id"] != consumer_id
                or (previous_consumer and (consumer_id < previous_consumer or (consumer_id == previous_consumer and event_id <= previous_event)))
            ):
                raise ChunkValidationError("INVALID_STORED_INBOX_RECEIPT")
            previous_consumer, previous_event = consumer_id, event_id
            event = queue.events[event_id]
            if event["status"] not in {"dispatched", "resolved"} or (
                event["status"] == "resolved" and event.get("resolution_id") != resolution_id
            ):
                raise ChunkValidationError("INBOX_EVENT_STATE_MISMATCH")
            queue.inbox_receipts[key] = deepcopy(receipt)
        for event_id, event in queue.events.items():
            key = cls._receipt_key(event["consumer_id"], event_id)
            if event["status"] == "resolved" and key not in queue.inbox_receipts:
                raise ChunkValidationError("RESOLVED_EVENT_MISSING_INBOX_RECEIPT")
        return queue




class P2RegionAggregateStore:
    """Opaque domain-owned aggregate envelopes; P2 does not interpret payload semantics."""

    DOMAIN_NAMESPACES = {"p3.zombie_ecology", "p4.community"}

    def __init__(self, world_id: str):
        self.world_id = world_id
        self.aggregates: dict[str, dict[str, Any]] = {}

    @staticmethod
    def _identity(record: dict[str, Any]) -> str:
        return canonical_json([str(record.get("domain_namespace", "")), str(record.get("region_id", ""))]).decode("utf-8")

    @classmethod
    def seal_aggregate(cls, record: dict[str, Any]) -> dict[str, Any]:
        candidate = deepcopy(record)
        candidate.pop("integrity_hash", None)
        candidate["integrity_hash"] = _digest(candidate)
        return candidate

    @classmethod
    def validate_aggregate(cls, record: dict[str, Any], expected_world_id: str = "") -> None:
        if not isinstance(record, dict):
            raise ChunkValidationError("INVALID_REGION_AGGREGATE")
        for field in ("world_id", "domain_namespace", "region_id"):
            if not isinstance(record.get(field), str) or not record[field]:
                raise ChunkValidationError("INVALID_REGION_AGGREGATE_IDENTITY", (field,))
        if expected_world_id and record["world_id"] != expected_world_id:
            raise ChunkValidationError("REGION_AGGREGATE_WORLD_MISMATCH")
        if record["domain_namespace"] not in cls.DOMAIN_NAMESPACES:
            raise ChunkValidationError("UNKNOWN_REGION_AGGREGATE_DOMAIN")
        for field in ("aggregate_schema_version", "revision", "last_simulation_time_usec"):
            minimum = 1 if field == "aggregate_schema_version" else 0
            if type(record.get(field)) is not int or record[field] < minimum:
                raise ChunkValidationError("INVALID_REGION_AGGREGATE_VERSION_OR_REVISION", (field,))
        if not isinstance(record.get("payload"), dict):
            raise ChunkValidationError("INVALID_REGION_AGGREGATE_PAYLOAD")
        base = deepcopy(record)
        digest = base.pop("integrity_hash", None)
        if not isinstance(digest, str) or _digest(base) != digest:
            raise ChunkValidationError("REGION_AGGREGATE_INTEGRITY_MISMATCH")

    def commit(self, candidate: dict[str, Any], expected_revision: int) -> dict[str, Any]:
        if type(expected_revision) is not int or expected_revision < 0:
            raise ChunkValidationError("INVALID_EXPECTED_REGION_REVISION")
        self.validate_aggregate(candidate, self.world_id)
        identity = self._identity(candidate)
        current = self.aggregates.get(identity, {})
        current_revision = int(current.get("revision", 0))
        if expected_revision != current_revision:
            raise ChunkValidationError("REGION_AGGREGATE_REVISION_CONFLICT", (candidate["region_id"],))
        if candidate["revision"] != expected_revision + 1:
            raise ChunkValidationError("REGION_AGGREGATE_REVISION_NOT_NEXT", (candidate["region_id"],))
        if candidate["last_simulation_time_usec"] < int(current.get("last_simulation_time_usec", 0)):
            raise ChunkValidationError("REGION_AGGREGATE_TIME_REGRESSION", (candidate["region_id"],))
        self.aggregates[identity] = deepcopy(candidate)
        return deepcopy(candidate)

    def get_aggregate(self, domain_namespace: str, region_id: str) -> dict[str, Any]:
        identity = self._identity({"domain_namespace": domain_namespace, "region_id": region_id})
        return deepcopy(self.aggregates.get(identity, {}))

    def snapshot_records(self) -> list[dict[str, Any]]:
        if any(not isinstance(identity, str) for identity in self.aggregates):
            raise ChunkValidationError("INVALID_REGION_AGGREGATE_STATE")
        records = []
        for identity in sorted(self.aggregates):
            record = self.aggregates[identity]
            self.validate_aggregate(record, self.world_id)
            if self._identity(record) != identity:
                raise ChunkValidationError("REGION_AGGREGATE_IDENTITY_INDEX_MISMATCH")
            records.append(deepcopy(record))
        return records

    @classmethod
    def restore_records(cls, records: list[dict[str, Any]], expected_world_id: str) -> "P2RegionAggregateStore":
        if not isinstance(records, list):
            raise ChunkValidationError("INVALID_STORED_REGION_AGGREGATES")
        store = cls(expected_world_id)
        previous_identity = ""
        for record in records:
            cls.validate_aggregate(record, expected_world_id)
            identity = cls._identity(record)
            if previous_identity and identity <= previous_identity:
                raise ChunkValidationError("NONCANONICAL_REGION_AGGREGATE_ORDER")
            previous_identity = identity
            store.aggregates[identity] = deepcopy(record)
        return store


class WorldPersistenceStore:
    """In-memory reference for the v5 DB-10 record-manifest snapshot inside the DB-09 atomic artifact."""

    def __init__(self, world_id: str, macro_model: Any, district_region_catalog: dict[str, Any] | None = None):
        validate_model(macro_model)
        if not world_id or macro_model.world_id != world_id:
            raise ChunkValidationError("WORLD_IDENTITY_MISMATCH")
        self.world_id = world_id
        self.macro_model = macro_model
        self.district_region_catalog = deepcopy(district_region_catalog or {})
        self.optional_records: dict[str, Any] = {}
        self.descriptors: dict[str, dict[str, Any]] = {}
        self.deltas: dict[str, dict[str, Any]] = {}
        self.entity_registry: dict[str, dict[str, Any]] = {}
        self.entity_spatial_index: dict[str, list[dict[str, Any]]] = {}
        self.loaded_chunks: set[str] = set()
        self.dirty_chunks: set[str] = set()
        self.snapshot_revision = 0
        self.event_queue = P2WorldEventQueue()
        self.region_aggregate_store = P2RegionAggregateStore(world_id)

    @staticmethod
    def _identity(key: ChunkKey) -> str:
        return f"{key.x},{key.z}"

    def load_chunk(self, key: ChunkKey, width: float, depth: float) -> dict[str, Any]:
        identity = self._identity(key)
        descriptor = self.descriptors.get(identity)
        if descriptor is None:
            descriptor = generate_chunk_descriptor(self.macro_model, key, width, depth)
            self.descriptors[identity] = descriptor
        else:
            validate_chunk_descriptor(descriptor)
            if descriptor["chunk_width"] != width or descriptor["chunk_depth"] != depth:
                raise ChunkValidationError("CHUNK_DIMENSION_MISMATCH", (identity,))
        delta = self.deltas.get(identity)
        if delta is None:
            delta = empty_chunk_delta(key)
            self.deltas[identity] = delta
        effective = apply_chunk_delta(descriptor, delta)
        self.loaded_chunks.add(identity)
        return effective

    def commit_delta(self, key: ChunkKey, candidate: dict[str, Any], expected_revision: int) -> dict[str, Any]:
        identity = self._identity(key)
        if identity not in self.descriptors:
            raise ChunkValidationError("CHUNK_DESCRIPTOR_NOT_REGISTERED")
        if identity not in self.loaded_chunks:
            raise ChunkValidationError("CHUNK_NOT_ACTIVE")
        current = self.deltas.get(identity, empty_chunk_delta(key))
        committed = commit_chunk_delta(current, candidate, expected_revision)
        self.deltas[identity] = committed
        self.dirty_chunks.discard(identity)
        self.snapshot_revision += 1
        return deepcopy(committed)

    def mark_chunk_dirty(self, key: ChunkKey) -> None:
        identity = self._identity(key)
        if identity not in self.loaded_chunks:
            raise ChunkValidationError("CHUNK_NOT_ACTIVE")
        self.dirty_chunks.add(identity)

    def capture_chunk_delta(self, key: ChunkKey) -> dict[str, Any]:
        identity = self._identity(key)
        if identity not in self.loaded_chunks or identity not in self.deltas:
            raise ChunkValidationError("CHUNK_NOT_ACTIVE")
        delta = deepcopy(self.deltas[identity])
        validate_chunk_delta(delta)
        return {"delta": delta, "revision": delta["revision"]}

    def unload_chunk(self, key: ChunkKey) -> bool:
        identity = self._identity(key)
        if identity not in self.loaded_chunks or identity in self.dirty_chunks:
            return False
        self.loaded_chunks.remove(identity)
        return True

    def rebuild_entity_index(self, width: float, depth: float) -> dict[str, list[dict[str, Any]]]:
        self.entity_spatial_index = build_entity_spatial_index(
            self.entity_registry, self.world_id, width, depth
        )
        return deepcopy(self.entity_spatial_index)

    def move_entity(
        self, entity_id: str, expected_revision: int, new_position: list[float],
        width: float, depth: float
    ) -> None:
        result = move_entity_transaction(
            self.entity_registry, self.world_id, entity_id, expected_revision,
            new_position, width, depth,
        )
        self.entity_registry = result["records"]
        self.entity_spatial_index = result["spatial_index"]
        self.snapshot_revision += 1

    def register_entity(self, record: dict[str, Any], width: float, depth: float) -> None:
        entity_id = str(record.get("entity_id", ""))
        if not entity_id or entity_id in self.entity_registry:
            raise ChunkValidationError("DUPLICATE_ENTITY_ID", (entity_id,))
        candidate = deepcopy(self.entity_registry)
        candidate[entity_id] = deepcopy(record)
        index = build_entity_spatial_index(candidate, self.world_id, width, depth)
        self.entity_registry = candidate
        self.entity_spatial_index = index
        self.snapshot_revision += 1

    def commit_region_aggregate(self, candidate: dict[str, Any], expected_revision: int) -> dict[str, Any]:
        if self.region_aggregate_store.world_id != self.world_id:
            raise ChunkValidationError("REGION_AGGREGATE_STORE_WORLD_MISMATCH")
        result = self.region_aggregate_store.commit(candidate, expected_revision)
        if result.get("ok", False):
            self.snapshot_revision += 1
        return result

    def commit_region_aggregate_and_event(
        self, candidate: dict[str, Any], expected_revision: int, event: dict[str, Any]
    ) -> dict[str, Any]:
        if self.region_aggregate_store.world_id != self.world_id:
            raise ChunkValidationError("REGION_AGGREGATE_STORE_WORLD_MISMATCH")
        staged_aggregates = P2RegionAggregateStore.restore_records(
            self.region_aggregate_store.snapshot_records(), self.world_id
        )
        staged_queue = P2WorldEventQueue.restore_snapshot(self.event_queue.snapshot())
        aggregate_result = staged_aggregates.commit(candidate, expected_revision)
        event_result = staged_queue.schedule(event)
        if not event_result["created"]:
            raise ChunkValidationError("DUPLICATE_EVENT_TRANSACTION")
        self.region_aggregate_store = staged_aggregates
        self.event_queue = staged_queue
        self.snapshot_revision += 1
        return {"aggregate": aggregate_result, "event": event_result["event"]}

    def commit_region_aggregate_and_receipt(
        self, candidate: dict[str, Any], expected_revision: int,
        consumer_id: str, event_id: str, resolution_id: str,
    ) -> dict[str, Any]:
        if self.region_aggregate_store.world_id != self.world_id:
            raise ChunkValidationError("REGION_AGGREGATE_STORE_WORLD_MISMATCH")
        staged_aggregates = P2RegionAggregateStore.restore_records(
            self.region_aggregate_store.snapshot_records(), self.world_id
        )
        staged_queue = P2WorldEventQueue.restore_snapshot(self.event_queue.snapshot())
        aggregate_result = staged_aggregates.commit(candidate, expected_revision)
        receipt_result = staged_queue.record_inbox_receipt(
            consumer_id, event_id, resolution_id, candidate.get("integrity_hash", "")
        )
        event_result = staged_queue.acknowledge_resolution(event_id)
        self.region_aggregate_store = staged_aggregates
        self.event_queue = staged_queue
        self.snapshot_revision += 1
        return {"aggregate": aggregate_result, "receipt": receipt_result["receipt"], "event": event_result}

    def get_region_aggregate(self, domain_namespace: str, region_id: str) -> dict[str, Any]:
        return self.region_aggregate_store.get_aggregate(domain_namespace, region_id)

    def schedule_event(self, event: dict[str, Any]) -> dict[str, Any]:
        result = self.event_queue.schedule(event)
        if result["created"]:
            self.snapshot_revision += 1
        return result

    def mark_event_dispatched(self, event_id: str) -> dict[str, Any]:
        result = self.event_queue.mark_dispatched(event_id)
        self.snapshot_revision += 1
        return result

    def record_event_inbox_receipt(
        self, consumer_id: str, event_id: str, resolution_id: str, result_hash: str
    ) -> dict[str, Any]:
        result = self.event_queue.record_inbox_receipt(consumer_id, event_id, resolution_id, result_hash)
        if not result["duplicate"]:
            self.snapshot_revision += 1
        return result

    def acknowledge_event_resolution(self, event_id: str) -> dict[str, Any]:
        result = self.event_queue.acknowledge_resolution(event_id)
        self.snapshot_revision += 1
        return result

    def cancel_event_before_dispatch(self, event_id: str) -> bool:
        changed = self.event_queue.cancel_before_dispatch(event_id)
        if changed:
            self.snapshot_revision += 1
        return changed

    def quarantine_event(self, event_id: str, error_code: str) -> bool:
        changed = self.event_queue.quarantine(event_id, error_code)
        if changed:
            self.snapshot_revision += 1
        return changed

    def snapshot(self) -> bytes:
        if not self.world_id or self.macro_model.world_id != self.world_id:
            raise ChunkValidationError("WORLD_IDENTITY_MISMATCH")
        if self.region_aggregate_store.world_id != self.world_id:
            raise ChunkValidationError("REGION_AGGREGATE_STORE_WORLD_MISMATCH")
        event_queue_snapshot = self.event_queue.snapshot()
        for event_id, event in self.event_queue.events.items():
            scope = event.get("scope")
            if not isinstance(scope, dict):
                raise ChunkValidationError("INVALID_EVENT_SCOPE", (event_id,))
            event_world_id = scope.get("world_id")
            if event_world_id is not None and event_world_id != self.world_id:
                raise ChunkValidationError("EVENT_WORLD_MISMATCH", (event_id,))
        if self.dirty_chunks:
            raise ChunkValidationError("UNCOMMITTED_CHUNK_MUTATIONS", tuple(self.dirty_chunks))
        for identity, descriptor in self.descriptors.items():
            if not isinstance(identity, str) or not isinstance(descriptor, dict):
                raise ChunkValidationError("INVALID_CHUNK_DESCRIPTOR_STATE")
            validate_chunk_descriptor(descriptor)
            key_data = descriptor.get("chunk_key")
            if (not isinstance(key_data, dict) or type(key_data.get("x")) is not int
                    or type(key_data.get("z")) is not int):
                raise ChunkValidationError("INVALID_CHUNK_DESCRIPTOR_STATE", (identity,))
            key = ChunkKey(key_data["x"], key_data["z"])
            if identity != self._identity(key):
                raise ChunkValidationError("CHUNK_DESCRIPTOR_IDENTITY_INDEX_MISMATCH", (identity,))
            regenerated = generate_chunk_descriptor(
                self.macro_model, key, descriptor["chunk_width"], descriptor["chunk_depth"]
            )
            if regenerated != descriptor:
                raise ChunkValidationError("CHUNK_DESCRIPTOR_MACRO_MISMATCH", (identity,))
        for identity, delta in self.deltas.items():
            if not isinstance(identity, str) or not isinstance(delta, dict):
                raise ChunkValidationError("INVALID_CHUNK_DELTA_STATE")
            validate_chunk_delta(delta)
            key_data = delta.get("chunk_key")
            if (not isinstance(key_data, dict) or type(key_data.get("x")) is not int
                    or type(key_data.get("z")) is not int):
                raise ChunkValidationError("INVALID_CHUNK_DELTA_STATE", (identity,))
            if identity not in self.descriptors or identity != self._identity(ChunkKey(key_data["x"], key_data["z"])):
                raise ChunkValidationError("ORPHAN_OR_MISMATCHED_CHUNK_DELTA", (identity,))
        validate_entity_registry(self.entity_registry, self.world_id)
        macro_bytes = serialize_macro_snapshot(self.macro_model)
        if not self._validate_optional_records(self.optional_records):
            raise ChunkValidationError("INVALID_OPTIONAL_RECORDS")
        if self.district_region_catalog and not self._validate_region_catalog_envelope(self.district_region_catalog, self.macro_model):
            raise ChunkValidationError("INVALID_DISTRICT_REGION_CATALOG")
        base = {
            "snapshot_schema_version": 5,
            "world_id": self.world_id,
            "macro_model_hash": self.macro_model.canonical_model_hash,
            "macro_snapshot": macro_bytes.decode("utf-8"),
            "district_region_catalog": deepcopy(self.district_region_catalog),
            "optional_records": deepcopy(self.optional_records),
            "snapshot_revision": self.snapshot_revision,
            "chunk_descriptors": [self.descriptors[key] for key in sorted(self.descriptors)],
            "chunk_deltas": [self.deltas[key] for key in sorted(self.deltas)],
            "entity_registry": {key: self.entity_registry[key] for key in sorted(self.entity_registry)},
            "event_queue": event_queue_snapshot,
            "region_aggregates": self.region_aggregate_store.snapshot_records(),
        }
        base["record_manifest"] = self._build_record_manifest(base)
        envelope = {**base, "integrity_hash": _digest(base)}
        return canonical_json(envelope)






    @staticmethod
    def _validate_region_catalog_envelope(catalog: dict[str, Any], macro_model: Any) -> bool:
        if catalog.get("content_catalog_version") != macro_model.content_catalog_version:
            return False
        region_records = catalog.get("regions")
        if not isinstance(region_records, list) or any(not isinstance(item, dict) for item in region_records):
            return False
        region_ids = sorted(str(item.get("district_id", "")) for item in region_records)
        expected_region_ids = sorted(str(item.get("district_id", "")) for item in macro_model.districts)
        if region_ids != expected_region_ids or len(region_ids) != len(region_records):
            return False
        version = catalog.get("catalog_version")
        if version == "district_regions_v2":
            numeric_fields = ("parcel_frontage_width", "parcel_depth", "local_street_spacing", "local_street_length", "local_road_width")
            if any(type(catalog.get(field)) not in (int, float) or not math.isfinite(float(catalog[field])) or float(catalog[field]) <= 0 for field in numeric_fields):
                return False
            if type(catalog.get("max_candidate_sites")) is not int or catalog["max_candidate_sites"] <= 0:
                return False
            if type(catalog.get("max_local_street_segments")) is not int or catalog["max_local_street_segments"] <= 0:
                return False
        elif version != "district_regions_v1":
            return False
        base = dict(catalog)
        digest = base.pop("canonical_catalog_hash", None)
        return isinstance(digest, str) and len(digest) == 64 and _digest(base) == digest

    @staticmethod
    def _migrate_region_catalog(catalog: dict[str, Any]) -> dict[str, Any]:
        version = catalog.get("catalog_version")
        if version == "district_regions_v2":
            return deepcopy(catalog)
        if version != "district_regions_v1":
            return {}
        migrated = deepcopy(catalog)
        migrated["catalog_version"] = "district_regions_v2"
        migrated["max_candidate_sites"] = max(int(migrated.get("max_candidate_sites", 0)), 2048)
        migrated["parcel_frontage_width"] = 10.0
        migrated["parcel_depth"] = 8.0
        migrated["local_street_spacing"] = 36.0
        migrated["local_street_length"] = 24.0
        migrated["local_road_width"] = 3.5
        migrated["max_local_street_segments"] = 512
        migrated.pop("canonical_catalog_hash", None)
        migrated["canonical_catalog_hash"] = _digest(migrated)
        return migrated

    @staticmethod
    def _validate_optional_records(records: dict[str, Any]) -> bool:
        for stable_key, record in records.items():
            if (not isinstance(stable_key, str) or not stable_key
                    or not isinstance(record, dict) or type(record.get("schema_version")) is not int
                    or record["schema_version"] < 1
                    or ("revision" in record and (type(record["revision"]) is not int or record["revision"] < 0))):
                return False
        return True

    @staticmethod
    def _build_record_manifest(snapshot_data: dict[str, Any], manifest_schema_version: int = 2) -> dict[str, Any]:
        if type(manifest_schema_version) is not int or manifest_schema_version not in {1, 2}:
            raise ChunkValidationError("UNSUPPORTED_WORLD_RECORD_MANIFEST")
        try:
            macro_envelope = json.loads(snapshot_data.get("macro_snapshot", "{}"))
        except (TypeError, ValueError):
            macro_envelope = {}
        macro_model = macro_envelope.get("model", {}) if isinstance(macro_envelope, dict) else {}
        entries: list[dict[str, Any]] = []

        def append(record_type: str, stable_key: str, schema_version: int, revision: int, value: Any) -> None:
            record_bytes = canonical_json(value)
            entries.append({
                "record_type": record_type, "stable_key": stable_key,
                "schema_version": schema_version, "byte_length": len(record_bytes),
                "revision": revision, "record_hash": hashlib.sha256(record_bytes).hexdigest(),
            })

        def append_mapping(record_type: str, records: Any, schema_field: str, default_revision: int) -> None:
            if not isinstance(records, dict):
                append(record_type, "$collection", 1, default_revision, records)
                return
            if not records:
                append(record_type, "$collection", 1, default_revision, {})
                return
            for key in sorted(records, key=str):
                record = records[key]
                schema_version = int(record.get(schema_field, 1)) if isinstance(record, dict) else 1
                revision = int(record.get("revision", record.get("state_revision", default_revision))) if isinstance(record, dict) else default_revision
                append(record_type, str(key), schema_version, revision, record)

        def append_sequence(record_type: str, records: Any, key_field: str, schema_field: str, default_revision: int) -> None:
            if not isinstance(records, list):
                append(record_type, "$collection", 1, default_revision, records)
                return
            if not records:
                append(record_type, "$collection", 1, default_revision, [])
                return
            for record in records:
                if not isinstance(record, dict):
                    append(record_type, "$collection", 1, default_revision, records)
                    return
                if record_type == "region_aggregates" and manifest_schema_version == 2:
                    stable_key = canonical_json([
                        str(record.get("domain_namespace", "")), str(record.get("region_id", ""))
                    ]).decode("utf-8")
                else:
                    stable_key = canonical_json(record.get(key_field, {})).decode("utf-8")
                schema_version = int(record.get(schema_field, 1))
                revision = int(record.get("revision", record.get("state_revision", default_revision)))
                append(record_type, stable_key, schema_version, revision, record)

        world_revision = int(snapshot_data.get("world_revision", 0))
        append("macro_snapshot", "macro", int(macro_envelope.get("macro_schema_version", 0)) if isinstance(macro_envelope, dict) else 0,
               world_revision, snapshot_data.get("macro_snapshot", ""))
        append("district_region_catalog", "region_catalog", 1, world_revision,
               snapshot_data.get("district_region_catalog", {}))
        append_sequence("chunk_descriptors", snapshot_data.get("chunk_descriptors", []),
                        "chunk_key", "descriptor_schema_version", world_revision)
        append_sequence("chunk_deltas", snapshot_data.get("chunk_deltas", []),
                        "chunk_key", "delta_schema_version", world_revision)
        append_mapping("entity_registry", snapshot_data.get("entity_registry", {}),
                       "entity_schema_version", world_revision)
        event_queue = snapshot_data.get("event_queue", {})
        if not isinstance(event_queue, dict):
            event_queue = {}
        append("event_queue", "event_queue", int(event_queue.get("envelope_schema_version", 1)),
               world_revision, event_queue)
        append_sequence("region_aggregates", snapshot_data.get("region_aggregates", []),
                        "district_id", "aggregate_schema_version", world_revision)
        append_mapping("optional_records", snapshot_data.get("optional_records", {}),
                       "schema_version", world_revision)
        metadata = {
            "snapshot_schema_version": int(snapshot_data.get("snapshot_schema_version", 5)),
            "world_id": str(snapshot_data.get("world_id", "")),
            "snapshot_revision": int(snapshot_data.get("snapshot_revision", 0)),
            "world_revision": world_revision,
            "macro_model_hash": str(macro_envelope.get("canonical_model_hash", "")) if isinstance(macro_envelope, dict) else "",
        }
        append("metadata", "world", 5, world_revision, metadata)
        entries.sort(key=lambda item: (item["record_type"], item["stable_key"]))
        header = {
            "manifest_schema_version": manifest_schema_version,
            "world_id": str(snapshot_data.get("world_id", "")),
            "snapshot_revision": int(snapshot_data.get("snapshot_revision", 0)),
            "world_revision": world_revision,
            "required_record_types": [
                "chunk_deltas", "chunk_descriptors", "district_region_catalog",
                "entity_registry", "event_queue", "macro_snapshot", "metadata", "region_aggregates",
            ],
            "record_count": len(entries),
        }
        root_payload = {"header": header, "records": entries}
        return {
            "header": header, "records": entries,
            "manifest_root": hashlib.sha256(canonical_json(root_payload)).hexdigest(),
        }

    @classmethod
    def restore_snapshot(
        cls, raw: bytes, expected_world_id: str | None = None,
        expected_macro_hash: str | None = None,
    ) -> "WorldPersistenceStore":
        try:
            envelope = json.loads(raw.decode("utf-8"))
        except (UnicodeDecodeError, ValueError) as exc:
            raise ChunkValidationError("INVALID_WORLD_SNAPSHOT_ENCODING") from exc
        if not isinstance(envelope, dict) or canonical_json(envelope) != raw:
            raise ChunkValidationError("NONCANONICAL_WORLD_SNAPSHOT")
        snapshot_version = envelope.get("snapshot_schema_version", 1)
        if type(snapshot_version) is not int or snapshot_version not in {1, 2, 3, 4, 5}:
            raise ChunkValidationError("UNSUPPORTED_WORLD_SNAPSHOT")
        base = deepcopy(envelope)
        digest = base.pop("integrity_hash", None)
        if not isinstance(digest, str) or _digest(base) != digest:
            raise ChunkValidationError("WORLD_SNAPSHOT_INTEGRITY_MISMATCH")
        if snapshot_version >= 5:
            if (not isinstance(envelope.get("optional_records"), dict)
                    or not cls._validate_optional_records(envelope["optional_records"])):
                raise ChunkValidationError("INVALID_STORED_OPTIONAL_RECORDS")
            stored_manifest = envelope.get("record_manifest")
            manifest_header = stored_manifest.get("header") if isinstance(stored_manifest, dict) else None
            manifest_version = manifest_header.get("manifest_schema_version") if isinstance(manifest_header, dict) else None
            if (type(manifest_version) is not int or manifest_version not in {1, 2}
                    or cls._build_record_manifest(envelope, manifest_version) != stored_manifest):
                raise ChunkValidationError("WORLD_RECORD_MANIFEST_MISMATCH")
        try:
            macro_envelope = json.loads(str(envelope["macro_snapshot"]))
        except (KeyError, TypeError, ValueError) as exc:
            raise ChunkValidationError("INVALID_STORED_MACRO_SNAPSHOT") from exc
        if not isinstance(macro_envelope, dict) or not isinstance(macro_envelope.get("model"), dict):
            raise ChunkValidationError("INVALID_STORED_MACRO_SNAPSHOT")
        legacy_macro_version = macro_envelope.get("macro_schema_version")
        original_macro_hash = str(macro_envelope["model"].get("canonical_model_hash", ""))
        macro_model = restore_macro_snapshot(str(envelope["macro_snapshot"]).encode("utf-8"))
        stored_macro_hash = str(envelope["macro_model_hash"])
        if str(envelope["world_id"]) != macro_model.world_id or stored_macro_hash != original_macro_hash:
            raise ChunkValidationError("WORLD_MACRO_IDENTITY_MISMATCH")
        if legacy_macro_version == 1:
            if expected_macro_hash is not None and expected_macro_hash != stored_macro_hash:
                raise ChunkValidationError("WORLD_MACRO_IDENTITY_MISMATCH")
        elif legacy_macro_version == 2:
            if stored_macro_hash != macro_model.canonical_model_hash:
                raise ChunkValidationError("WORLD_MACRO_IDENTITY_MISMATCH")
            if expected_macro_hash is not None and expected_macro_hash != stored_macro_hash:
                raise ChunkValidationError("WORLD_MACRO_IDENTITY_MISMATCH")
        else:
            raise ChunkValidationError("UNSUPPORTED_MACRO_SNAPSHOT")
        if expected_world_id is not None and expected_world_id != macro_model.world_id:
            raise ChunkValidationError("WORLD_IDENTITY_MISMATCH")
        if type(envelope.get("snapshot_revision")) is not int or envelope["snapshot_revision"] < 0:
            raise ChunkValidationError("INVALID_WORLD_SNAPSHOT_REVISION")
        store = cls(str(envelope["world_id"]), macro_model)
        if snapshot_version >= 4:
            region_catalog = envelope.get("district_region_catalog")
            if not isinstance(region_catalog, dict):
                raise ChunkValidationError("INVALID_STORED_DISTRICT_REGION_CATALOG")
            if region_catalog:
                if not cls._validate_region_catalog_envelope(region_catalog, macro_model):
                    raise ChunkValidationError("INVALID_STORED_DISTRICT_REGION_CATALOG")
                migrated_region_catalog = cls._migrate_region_catalog(region_catalog)
                if not migrated_region_catalog or not cls._validate_region_catalog_envelope(migrated_region_catalog, macro_model):
                    raise ChunkValidationError("INVALID_STORED_DISTRICT_REGION_CATALOG")
                store.district_region_catalog = migrated_region_catalog
            else:
                store.district_region_catalog = {}
        if snapshot_version >= 5:
            store.optional_records = deepcopy(envelope["optional_records"])
        if snapshot_version >= 2:
            event_queue_data = envelope.get("event_queue")
            if not isinstance(event_queue_data, dict):
                raise ChunkValidationError("INVALID_STORED_EVENT_QUEUE")
            store.event_queue = P2WorldEventQueue.restore_snapshot(event_queue_data)
            for event_id, event in store.event_queue.events.items():
                event_world_id = event.get("scope", {}).get("world_id")
                if event_world_id is not None and event_world_id != store.world_id:
                    raise ChunkValidationError("STORED_EVENT_WORLD_MISMATCH", (event_id,))
        else:
            store.event_queue = P2WorldEventQueue()
        if snapshot_version >= 3:
            region_records = envelope.get("region_aggregates")
            if not isinstance(region_records, list):
                raise ChunkValidationError("INVALID_STORED_REGION_AGGREGATES")
            store.region_aggregate_store = P2RegionAggregateStore.restore_records(region_records, store.world_id)
        else:
            store.region_aggregate_store = P2RegionAggregateStore(store.world_id)
        descriptor_records = envelope.get("chunk_descriptors", [])
        delta_records = envelope.get("chunk_deltas", [])
        if not isinstance(descriptor_records, list) or not isinstance(delta_records, list):
            raise ChunkValidationError("INVALID_WORLD_CHUNK_COLLECTIONS")
        descriptor_order = [f"{item['chunk_key']['x']},{item['chunk_key']['z']}" for item in descriptor_records]
        delta_order = [f"{item['chunk_key']['x']},{item['chunk_key']['z']}" for item in delta_records]
        if descriptor_order != sorted(set(descriptor_order)) or delta_order != sorted(set(delta_order)):
            raise ChunkValidationError("NONCANONICAL_WORLD_CHUNK_ORDER")
        for stored_descriptor in descriptor_records:
            descriptor = deepcopy(stored_descriptor)
            validate_chunk_descriptor(descriptor)
            key = descriptor["chunk_key"]
            identity = f"{key['x']},{key['z']}"
            if identity in store.descriptors or descriptor["macro_model_hash"] != stored_macro_hash:
                raise ChunkValidationError("DUPLICATE_OR_INCOMPATIBLE_CHUNK_DESCRIPTOR", (identity,))
            if legacy_macro_version == 1:
                descriptor["macro_model_hash"] = macro_model.canonical_model_hash
                descriptor["landmark_descriptors"] = []
                descriptor.pop("descriptor_hash", None)
                descriptor["descriptor_hash"] = _digest(descriptor)
                validate_chunk_descriptor(descriptor)
            elif descriptor["macro_model_hash"] != macro_model.canonical_model_hash:
                raise ChunkValidationError("DUPLICATE_OR_INCOMPATIBLE_CHUNK_DESCRIPTOR", (identity,))
            else:
                regenerated = generate_chunk_descriptor(
                    macro_model, ChunkKey(key["x"], key["z"]),
                    descriptor["chunk_width"], descriptor["chunk_depth"],
                )
                if canonical_json(regenerated) != canonical_json(descriptor):
                    raise ChunkValidationError("STORED_CHUNK_DESCRIPTOR_MACRO_MISMATCH", (identity,))
            store.descriptors[identity] = descriptor
        for delta in delta_records:
            validate_chunk_delta(delta)
            key = delta["chunk_key"]
            identity = f"{key['x']},{key['z']}"
            if identity in store.deltas or identity not in store.descriptors:
                raise ChunkValidationError("ORPHAN_OR_DUPLICATE_CHUNK_DELTA", (identity,))
            store.deltas[identity] = deepcopy(delta)
        records = envelope.get("entity_registry", {})
        if not isinstance(records, dict):
            raise ChunkValidationError("INVALID_ENTITY_REGISTRY")
        store.entity_registry = deepcopy(records)
        store.entity_spatial_index = {}
        store.snapshot_revision = envelope["snapshot_revision"]
        return store



class P2DistantSimulationCoordinator:
    """Bounded deterministic event dispatcher; domain handlers own aggregate formulas."""

    def __init__(self, world_store: WorldPersistenceStore):
        self.world_store = world_store
        self.adapters: dict[str, Callable[[dict[str, Any]], dict[str, Any]]] = {}
        self.catch_up_adapters: dict[str, Callable[[dict[str, Any], int, int], dict[str, Any]]] = {}

    def register_adapter(self, consumer_id: str, handler: Callable[[dict[str, Any]], dict[str, Any]]) -> bool:
        if not consumer_id or not callable(handler):
            return False
        self.adapters[consumer_id] = handler
        return True

    def unregister_adapter(self, consumer_id: str) -> bool:
        return self.adapters.pop(consumer_id, None) is not None

    def process_due_events(self, simulation_time_usec: int, max_events: int) -> dict[str, Any]:
        if (
            type(simulation_time_usec) is not int or simulation_time_usec < 0
            or type(max_events) is not int or max_events < 0
        ):
            raise ChunkValidationError("INVALID_DISTANT_SIMULATION_BUDGET")
        pending = self.world_store.event_queue.due_batch(simulation_time_usec)
        pending.extend(self.world_store.event_queue.pending_redelivery_batch())
        pending.sort(key=lambda item: (item["due_at_sim_usec"], item["event_id"]))
        selected = pending[:max_events]
        deferred = [item["event_id"] for item in pending[max_events:]]
        processed, quarantined, errors = [], [], []
        for event in selected:
            event_id, consumer_id = event["event_id"], event["consumer_id"]
            handler = self.adapters.get(consumer_id)
            if handler is None:
                if self.world_store.quarantine_event(event_id, "UNKNOWN_REQUIRED_ADAPTER"):
                    quarantined.append(event_id)
                else:
                    errors.append({"event_id": event_id, "error_code": "QUARANTINE_FAILED"})
                continue
            try:
                self.world_store.mark_event_dispatched(event_id)
            except ChunkValidationError as exc:
                errors.append({"event_id": event_id, "error_code": exc.code})
                continue
            try:
                response = handler(deepcopy(event))
            except Exception:
                errors.append({"event_id": event_id, "error_code": "ADAPTER_EXCEPTION"})
                continue
            if not isinstance(response, dict):
                errors.append({"event_id": event_id, "error_code": "INVALID_ADAPTER_RESPONSE"})
                continue
            if response.get("permanent_error"):
                error_code = str(response.get("error_code", "DOMAIN_EVENT_REJECTED"))
                if self.world_store.quarantine_event(event_id, error_code):
                    quarantined.append(event_id)
                else:
                    errors.append({"event_id": event_id, "error_code": "QUARANTINE_FAILED"})
                continue
            if not response.get("ok"):
                errors.append({"event_id": event_id, "error_code": str(response.get("error_code", "ADAPTER_RETRY_REQUIRED"))})
                continue
            aggregate = response.get("aggregate")
            expected_revision = response.get("expected_revision")
            resolution_id = response.get("resolution_id")
            if (
                not isinstance(aggregate, dict) or type(expected_revision) is not int
                or not isinstance(resolution_id, str)
            ):
                errors.append({"event_id": event_id, "error_code": "INVALID_ADAPTER_COMMIT_RESULT"})
                continue
            try:
                self.world_store.commit_region_aggregate_and_receipt(
                    aggregate, expected_revision, consumer_id, event_id, resolution_id
                )
            except ChunkValidationError as exc:
                errors.append({"event_id": event_id, "error_code": exc.code})
                continue
            processed.append(event_id)
        return {
            "processed": processed, "deferred": deferred,
            "quarantined": quarantined, "errors": errors,
        }


    def register_catch_up_adapter(
        self, domain_namespace: str, handler: Callable[[dict[str, Any], int, int], dict[str, Any]]
    ) -> bool:
        if domain_namespace not in P2RegionAggregateStore.DOMAIN_NAMESPACES or not callable(handler):
            return False
        self.catch_up_adapters[domain_namespace] = handler
        return True

    def unregister_catch_up_adapter(self, domain_namespace: str) -> bool:
        return self.catch_up_adapters.pop(domain_namespace, None) is not None

    def reconcile_region(
        self, domain_namespace: str, region_id: str,
        target_simulation_time_usec: int, max_steps: int,
    ) -> dict[str, Any]:
        if (not region_id or type(target_simulation_time_usec) is not int
                or target_simulation_time_usec < 0 or type(max_steps) is not int or max_steps <= 0):
            raise ChunkValidationError("INVALID_DISTANT_CATCH_UP_BUDGET")
        if domain_namespace not in self.catch_up_adapters:
            raise ChunkValidationError("UNKNOWN_CATCH_UP_ADAPTER")
        current = self.world_store.get_region_aggregate(domain_namespace, region_id)
        if not current:
            raise ChunkValidationError("REGION_AGGREGATE_NOT_FOUND")
        current_time = current["last_simulation_time_usec"]
        if target_simulation_time_usec < current_time:
            raise ChunkValidationError("DISTANT_CATCH_UP_TIME_REGRESSION")
        if target_simulation_time_usec == current_time:
            return {"committed": False, "deferred": False, "steps_processed": 0,
                    "next_time_usec": current_time}
        handler = self.catch_up_adapters[domain_namespace]
        if not callable(handler):
            raise ChunkValidationError("INVALID_CATCH_UP_ADAPTER")
        try:
            response = handler(deepcopy(current), target_simulation_time_usec, max_steps)
        except Exception as exc:
            raise ChunkValidationError("CATCH_UP_ADAPTER_EXCEPTION") from exc
        if not isinstance(response, dict) or not response.get("ok"):
            raise ChunkValidationError(
                str(response.get("error_code", "CATCH_UP_ADAPTER_RETRY_REQUIRED"))
                if isinstance(response, dict) else "INVALID_CATCH_UP_ADAPTER_RESPONSE"
            )
        candidate, steps, next_time = (
            response.get("aggregate"), response.get("steps_processed"), response.get("next_time_usec")
        )
        if not isinstance(candidate, dict) or type(steps) is not int or type(next_time) is not int:
            raise ChunkValidationError("INVALID_CATCH_UP_COMMIT_RESULT")
        if steps <= 0 or steps > max_steps or next_time <= current_time or next_time > target_simulation_time_usec:
            raise ChunkValidationError("CATCH_UP_BUDGET_OR_PROGRESS_VIOLATION")
        if (candidate.get("world_id") != self.world_store.world_id
                or candidate.get("domain_namespace") != domain_namespace
                or candidate.get("region_id") != region_id):
            raise ChunkValidationError("CATCH_UP_AGGREGATE_IDENTITY_MISMATCH")
        if (candidate.get("revision") != current["revision"] + 1
                or candidate.get("last_simulation_time_usec") != next_time):
            raise ChunkValidationError("CATCH_UP_AGGREGATE_REVISION_OR_TIME_MISMATCH")
        P2RegionAggregateStore.validate_aggregate(candidate, self.world_store.world_id)
        committed = self.world_store.commit_region_aggregate(candidate, current["revision"])
        return {
            "ok": True, "committed": True, "deferred": next_time < target_simulation_time_usec,
            "steps_processed": steps, "next_time_usec": next_time,
            "aggregate": committed,
        }


class ChunkLifecycleCoordinator:
    """Tokenized state machine; it owns no Nodes and never mutates the SceneTree."""

    TRANSITIONS = {
        "UNLOADED": {"QUEUED"},
        "QUEUED": {"GENERATING_DATA", "UNLOADED"},
        "GENERATING_DATA": {"VALIDATING_DATA", "UNLOADED"},
        "VALIDATING_DATA": {"INSTANTIATING", "UNLOADED"},
        "INSTANTIATING": {"APPLYING_PERSISTENT_DELTA", "UNLOADED"},
        "APPLYING_PERSISTENT_DELTA": {"ACTIVE", "UNLOADED"},
        "ACTIVE": {"QUIESCING"},
        "QUIESCING": {"CAPTURING_DELTA"},
        "CAPTURING_DELTA": {"SAVING"},
        "SAVING": {"UNLOADED"},
    }

    def __init__(self) -> None:
        self._next_token = 1
        self._entries: dict[ChunkKey, dict[str, Any]] = {}

    def request_load(self, key: ChunkKey) -> int:
        current = self._entries.get(key)
        if current and current["state"] != "UNLOADED":
            return int(current["token"])
        token = self._next_token
        self._next_token += 1
        self._entries[key] = {"state": "QUEUED", "token": token}
        return token

    def transition(self, key: ChunkKey, token: int, next_state: str) -> bool:
        current = self._entries.get(key)
        if not current or current["token"] != token:
            return False
        if next_state not in self.TRANSITIONS.get(current["state"], set()):
            return False
        current["state"] = next_state
        return True

    def cancel_load(self, key: ChunkKey, token: int) -> bool:
        current = self._entries.get(key)
        if not current or current["token"] != token:
            return False
        if current["state"] in {"ACTIVE", "QUIESCING", "CAPTURING_DELTA", "SAVING"}:
            return False
        current["state"] = "UNLOADED"
        current["token"] = self._next_token
        self._next_token += 1
        return True

    def state(self, key: ChunkKey) -> str:
        current = self._entries.get(key)
        return str(current["state"]) if current else "UNLOADED"
