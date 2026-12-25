#!/usr/bin/env python3
"""Engine-independent P2 macro-world reference. Abstract fixture units are not production scale."""
from __future__ import annotations
from dataclasses import asdict, dataclass
import hashlib, json, struct, math
from typing import Any

MASK32=0xffffffff

class MacroGenerationError(ValueError):
    def __init__(self, code: str, refs: tuple[str,...]=()):
        self.code, self.refs=code, tuple(sorted(refs))
        super().__init__(f"{code}: {','.join(self.refs)}")

def _normalize_canonical_numbers(value: Any) -> Any:
    """Normalize integral JSON floats to ints, matching Godot parsed Variants."""
    if isinstance(value, bool) or value is None:
        return value
    if isinstance(value, int):
        if abs(value) > 9_007_199_254_740_991:
            raise ValueError("integer exceeds the exact cross-runtime JSON range")
        return value
    if isinstance(value, float):
        if not math.isfinite(value):
            raise ValueError("non-finite numbers are not canonical JSON")
        if value.is_integer() and abs(value) <= 9_007_199_254_740_991:
            return int(value)
        return value
    if isinstance(value, dict):
        return {key: _normalize_canonical_numbers(item) for key, item in value.items()}
    if isinstance(value, (list, tuple)):
        return [_normalize_canonical_numbers(item) for item in value]
    return value


def canonical_json(value: Any)->bytes:
    normalized = _normalize_canonical_numbers(value)
    return json.dumps(normalized,ensure_ascii=False,sort_keys=True,separators=(",",":"),allow_nan=False).encode("utf-8")

def stable_id(namespace: str,*parts: str)->str:
    return f"{namespace}_{hashlib.sha256(canonical_json([namespace,*parts])).hexdigest()[:20]}"

def stream_state(seed_hex: str,generator: str,catalog: str,key: str,region: str="")->tuple[int,int,int,int]:
    if len(seed_hex)!=32 or seed_hex.lower()!=seed_hex:
        raise MacroGenerationError("INVALID_WORLD_SEED")
    try: seed=bytes.fromhex(seed_hex)
    except ValueError as exc: raise MacroGenerationError("INVALID_WORLD_SEED") from exc
    if len(seed)!=16: raise MacroGenerationError("INVALID_WORLD_SEED")
    fields=(b"AFTER_ZERO",b"P2_RNG_STREAM",struct.pack(">I",1),seed,generator.encode(),catalog.encode(),key.encode(),region.encode())
    encoded=b"".join(struct.pack(">I",len(v))+v for v in fields)
    digest=hashlib.sha256(encoded).digest()
    state=struct.unpack(">4I",digest[:16])
    if not any(state): state=struct.unpack(">4I",digest[16:])
    if not any(state): raise MacroGenerationError("ZERO_RNG_STATE")
    return state

def next_u32(state: tuple[int,int,int,int])->tuple[int,tuple[int,int,int,int]]:
    s0,s1,s2,s3=state
    def rot(x,k): x&=MASK32; return ((x<<k)|(x>>(32-k)))&MASK32
    out=(rot((s1*5)&MASK32,7)*9)&MASK32
    t=(s1<<9)&MASK32
    s2^=s0; s3^=s1; s1^=s2; s0^=s3; s2^=t; s3=rot(s3,11)
    return out,tuple(x&MASK32 for x in (s0,s1,s2,s3))

@dataclass(frozen=True)
class Anchor:
    anchor_id:str; district_id:str; family:str; x:int; z:int; side:str; required_road_access:bool=True
@dataclass(frozen=True)
class RouteConstraint:
    constraint_id:str; start_anchor_id:str; end_anchor_id:str; hard:bool=True; allowed:bool=True; priority:int=0

@dataclass(frozen=True)
class MacroWorldModel:
    world_id:str; world_seed:str; generator_version:str; content_catalog_version:str
    macro_schema_version:int; authored_catalog_version:str; authored_catalog_hash:str
    macro_revision:int; coordinate_frame_id:str
    districts:tuple[dict[str,Any],...]; landmark_anchors:tuple[dict[str,Any],...]
    road_nodes:tuple[dict[str,Any],...]; road_edges:tuple[dict[str,Any],...]
    expansion_anchors:tuple[dict[str,Any],...]; protected_constraints:tuple[dict[str,Any],...]
    generation_provenance:dict[str,Any]; canonical_model_hash:str

