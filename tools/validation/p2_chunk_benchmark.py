#!/usr/bin/env python3
"""Deterministic engine-independent geometry screening for P2 DB-04.

All coordinates are abstract world units. Results are geometric workload proxies,
not Godot performance, Navigation, memory, or save-system measurements.
"""
from __future__ import annotations
from dataclasses import dataclass
import hashlib
import json
import math
from collections import Counter

@dataclass(frozen=True)
class Rect:
    object_id: str
    kind: str
    min_x: float
    min_z: float
    max_x: float
    max_z: float

@dataclass(frozen=True)
class Road:
    road_id: str
    road_class: str
    points: tuple[tuple[float, float], ...]

@dataclass(frozen=True)
class Fixture:
    fixture_id: str
    seed: str
    density: str
    rects: tuple[Rect, ...]
    roads: tuple[Road, ...]
    canonical_hash: str

def chunk_key(x: float, z: float, width: float, depth: float) -> tuple[int, int]:
    if width <= 0 or depth <= 0:
        raise ValueError("chunk dimensions must be positive")
    return math.floor(x / width), math.floor(z / depth)

def _rect(object_id: str, kind: str, cx: float, cz: float, sx: float, sz: float) -> Rect:
    return Rect(object_id, kind, cx-sx/2, cz-sz/2, cx+sx/2, cz+sz/2)

