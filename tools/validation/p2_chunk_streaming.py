"""Deterministic asymmetric-hysteresis chunk streaming planner."""
from __future__ import annotations

import math
from typing import Any

from p2_chunk_world import ChunkKey

VECTOR_EPSILON = 1e-9


def _identity(key: ChunkKey) -> str:
    return f"{key.x},{key.z}"


def plan_streaming(
    player_position: tuple[float, float],
    movement_velocity: tuple[float, float],
    chunk_width: float,
    chunk_depth: float,
    enter_radius: float,
    release_radius: float,
    candidate_keys: list[ChunkKey],
    active_states: list[dict[str, Any]],
    route_relevance_keys: list[ChunkKey],
    safety_priority_keys: list[ChunkKey],
    max_loads: int,
    max_unloads: int,
) -> dict[str, Any]:
    values = (*player_position, *movement_velocity, chunk_width, chunk_depth, enter_radius, release_radius)
    if not all(math.isfinite(value) for value in values):
        raise ValueError("NONFINITE_STREAMING_INPUT")
    if (chunk_width <= 0 or chunk_depth <= 0 or enter_radius < 0 or release_radius <= enter_radius
            or type(max_loads) is not int or max_loads < 0
            or type(max_unloads) is not int or max_unloads < 0):
        raise ValueError("INVALID_STREAMING_POLICY")
    if any(not isinstance(key, ChunkKey) for key in candidate_keys):
        raise ValueError("INVALID_CANDIDATE_CHUNK_KEY")
    if len(candidate_keys) != len(set(candidate_keys)):
        raise ValueError("DUPLICATE_CANDIDATE_CHUNK_KEY")
    if any(not isinstance(key, ChunkKey) for key in route_relevance_keys):
        raise ValueError("INVALID_ROUTE_RELEVANCE_CHUNK_KEY")
    if any(not isinstance(key, ChunkKey) for key in safety_priority_keys):
        raise ValueError("INVALID_SAFETY_PRIORITY_CHUNK_KEY")
    active_by_id: dict[str, dict[str, Any]] = {}
    for state in active_states:
        if not isinstance(state, dict) or not isinstance(state.get("chunk_key"), ChunkKey):
            raise ValueError("INVALID_ACTIVE_CHUNK_STATE")
        identity = _identity(state["chunk_key"])
        if identity in active_by_id:
            raise ValueError("DUPLICATE_ACTIVE_CHUNK_KEY")
        active_by_id[identity] = state
    player_key = ChunkKey(math.floor(player_position[0] / chunk_width),
                          math.floor(player_position[1] / chunk_depth))
    speed = math.hypot(*movement_velocity)
    direction = (movement_velocity[0] / speed, movement_velocity[1] / speed) if speed > VECTOR_EPSILON else (0.0, 0.0)
    route_ids, safety_ids = {_identity(key) for key in route_relevance_keys}, {_identity(key) for key in safety_priority_keys}
    load_candidates = []
    retained = []
    for key in candidate_keys:
        identity = _identity(key)
        if identity in active_by_id:
            continue
        center = ((key.x + 0.5) * chunk_width, (key.z + 0.5) * chunk_depth)
        offset = (center[0] - player_position[0], center[1] - player_position[1])
        nearest = (min(max(player_position[0], key.x * chunk_width), (key.x + 1) * chunk_width),
                   min(max(player_position[1], key.z * chunk_depth), (key.z + 1) * chunk_depth))
        distance_sq = (nearest[0] - player_position[0]) ** 2 + (nearest[1] - player_position[1]) ** 2
        if distance_sq > enter_radius ** 2 and key != player_key:
            continue
        safety_rank = 0 if key == player_key else (1 if identity in safety_ids else 2)
        offset_length = math.hypot(*offset)
        direction_score = ((offset[0] / offset_length) * direction[0]
                           + (offset[1] / offset_length) * direction[1]
                           if speed > VECTOR_EPSILON and offset_length > VECTOR_EPSILON else 0.0)
        load_candidates.append({
            "chunk_key": key, "safety_rank": safety_rank, "direction_score": direction_score,
            "route_rank": 0 if identity in route_ids else 1, "distance_sq": distance_sq,
        })
    load_candidates.sort(key=lambda item: (
        item["safety_rank"], -item["direction_score"], item["route_rank"],
        item["distance_sq"], item["chunk_key"].x, item["chunk_key"].z,
    ))
    unload_candidates, blocked_unloads = [], []
    for identity, state in active_by_id.items():
        key = state["chunk_key"]
        center = ((key.x + 0.5) * chunk_width, (key.z + 0.5) * chunk_depth)
        nearest = (min(max(player_position[0], key.x * chunk_width), (key.x + 1) * chunk_width),
                   min(max(player_position[1], key.z * chunk_depth), (key.z + 1) * chunk_depth))
        distance_sq = (nearest[0] - player_position[0]) ** 2 + (nearest[1] - player_position[1]) ** 2
        if key == player_key or distance_sq <= release_radius ** 2:
            retained.append(key)
            continue
        blocked = (state.get("dirty", False) or state.get("authoritative_ownership", False)
                   or state.get("save_in_flight", False) or state.get("capture_in_flight", False)
                   or not state.get("lifecycle_token_valid", True))
        if blocked:
            blocked_unloads.append({"chunk_key": key, "reason": "UNLOAD_SAFETY_GATE"})
        else:
            unload_candidates.append({"chunk_key": key, "distance_sq": distance_sq})
    unload_candidates.sort(key=lambda item: (
        -item["distance_sq"], item["chunk_key"].x, item["chunk_key"].z,
    ))
    blocked_unloads.sort(key=lambda item: (item["chunk_key"].x, item["chunk_key"].z))
    retained.sort(key=lambda key: (key.x, key.z))
    return {
        "ok": True,
        "load_now": [item["chunk_key"] for item in load_candidates[:max_loads]],
        "load_deferred": [item["chunk_key"] for item in load_candidates[max_loads:]],
        "unload_now": [item["chunk_key"] for item in unload_candidates[:max_unloads]],
        "unload_deferred": [item["chunk_key"] for item in unload_candidates[max_unloads:]],
        "unload_blocked": blocked_unloads,
        "retained": retained,
    }