def sample_authored_catalog():
    # Normalized abstract layout fixture only. It does not set world dimensions.
    anchors=(Anchor("anchor_residential_west","district_residential","residential",-8,0,"west"),
      Anchor("anchor_commercial_east","district_commercial","commercial",8,0,"east"),
      Anchor("anchor_industrial_north","district_industrial","industrial",0,8,"north"),
      Anchor("anchor_expansion_south","expansion_south","expansion",0,-8,"south",False))
    constraints=(RouteConstraint("route_residential_commercial","anchor_residential_west","anchor_commercial_east"),
      RouteConstraint("route_residential_industrial","anchor_residential_west","anchor_industrial_north"))
    canonical_anchors=tuple(sorted(anchors,key=lambda x:x.anchor_id))
    canonical_constraints=tuple(sorted(constraints,key=lambda x:x.constraint_id))
    payload={"anchors":[asdict(x) for x in canonical_anchors],"constraints":[asdict(x) for x in canonical_constraints]}
    payload["landmarks"]=[]
    return anchors,constraints,"macro_catalog_fixture_v1",hashlib.sha256(canonical_json(payload)).hexdigest()

def _shortest_edge_path(start: str, end: str, adjacency: dict[str, list[str]], edges: dict[str, dict[str, Any]]) -> list[str]:
    if start not in adjacency or end not in adjacency:
        return []
    queue=[start]; previous={start:(None,None)}
    for node in queue:
        if node==end: break
        for edge_id in sorted(adjacency[node]):
            edge=edges[edge_id]
            other=edge["end_node_id"] if edge["start_node_id"]==node else edge["start_node_id"]
            if other not in previous:
                previous[other]=(node,edge_id); queue.append(other)
    if end not in previous: return []
    path=[]; cursor=end
    while cursor!=start:
        parent,edge_id=previous[cursor]
        path.append(edge_id); cursor=parent
    return list(reversed(path))