def build_fixture(density: str = "typical", seed: str = "AFZ-DB04-FIXTURE-01") -> Fixture:
    if density not in {"low", "typical", "stress"}:
        raise ValueError("unknown density profile")
    rects: list[Rect] = []
    # District centers follow DB-16's authored west/east/north/south intent,
    # but use a declared abstract fixture coordinate frame, not product scale.
    districts = [
        ("residential_west", -120, 0, "residential"),
        ("commercial_east", 120, 0, "commercial"),
        ("industrial_north", 0, 120, "industrial"),
    ]
    multiplier = {"low": 1, "typical": 2, "stress": 4}[density]
    for district, cx, cz, family in districts:
        rects.append(_rect(district+"_district_bounds", "district", cx, cz, 112, 112))
        # Fixed blocks on both sides of local streets; denser profiles add
        # buildings within the same parcels and do not alter macro topology.
        for ix in range(-2, 3):
            for iz in range(-2, 3):
                if (ix + iz) % 2:
                    continue
                bx, bz = cx + ix*19, cz + iz*19
                rects.append(_rect(f"{district}_parcel_{ix}_{iz}", "parcel", bx, bz, 15, 15))
                for n in range(multiplier):
                    ox = (n % 2) * 4 - 2
                    oz = (n // 2) * 4 - 2
                    w, d = (6, 8) if family != "industrial" else (10, 12)
                    rects.append(_rect(f"{district}_building_{ix}_{iz}_{n}", "building", bx+ox, bz+oz, w, d))
        # Small local props, deterministic positions.
        for n in range(8 * multiplier):
            px = cx + ((n*17) % 91) - 45
            pz = cz + ((n*29) % 87) - 43
            rects.append(_rect(f"{district}_prop_{n}", "prop", px, pz, 1.5, 1.5))

    roads = (
        Road("arterial_west_east", "arterial", ((-176, 0), (176, 0))),
        Road("arterial_south_north", "arterial", ((0, -176), (0, 176))),
        Road("arterial_diagonal_ne", "arterial", ((-120, 0), (0, 120), (120, 0))),
        Road("arterial_diagonal_nw", "arterial", ((-120, 0), (0, 120), (0, 176))),
        Road("residential_grid_w", "local", ((-158, -38), (-82, -38), (-82, 38), (-158, 38))),
        Road("commercial_grid_e", "local", ((82, -38), (158, -38), (158, 38), (82, 38))),
        Road("industrial_grid_n", "local", ((-38, 82), (38, 82), (38, 158), (-38, 158))),
        Road("southern_expansion_connector", "collector", ((0, -176), (0, -224))),
    )
    payload = {
        "fixture_id": "p2_db04_three_district_v1", "seed": seed, "density": density,
        "rects": [r.__dict__ for r in sorted(rects, key=lambda x:x.object_id)],
        "roads": [{"road_id":r.road_id,"road_class":r.road_class,"points":r.points} for r in roads],
    }
    digest = hashlib.sha256(json.dumps(payload, sort_keys=True, separators=(",", ":")).encode()).hexdigest()
    return Fixture(payload["fixture_id"], seed, density, tuple(rects), roads, digest)

def rect_cells(rect: Rect, width: float, depth: float) -> set[tuple[int,int]]:
    # Half-open bounds: an object ending exactly on a boundary does not own
    # the cell on the far side. A zero-width/height rectangle is invalid.
    if rect.max_x <= rect.min_x or rect.max_z <= rect.min_z:
        raise ValueError("rect must have positive area")
    x0, z0 = chunk_key(rect.min_x, rect.min_z, width, depth)
    x1 = math.ceil(rect.max_x / width) - 1
    z1 = math.ceil(rect.max_z / depth) - 1
    return {(x,z) for x in range(x0,x1+1) for z in range(z0,z1+1)}

def split_segment(a: tuple[float,float], b: tuple[float,float], width: float, depth: float):
    """Return ordered (chunk_x, chunk_z, t0, t1) pieces covering [0,1]."""
    if width <= 0 or depth <= 0:
        raise ValueError("chunk dimensions must be positive")
    ax, az = a; bx, bz = b
    dx, dz = bx-ax, bz-az
    if dx == 0 and dz == 0:
        return []
    cuts = {0.0, 1.0}
    if dx:
        lo, hi = sorted((ax,bx))
        for k in range(math.floor(lo/width)+1, math.floor(hi/width)+1):
            t = (k*width-ax)/dx
            if 0 < t < 1: cuts.add(t)
    if dz:
        lo, hi = sorted((az,bz))
        for k in range(math.floor(lo/depth)+1, math.floor(hi/depth)+1):
            t = (k*depth-az)/dz
            if 0 < t < 1: cuts.add(t)
    ordered = sorted(cuts)
    pieces = []
    for t0,t1 in zip(ordered, ordered[1:]):
        mid=(t0+t1)/2
        x=ax+dx*mid; z=az+dz*mid
        pieces.append((*chunk_key(x,z,width,depth),t0,t1))
    return pieces



def split_segment_geometry(road_id: str, segment_index: int,
                           a: tuple[float,float], b: tuple[float,float],
                           width: float, depth: float) -> list[dict]:
    """Clip one source segment into deterministic chunk-owned pieces.

    Each positive-length interval has exactly one owner (the chunk containing
    its midpoint). Boundary endpoints are shared geometrically, while seam
    connector IDs are stable from source identity and integer grid-line keys.
    """
    intervals = split_segment(a, b, width, depth)
    ax, az = a; bx, bz = b
    dx, dz = bx-ax, bz-az
    result = []
    for index, (cx, cz, t0, t1) in enumerate(intervals):
        start = (ax + dx*t0, az + dz*t0)
        end = (ax + dx*t1, az + dz*t1)
        def seam_ids(point):
            x, z = point
            ids = []
            gx = round(x / width)
            gz = round(z / depth)
            if abs(x - gx*width) <= 1e-9:
                ids.append(f"{road_id}:seam:x:{gx}:{z:.9f}")
            if abs(z - gz*depth) <= 1e-9:
                ids.append(f"{road_id}:seam:z:{gz}:{x:.9f}")
            return tuple(sorted(ids))
        result.append({
            "road_id": road_id, "segment_index": segment_index,
            "piece_index": index, "chunk": (cx, cz),
            "t0": t0, "t1": t1, "start": start, "end": end,
            "start_connectors": seam_ids(start),
            "end_connectors": seam_ids(end),
        })
    return result


def _segments_intersect(a, b, c, d) -> bool:
    def cross(p, q, r):
        return (q[0]-p[0])*(r[1]-p[1])-(q[1]-p[1])*(r[0]-p[0])
    def on_segment(p, q, r):
        return (min(p[0],r[0])-1e-9 <= q[0] <= max(p[0],r[0])+1e-9
            and min(p[1],r[1])-1e-9 <= q[1] <= max(p[1],r[1])+1e-9)
    o1,o2,o3,o4=cross(a,b,c),cross(a,b,d),cross(c,d,a),cross(c,d,b)
    if ((o1 > 0 and o2 < 0 or o1 < 0 and o2 > 0)
        and (o3 > 0 and o4 < 0 or o3 < 0 and o4 > 0)):
        return True
    return ((abs(o1)<1e-9 and on_segment(a,c,b))
        or (abs(o2)<1e-9 and on_segment(a,d,b))
        or (abs(o3)<1e-9 and on_segment(c,a,d))
        or (abs(o4)<1e-9 and on_segment(c,b,d)))

def road_network_components(roads: tuple[Road, ...]) -> int:
    if not roads:
        return 0
    adjacency={r.road_id:set() for r in roads}
    for i,left in enumerate(roads):
        left_segments=list(zip(left.points,left.points[1:]))
        for right in roads[i+1:]:
            right_segments=list(zip(right.points,right.points[1:]))
            if any(_segments_intersect(a,b,c,d)
                for a,b in left_segments for c,d in right_segments):
                adjacency[left.road_id].add(right.road_id)
                adjacency[right.road_id].add(left.road_id)
    unseen=set(adjacency); components=0
    while unseen:
        components+=1; stack=[unseen.pop()]
        while stack:
            node=stack.pop()
            for neighbor in adjacency[node] & unseen:
                unseen.remove(neighbor); stack.append(neighbor)
    return components

def evaluate(fixture: Fixture, width: float, depth: float) -> dict:
    occupied: set[tuple[int,int]] = set()
    refs = Counter()
    multi = 0
    kind_refs = Counter()
    kind_multi = Counter()
    for obj in fixture.rects:
        cells = rect_cells(obj,width,depth)
        occupied.update(cells)
        refs.update(cells)
        multi += len(cells)>1
        kind_refs[obj.kind] += len(cells)
        kind_multi[obj.kind] += len(cells)>1
    # Only buildings and props represent instantiable local content in this
    # fixture. District and parcel rectangles are hierarchy/authoring metadata.
    content_kinds = {"building", "prop"}
    metadata_kinds = {"district", "parcel"}
    content_refs = sum(kind_refs[k] for k in content_kinds)
    content_multi = sum(kind_multi[k] for k in content_kinds)
    metadata_refs = sum(kind_refs[k] for k in metadata_kinds)
    metadata_multi = sum(kind_multi[k] for k in metadata_kinds)
    road_pieces=0
    seam_crossings=0
    for road in fixture.roads:
        for a,b in zip(road.points,road.points[1:]):
            pieces=split_segment(a,b,width,depth)
            road_pieces += len(pieces)
            seam_crossings += max(0,len(pieces)-1)
            for cx,cz,_,_ in pieces: occupied.add((cx,cz))
    return {
        "width":width,"depth":depth,
        "occupied_chunks":len(occupied),
        # Legacy aggregate includes district/parcel hierarchy metadata.
        "object_chunk_references":sum(refs.values()),
        "objects_spanning_chunks":multi,
        "content_object_chunk_references":content_refs,
        "content_objects_spanning_chunks":content_multi,
        "metadata_chunk_references":metadata_refs,
        "metadata_objects_spanning_chunks":metadata_multi,
        "chunk_references_by_kind":dict(sorted(kind_refs.items())),
        "objects_spanning_chunks_by_kind":dict(sorted(kind_multi.items())),
        "road_segment_pieces":road_pieces,
        "road_seam_crossings":seam_crossings,
        "road_network_components":road_network_components(fixture.roads),
        "max_object_refs_in_chunk":max(refs.values(),default=0),
        "objects_by_kind":dict(sorted(Counter(
            cell for obj in fixture.rects for cell in [obj.kind]
        ).items())),
        "geometry_only":True,
    }

def default_sweep():
    return ((20,20),(40,20),(20,40),(40,40),(80,40),(80,80))

if __name__ == "__main__":
    for density in ("low","typical","stress"):
        fixture=build_fixture(density)
        print(f"fixture={fixture.fixture_id} density={density} sha256={fixture.canonical_hash}")
        for w,d in default_sweep():
            print(json.dumps(evaluate(fixture,w,d),sort_keys=True))
    print("Geometry-only screening. Godot runtime, Navigation, memory and timing NOT measured.")