def generate_macro_world(world_id:str,seed_hex:str,generator_version:str="macro_ref_v1",
    content_catalog_version:str="catalog_v1",anchors=None,constraints=None,
    authored_catalog_version=None,authored_catalog_hash=None,landmarks=())->MacroWorldModel:
    default_anchors,default_constraints,default_version,default_hash=sample_authored_catalog()
    anchors=tuple(sorted(anchors if anchors is not None else default_anchors,key=lambda a:a.anchor_id))
    constraints=tuple(sorted(constraints if constraints is not None else default_constraints,key=lambda c:c.constraint_id))
    catalog_version=authored_catalog_version or default_version
    landmarks=tuple(sorted((dict(item) for item in landmarks),key=lambda item:str(item.get("landmark_id",""))))
    catalog_payload={"anchors":[asdict(x) for x in anchors],"constraints":[asdict(x) for x in constraints],"landmarks":list(landmarks)}
    calculated_catalog_hash=hashlib.sha256(canonical_json(catalog_payload)).hexdigest()
    if authored_catalog_hash is not None and authored_catalog_hash!=calculated_catalog_hash:
        raise MacroGenerationError("AUTHORED_CATALOG_HASH_MISMATCH")
    catalog_hash=calculated_catalog_hash
    if not world_id or not generator_version or not content_catalog_version or not catalog_version:
        raise MacroGenerationError("INVALID_WORLD_PROVENANCE")
    stream_state(seed_hex,generator_version,content_catalog_version,"district_macro","region_root")
    road_state=stream_state(seed_hex,generator_version,content_catalog_version,"road_topology","region_root")
    tie,road_state=next_u32(road_state)
    geometry_seed,_=next_u32(road_state)
    if len({a.anchor_id for a in anchors})!=len(anchors) or len({a.district_id for a in anchors if a.family!="expansion"})!=len([a for a in anchors if a.family!="expansion"]):
        raise MacroGenerationError("DUPLICATE_ANCHOR_OR_DISTRICT")
    by={a.anchor_id:a for a in anchors}
    required=[]
    core_families = {"residential": "west", "commercial": "east", "industrial": "north"}
    supported_families = set(core_families) | {"medical", "military", "outskirts"}
    secondary=[]
    for family,side in (("residential","west"),("commercial","east"),("industrial","north")):
        matches=[a for a in anchors if a.family==family and a.side==side]
        if len(matches)!=1:
            raise MacroGenerationError("REQUIRED_DISTRICT_ANCHOR_MISSING",(family,))
        required.extend(matches)
    expansion_matches=[a for a in anchors if a.family=="expansion" and a.side=="south"]
    if len(expansion_matches)!=1:
        raise MacroGenerationError("SOUTHERN_EXPANSION_ANCHOR_MISSING")
    for anchor in anchors:
        if not anchor.anchor_id or not anchor.district_id or not anchor.family:
            raise MacroGenerationError("INVALID_ANCHOR_IDENTITY")
        if anchor.family not in supported_families and anchor.family != "expansion":
            raise MacroGenerationError("UNSUPPORTED_DISTRICT_FAMILY", (anchor.family,))
        if anchor.family in supported_families and anchor.family not in core_families:
            secondary.append(anchor)
    secondary.sort(key=lambda item: item.anchor_id)
    blocked_soft_pairs={tuple(sorted((item.start_anchor_id,item.end_anchor_id)))
        for item in constraints if not item.hard and not item.allowed}
    selected=[]; selected_pairs=set(); connected={required[0].anchor_id}
    while len(connected)<len(required):
        candidates=[]
        for a in required:
            if a.anchor_id not in connected: continue
            for b in required:
                if b.anchor_id in connected: continue
                if tuple(sorted((a.anchor_id,b.anchor_id))) in blocked_soft_pairs: continue
                salt=hashlib.sha256(f"{tie}:{min(a.anchor_id,b.anchor_id)}:{max(a.anchor_id,b.anchor_id)}".encode()).hexdigest()
                candidates.append((abs(a.x-b.x)+abs(a.z-b.z),salt,a.anchor_id,b.anchor_id,a,b))
        if not candidates: raise MacroGenerationError("ROAD_GRAPH_DISCONNECTED")
        *_,a,b=min(candidates)
        pair=tuple(sorted((a.anchor_id,b.anchor_id)))
        if pair not in selected_pairs:
            selected.append((a,b)); selected_pairs.add(pair)
        connected.add(b.anchor_id)
    for constraint in constraints:
        if constraint.start_anchor_id not in by or constraint.end_anchor_id not in by:
            raise MacroGenerationError("CONSTRAINT_ANCHOR_UNKNOWN",(constraint.constraint_id,))
        if constraint.start_anchor_id==constraint.end_anchor_id:
            raise MacroGenerationError("CONSTRAINT_SELF_LOOP",(constraint.constraint_id,))
        if constraint.hard and not constraint.allowed:
            raise MacroGenerationError("HARD_ROUTE_CONSTRAINT_CONFLICT",(constraint.constraint_id,))
        if constraint.allowed:
            pair=tuple(sorted((constraint.start_anchor_id,constraint.end_anchor_id)))
            if pair not in selected_pairs:
                selected.append((by[pair[0]],by[pair[1]])); selected_pairs.add(pair)
    # Ensure at least one alternate route exists for the required three-district network.
    core_pairs=[]
    for i,left in enumerate(required):
        for right in required[i+1:]:
            pair=tuple(sorted((left.anchor_id,right.anchor_id)))
            if pair not in selected_pairs and pair not in blocked_soft_pairs:
                distance=abs(left.x-right.x)+abs(left.z-right.z)
                salt=hashlib.sha256(f"alternate:{tie}:{pair[0]}:{pair[1]}".encode()).hexdigest()
                core_pairs.append((distance,salt,pair,left,right))
    if core_pairs:
        _,_,pair,left,right=min(core_pairs)
        selected.append((left,right)); selected_pairs.add(pair)
    nodes={a.anchor_id:{"node_id":a.anchor_id,"x":a.x,"z":a.z,"role":"district_anchor" if a.family!="expansion" else "expansion_anchor"} for a in anchors}
    edges={}; adjacency={a.anchor_id:[] for a in anchors}
    network_anchors=list(required)
    for secondary_anchor in secondary:
        nearest=min(network_anchors,key=lambda item:(abs(item.x-secondary_anchor.x)+abs(item.z-secondary_anchor.z),item.anchor_id))
        pair=tuple(sorted((nearest.anchor_id,secondary_anchor.anchor_id)))
        start,finish=by[pair[0]],by[pair[1]]
        bend=(geometry_seed ^ int(hashlib.sha256((pair[0]+pair[1]).encode()).hexdigest()[:8],16))&1
        points=[[start.x,start.z],[finish.x,start.z],[finish.x,finish.z]] if bend else [[start.x,start.z],[start.x,finish.z],[finish.x,finish.z]]
        points=[point for index,point in enumerate(points) if index==0 or point!=points[index-1]]
        edge_id=stable_id("road",*pair)
        edges[edge_id]={"edge_id":edge_id,"start_node_id":pair[0],"end_node_id":pair[1],"road_class":"district_connector","points":points,"constraint_ids":[]}
        adjacency[pair[0]].append(edge_id); adjacency[pair[1]].append(edge_id)
        selected_pairs.add(pair)
        network_anchors.append(secondary_anchor)
    for a,b in selected:
        pair=tuple(sorted((a.anchor_id,b.anchor_id))); edge_id=stable_id("road",*pair)
        start=by[pair[0]]; finish=by[pair[1]]
        bend=(geometry_seed ^ int(hashlib.sha256((pair[0]+pair[1]).encode()).hexdigest()[:8],16))&1
        points=[[start.x,start.z],[finish.x,start.z],[finish.x,finish.z]] if bend else [[start.x,start.z],[start.x,finish.z],[finish.x,finish.z]]
        points=[point for index,point in enumerate(points) if index==0 or point!=points[index-1]]
        if len(points)<2: raise MacroGenerationError("ZERO_LENGTH_ROAD",pair)
        edges[edge_id]={"edge_id":edge_id,"start_node_id":pair[0],"end_node_id":pair[1],"road_class":"arterial","points":points,"constraint_ids":[]}
        adjacency[pair[0]].append(edge_id); adjacency[pair[1]].append(edge_id)
    expansion=expansion_matches[0]
    nearest=min(required,key=lambda a:(abs(a.x-expansion.x)+abs(a.z-expansion.z),a.anchor_id))
    pair=tuple(sorted((nearest.anchor_id,expansion.anchor_id))); edge_id=stable_id("road",*pair)
    start=by[pair[0]]; finish=by[pair[1]]
    bend=(tie ^ int(hashlib.sha256((pair[0]+pair[1]).encode()).hexdigest()[:8],16))&1
    points=[[start.x,start.z],[finish.x,start.z],[finish.x,finish.z]] if bend else [[start.x,start.z],[start.x,finish.z],[finish.x,finish.z]]
    points=[point for index,point in enumerate(points) if index==0 or point!=points[index-1]]
    edges[edge_id]={"edge_id":edge_id,"start_node_id":pair[0],"end_node_id":pair[1],"road_class":"expansion_connector","points":points,"constraint_ids":[]}
    adjacency[pair[0]].append(edge_id); adjacency[pair[1]].append(edge_id)
    for constraint in constraints:
        pair=tuple(sorted((constraint.start_anchor_id,constraint.end_anchor_id)))
        if constraint.allowed:
            edge_id=stable_id("road",*pair)
            resolution="required_route" if constraint.hard else "selected_soft_corridor"
            resolved=[edge_id]
        else:
            resolved=_shortest_edge_path(constraint.start_anchor_id,constraint.end_anchor_id,adjacency,edges)
            if not resolved: raise MacroGenerationError("SOFT_ROUTE_UNRESOLVED",(constraint.constraint_id,))
            resolution="alternate_path"
        if constraint.hard and not resolved:
            raise MacroGenerationError("HARD_ROUTE_UNRESOLVED",(constraint.constraint_id,))
    for constraint in constraints:
        if constraint.allowed:
            edge_id=stable_id("road",*tuple(sorted((constraint.start_anchor_id,constraint.end_anchor_id))))
            if edge_id in edges:
                edges[edge_id]["constraint_ids"].append(constraint.constraint_id)
    for edge in edges.values():
        edge["constraint_ids"]=sorted(set(edge["constraint_ids"]))
    for node_id in nodes:
        nodes[node_id]["connected_edge_ids"]=sorted(adjacency[node_id])
    for anchor in anchors:
        if anchor.required_road_access and not adjacency[anchor.anchor_id]:
            raise MacroGenerationError("DISTRICT_ROAD_ACCESS_MISSING",(anchor.anchor_id,))
    for edge in edges.values():
        if edge["start_node_id"] not in nodes or edge["end_node_id"] not in nodes:
            raise MacroGenerationError("DANGLING_ROAD_ENDPOINT",(edge["edge_id"],))
    for node in nodes.values():
        for edge_id in node["connected_edge_ids"]:
            if node["node_id"] not in (edges[edge_id]["start_node_id"],edges[edge_id]["end_node_id"]):
                raise MacroGenerationError("ASYMMETRIC_ADJACENCY",(node["node_id"],edge_id))
    resolved_constraints=[]
    for constraint in constraints:
        pair=tuple(sorted((constraint.start_anchor_id,constraint.end_anchor_id)))
        if constraint.allowed:
            resolved=[stable_id("road",*pair)]
            resolution="required_route" if constraint.hard else "selected_soft_corridor"
        else:
            resolved=_shortest_edge_path(constraint.start_anchor_id,constraint.end_anchor_id,adjacency,edges)
            resolution="alternate_path"
        resolved_constraints.append({**asdict(constraint),"resolution":resolution,"resolved_edge_ids":resolved})
    base={"world_id":world_id,"world_seed":seed_hex,"generator_version":generator_version,"content_catalog_version":content_catalog_version,
      "macro_schema_version":2,"authored_catalog_version":catalog_version,"authored_catalog_hash":catalog_hash,"macro_revision":1,"coordinate_frame_id":"world_xz_origin_v1",
      "districts":tuple({"district_id":a.district_id,"family":a.family,"anchor_id":a.anchor_id,"x":a.x,"z":a.z,"conceptual_side":a.side} for a in sorted(required + secondary,key=lambda x:x.district_id)),
      "landmark_anchors":landmarks,"road_nodes":tuple(nodes[k] for k in sorted(nodes)),"road_edges":tuple(edges[k] for k in sorted(edges)),
      "expansion_anchors":({"anchor_id":expansion.anchor_id,"x":expansion.x,"z":expansion.z,"continuation":True},),
      "protected_constraints":tuple(sorted(resolved_constraints,key=lambda x:x["constraint_id"])),
      "generation_provenance":{"generator":generator_version,"catalog_version":catalog_version,"catalog_hash":catalog_hash,"streams":["district_macro","road_topology"],"algorithm_version":1}}
    digest=hashlib.sha256(canonical_json(base)).hexdigest()
    model=MacroWorldModel(**base,canonical_model_hash=digest)
    validate_model(model)
    return model


def validate_model(model:MacroWorldModel)->None:
    raw=asdict(model); digest=raw.pop("canonical_model_hash")
    if hashlib.sha256(canonical_json(raw)).hexdigest()!=digest:
        raise MacroGenerationError("MACRO_HASH_MISMATCH")
    if not all((model.world_id,model.generator_version,model.content_catalog_version,model.authored_catalog_version,model.coordinate_frame_id)):
        raise MacroGenerationError("INVALID_WORLD_PROVENANCE")
    if len(model.world_seed)!=32 or model.world_seed.lower()!=model.world_seed:
        raise MacroGenerationError("INVALID_WORLD_SEED")
    try: seed_bytes=bytes.fromhex(model.world_seed)
    except ValueError as exc: raise MacroGenerationError("INVALID_WORLD_SEED") from exc
    if len(seed_bytes)!=16 or model.macro_schema_version!=2 or model.macro_revision<1 or model.coordinate_frame_id!="world_xz_origin_v1":
        raise MacroGenerationError("UNSUPPORTED_MACRO_VERSION")
    if len(model.authored_catalog_hash)!=64 or any(ch not in "0123456789abcdef" for ch in model.authored_catalog_hash):
        raise MacroGenerationError("INVALID_AUTHORED_CATALOG_HASH")
    if model.generation_provenance.get("generator")!=model.generator_version or model.generation_provenance.get("catalog_version")!=model.authored_catalog_version or model.generation_provenance.get("catalog_hash")!=model.authored_catalog_hash:
        raise MacroGenerationError("GENERATION_PROVENANCE_MISMATCH")
    district_ids=[d["district_id"] for d in model.districts]
    district_anchor_ids=[d["anchor_id"] for d in model.districts]
    known_districts=set(district_ids)
    landmark_ids=[str(item.get("landmark_id","")) for item in model.landmark_anchors]
    if landmark_ids!=sorted(set(landmark_ids)):
        raise MacroGenerationError("NONCANONICAL_LANDMARK_ORDER")
    for item in model.landmark_anchors:
        landmark_id=str(item.get("landmark_id","")); district_id=str(item.get("district_id","")); archetype_id=str(item.get("archetype_id",""))
        if not landmark_id or district_id not in known_districts or not archetype_id:
            raise MacroGenerationError("INVALID_LANDMARK_REFERENCE",(landmark_id,district_id,archetype_id))
        for coordinate_name in ("x","z"):
            coordinate=item.get(coordinate_name)
            if isinstance(coordinate,bool) or not isinstance(coordinate,(int,float)) or not math.isfinite(float(coordinate)):
                raise MacroGenerationError("INVALID_LANDMARK_COORDINATE",(landmark_id,coordinate_name))
    node_ids=[n["node_id"] for n in model.road_nodes]
    edge_ids=[e["edge_id"] for e in model.road_edges]
    constraint_ids=[item["constraint_id"] for item in model.protected_constraints]
    expansion_ids=[item["anchor_id"] for item in model.expansion_anchors]
    if (len(set(district_ids))!=len(district_ids) or len(set(district_anchor_ids))!=len(district_anchor_ids)
        or len(set(node_ids))!=len(node_ids) or len(set(edge_ids))!=len(edge_ids)
        or len(set(constraint_ids))!=len(constraint_ids) or len(set(expansion_ids))!=len(expansion_ids)):
        raise MacroGenerationError("DUPLICATE_GRAPH_ID")
    if (district_ids!=sorted(district_ids) or node_ids!=sorted(node_ids) or edge_ids!=sorted(edge_ids)
        or constraint_ids!=sorted(constraint_ids) or expansion_ids!=sorted(expansion_ids)):
        raise MacroGenerationError("NONCANONICAL_GRAPH_ORDER")
    required_families={("residential","west"),("commercial","east"),("industrial","north")}
    if not required_families.issubset({(d["family"],d["conceptual_side"]) for d in model.districts}):
        raise MacroGenerationError("REQUIRED_DISTRICT_LAYOUT_INVALID")
    if len(model.expansion_anchors)!=1 or not model.expansion_anchors[0].get("continuation",False):
        raise MacroGenerationError("SOUTHERN_EXPANSION_ANCHOR_MISSING")
    nodes={n["node_id"]:n for n in model.road_nodes}; edges={e["edge_id"]:e for e in model.road_edges}
    expected_adjacency={node_id:[] for node_id in nodes}
    for edge_id,edge in edges.items():
        start=edge["start_node_id"]; end=edge["end_node_id"]
        if start not in nodes or end not in nodes or start==end:
            raise MacroGenerationError("DANGLING_ROAD_ENDPOINT",(edge_id,))
        if edge_id!=stable_id("road",*tuple(sorted((start,end)))):
            raise MacroGenerationError("NONCANONICAL_ROAD_ID",(edge_id,))
        points=edge["points"]
        if len(points)<2 or points[0]!=[nodes[start]["x"],nodes[start]["z"]] or points[-1]!=[nodes[end]["x"],nodes[end]["z"]]:
            raise MacroGenerationError("ROAD_GEOMETRY_ENDPOINT_MISMATCH",(edge_id,))
        if any(len(point)!=2 or not all(isinstance(v,(int,float)) and math.isfinite(v) for v in point) for point in points):
            raise MacroGenerationError("INVALID_ROAD_GEOMETRY",(edge_id,))
        if any(a==b for a,b in zip(points,points[1:])):
            raise MacroGenerationError("ZERO_LENGTH_ROAD_SEGMENT",(edge_id,))
        expected_adjacency[start].append(edge_id); expected_adjacency[end].append(edge_id)
    for node_id,node in nodes.items():
        actual=node.get("connected_edge_ids",[])
        if actual!=sorted(actual) or actual!=sorted(expected_adjacency[node_id]):
            raise MacroGenerationError("ASYMMETRIC_ADJACENCY",(node_id,))
    if len(model.districts)>=3:
        graph={node_id:set() for node_id in nodes}
        for edge in edges.values():
            graph[edge["start_node_id"]].add(edge["end_node_id"])
            graph[edge["end_node_id"]].add(edge["start_node_id"])
        required_nodes={d["anchor_id"] for d in model.districts}
        start=next(iter(sorted(required_nodes))); seen={start}; stack=[start]
        while stack:
            current=stack.pop()
            for neighbor in graph[current]-seen:
                seen.add(neighbor); stack.append(neighbor)
        if not required_nodes.issubset(seen):
            raise MacroGenerationError("ROAD_GRAPH_DISCONNECTED")
        core_edges=[e for e in edges.values() if e["start_node_id"] in required_nodes and e["end_node_id"] in required_nodes]
        blocked_pairs={tuple(sorted((item["start_anchor_id"],item["end_anchor_id"])))
            for item in model.protected_constraints if not item.get("hard",False) and not item.get("allowed",True)}
        if len(core_edges)<len(required_nodes) and not blocked_pairs:
            raise MacroGenerationError("ALTERNATE_ROUTE_MISSING")
    expansion_id=model.expansion_anchors[0]["anchor_id"]
    if expansion_id not in nodes or not nodes[expansion_id].get("connected_edge_ids"):
        raise MacroGenerationError("EXPANSION_ANCHOR_UNCONNECTED")
    supported_families = {"residential", "commercial", "industrial", "medical", "military", "outskirts"}
    for district in model.districts:
        if district.get("family") not in supported_families:
            raise MacroGenerationError("UNSUPPORTED_DISTRICT_FAMILY", (district.get("district_id", ""),))
        anchor_id=district["anchor_id"]
        if anchor_id not in nodes or nodes[anchor_id]["x"]!=district["x"] or nodes[anchor_id]["z"]!=district["z"]:
            raise MacroGenerationError("DISTRICT_ANCHOR_MISMATCH",(district["district_id"],))
    for constraint in model.protected_constraints:
        if constraint["start_anchor_id"] not in nodes or constraint["end_anchor_id"] not in nodes:
            raise MacroGenerationError("CONSTRAINT_ANCHOR_UNKNOWN",(constraint["constraint_id"],))
        resolved=constraint.get("resolved_edge_ids",[])
        if not resolved or any(edge_id not in edges for edge_id in resolved):
            raise MacroGenerationError("CONSTRAINT_UNRESOLVED",(constraint["constraint_id"],))
        if constraint.get("allowed",True):
            required_edge=stable_id("road",*tuple(sorted((constraint["start_anchor_id"],constraint["end_anchor_id"]))))
            if resolved!=[required_edge] or constraint["constraint_id"] not in edges[required_edge]["constraint_ids"]:
                raise MacroGenerationError("CONSTRAINT_EDGE_REFERENCE_INVALID",(constraint["constraint_id"],))
        if constraint.get("hard",False) and constraint.get("resolution")!="required_route":
            raise MacroGenerationError("HARD_CONSTRAINT_RESOLUTION_INVALID",(constraint["constraint_id"],))
        if not constraint.get("hard",False) and not constraint.get("allowed",True):
            if constraint.get("resolution")!="alternate_path" or len(resolved)<2:
                raise MacroGenerationError("SOFT_ALTERNATIVE_PATH_INVALID",(constraint["constraint_id"],))



def validate_content_catalog_references(model: MacroWorldModel, catalog_version: str,
                                        archetype_ids: tuple[str, ...] | list[str]) -> None:
    validate_model(model)
    if not catalog_version or catalog_version != model.content_catalog_version:
        raise MacroGenerationError("CONTENT_CATALOG_VERSION_MISMATCH")
    if (not isinstance(archetype_ids, (tuple, list))
        or any(not isinstance(value, str) or not value for value in archetype_ids)
        or len(set(archetype_ids)) != len(archetype_ids)):
        raise MacroGenerationError("INVALID_CONTENT_CATALOG_ARCHETYPE_IDS")
    available = set(archetype_ids)
    for landmark in model.landmark_anchors:
        archetype_id = str(landmark.get("archetype_id", ""))
        if archetype_id not in available:
            raise MacroGenerationError("UNKNOWN_LANDMARK_ARCHETYPE",
                                       (str(landmark.get("landmark_id", "")), archetype_id))

def serialize_macro_snapshot(model: MacroWorldModel) -> bytes:
    validate_model(model)
    return canonical_json({"macro_schema_version":model.macro_schema_version,"model":asdict(model)})


def restore_macro_snapshot(record: bytes) -> MacroWorldModel:
    try:
        envelope=json.loads(record.decode("utf-8"))
    except (UnicodeDecodeError,json.JSONDecodeError) as exc:
        raise MacroGenerationError("INVALID_MACRO_SNAPSHOT_ENCODING") from exc
    if not isinstance(envelope,dict) or set(envelope)!={"macro_schema_version","model"}:
        raise MacroGenerationError("INVALID_MACRO_SNAPSHOT_ENVELOPE")
    if canonical_json(envelope)!=record:
        raise MacroGenerationError("NONCANONICAL_MACRO_SNAPSHOT")
    raw=envelope["model"]
    if not isinstance(raw,dict):
        raise MacroGenerationError("INVALID_MACRO_MODEL_RECORD")
    if envelope["macro_schema_version"]==1:
        if raw.get("macro_schema_version")!=1 or raw.get("landmark_anchors")!=[]:
            raise MacroGenerationError("UNSUPPORTED_LEGACY_MACRO_MODEL")
        legacy= dict(raw); legacy_digest=legacy.pop("canonical_model_hash","")
        if not legacy_digest or hashlib.sha256(canonical_json(legacy)).hexdigest()!=legacy_digest:
            raise MacroGenerationError("MACRO_HASH_MISMATCH")
        raw["macro_schema_version"]=2
        raw["landmark_anchors"]=[]
        raw.pop("canonical_model_hash",None)
        raw["canonical_model_hash"]=hashlib.sha256(canonical_json(raw)).hexdigest()
    elif envelope["macro_schema_version"]!=2:
        raise MacroGenerationError("UNSUPPORTED_MACRO_SCHEMA")
    try:
        for field in ("districts","landmark_anchors","road_nodes","road_edges","expansion_anchors","protected_constraints"):
            raw[field]=tuple(raw[field])
        model=MacroWorldModel(**raw)
    except (TypeError,KeyError) as exc:
        raise MacroGenerationError("INVALID_MACRO_MODEL_RECORD") from exc
    validate_model(model)
    return model

if __name__=="__main__":
    m=generate_macro_world("fixture-world","00000000000000000000000000000001"); validate_model(m)
    print(f"P2 macro reference PASS: {len(m.road_nodes)} nodes / {len(m.road_edges)} edges / {m.canonical_model_hash}")
    print("Engine-independent only; Godot/GDScript runtime NOT certified.")
