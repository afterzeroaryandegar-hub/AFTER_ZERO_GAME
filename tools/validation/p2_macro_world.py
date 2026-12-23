#!/usr/bin/env python3
"""Engine-independent P2 macro-world reference. Abstract fixture units are not production scale."""
from __future__ import annotations
from dataclasses import asdict, dataclass
import hashlib, json, struct
from typing import Any

MASK32=0xffffffff

class MacroGenerationError(ValueError):
    def __init__(self, code: str, refs: tuple[str,...]=()):
        self.code, self.refs=code, tuple(sorted(refs))
        super().__init__(f"{code}: {','.join(self.refs)}")

def canonical_json(value: Any)->bytes:
    return json.dumps(value,ensure_ascii=False,sort_keys=True,separators=(",",":"),allow_nan=False).encode("utf-8")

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
    payload={"anchors":[asdict(x) for x in anchors],"constraints":[asdict(x) for x in constraints]}
    return anchors,constraints,"macro_catalog_fixture_v1",hashlib.sha256(canonical_json(payload)).hexdigest()

def generate_macro_world(world_id:str,seed_hex:str,generator_version:str="macro_ref_v1",
    content_catalog_version:str="catalog_v1",anchors=None,constraints=None,
    authored_catalog_version=None,authored_catalog_hash=None)->MacroWorldModel:
    da,dc,dv,dh=sample_authored_catalog()
    anchors=tuple(sorted(anchors if anchors is not None else da,key=lambda a:a.anchor_id))
    constraints=tuple(sorted(constraints if constraints is not None else dc,key=lambda c:(c.priority,c.constraint_id)))
    cv=authored_catalog_version or dv; ch=authored_catalog_hash or dh
    if len({a.anchor_id for a in anchors})!=len(anchors) or len({a.district_id for a in anchors if a.family!="expansion"})!=len([a for a in anchors if a.family!="expansion"]):
        raise MacroGenerationError("DUPLICATE_ANCHOR_OR_DISTRICT")
    by={a.anchor_id:a for a in anchors}
    for family,side in (("residential","west"),("commercial","east"),("industrial","north")):
        if not any(a.family==family and a.side==side for a in anchors):
            raise MacroGenerationError("REQUIRED_DISTRICT_ANCHOR_MISSING",(family,))
    if not any(a.family=="expansion" and a.side=="south" for a in anchors):
        raise MacroGenerationError("SOUTHERN_EXPANSION_ANCHOR_MISSING")
    state=stream_state(seed_hex,generator_version,content_catalog_version,"road_topology","region_root")
    tie,_=next_u32(state)
    districts=[a for a in anchors if a.family!="expansion"]
    connected={districts[0].anchor_id}; selected=[]
    while len(connected)<len(districts):
        candidates=[]
        for a in districts:
            if a.anchor_id not in connected: continue
            for b in districts:
                if b.anchor_id in connected: continue
                salt=hashlib.sha256(f"{tie}:{a.anchor_id}:{b.anchor_id}".encode()).hexdigest()
                candidates.append((abs(a.x-b.x)+abs(a.z-b.z),salt,a.anchor_id,b.anchor_id,a,b))
        if not candidates: raise MacroGenerationError("ROAD_GRAPH_DISCONNECTED")
        *_,a,b=min(candidates); selected.append((a,b)); connected.add(b.anchor_id)
    c_map={}
    for c in constraints:
        if c.start_anchor_id not in by or c.end_anchor_id not in by:
            raise MacroGenerationError("CONSTRAINT_ANCHOR_UNKNOWN",(c.constraint_id,))
        if c.hard and not c.allowed: raise MacroGenerationError("HARD_ROUTE_CONSTRAINT_CONFLICT",(c.constraint_id,))
        if c.allowed:
            pair=tuple(sorted((c.start_anchor_id,c.end_anchor_id))); c_map.setdefault(pair,[]).append(c.constraint_id)
            if pair not in {tuple(sorted((a.anchor_id,b.anchor_id))) for a,b in selected}:
                selected.append((by[pair[0]],by[pair[1]]))
    nodes={a.anchor_id:{"node_id":a.anchor_id,"x":a.x,"z":a.z,"role":"district_anchor" if a.family!="expansion" else "expansion_anchor"} for a in anchors}
    edges={}; adjacency={a.anchor_id:[] for a in anchors}
    for a,b in selected:
        pair=tuple(sorted((a.anchor_id,b.anchor_id))); eid=stable_id("road",*pair)
        bend=(tie ^ int(hashlib.sha256((a.anchor_id+b.anchor_id).encode()).hexdigest()[:8],16))&1
        pts=[[a.x,a.z],[b.x,a.z],[b.x,b.z]] if bend else [[a.x,a.z],[a.x,b.z],[b.x,b.z]]
        if pts[0]==pts[-1]: raise MacroGenerationError("ZERO_LENGTH_ROAD",pair)
        edges[eid]={"edge_id":eid,"start_node_id":a.anchor_id,"end_node_id":b.anchor_id,"road_class":"arterial","points":pts,"constraint_ids":sorted(c_map.get(pair,[]))}
        adjacency[a.anchor_id].append(eid); adjacency[b.anchor_id].append(eid)
    expansion=next(a for a in anchors if a.family=="expansion")
    nearest=min(districts,key=lambda a:(abs(a.x-expansion.x)+abs(a.z-expansion.z),a.anchor_id))
    pair=tuple(sorted((nearest.anchor_id,expansion.anchor_id))); eid=stable_id("road",*pair)
    pts=[[nearest.x,nearest.z],[expansion.x,nearest.z],[expansion.x,expansion.z]] if tie&1 else [[nearest.x,nearest.z],[nearest.x,expansion.z],[expansion.x,expansion.z]]
    edges[eid]={"edge_id":eid,"start_node_id":nearest.anchor_id,"end_node_id":expansion.anchor_id,"road_class":"expansion_connector","points":pts,"constraint_ids":[]}
    adjacency[nearest.anchor_id].append(eid); adjacency[expansion.anchor_id].append(eid)
    for nid in nodes: nodes[nid]["connected_edge_ids"]=sorted(adjacency[nid])
    for a in anchors:
        if a.required_road_access and not adjacency[a.anchor_id]: raise MacroGenerationError("DISTRICT_ROAD_ACCESS_MISSING",(a.anchor_id,))
    for e in edges.values():
        if e["start_node_id"] not in nodes or e["end_node_id"] not in nodes: raise MacroGenerationError("DANGLING_ROAD_ENDPOINT",(e["edge_id"],))
    for n in nodes.values():
        for eid in n["connected_edge_ids"]:
            if n["node_id"] not in (edges[eid]["start_node_id"],edges[eid]["end_node_id"]):
                raise MacroGenerationError("ASYMMETRIC_ADJACENCY",(n["node_id"],eid))
    base={"world_id":world_id,"world_seed":seed_hex,"generator_version":generator_version,"content_catalog_version":content_catalog_version,
      "macro_schema_version":1,"authored_catalog_version":cv,"authored_catalog_hash":ch,"macro_revision":1,"coordinate_frame_id":"world_xz_origin_v1",
      "districts":[{"district_id":a.district_id,"family":a.family,"anchor_id":a.anchor_id,"x":a.x,"z":a.z,"conceptual_side":a.side} for a in anchors if a.family!="expansion"],
      "landmark_anchors":[],"road_nodes":[nodes[k] for k in sorted(nodes)],"road_edges":[edges[k] for k in sorted(edges)],
      "expansion_anchors":[{"anchor_id":a.anchor_id,"x":a.x,"z":a.z,"continuation":True} for a in anchors if a.family=="expansion"],
      "protected_constraints":[asdict(c) for c in constraints],
      "generation_provenance":{"generator":generator_version,"catalog_version":cv,"catalog_hash":ch,"streams":["district_macro","road_topology"]}}
    digest=hashlib.sha256(canonical_json(base)).hexdigest()
    return MacroWorldModel(**base,canonical_model_hash=digest)

def validate_model(model:MacroWorldModel)->None:
    raw=asdict(model); digest=raw.pop("canonical_model_hash")
    if hashlib.sha256(canonical_json(raw)).hexdigest()!=digest: raise MacroGenerationError("MACRO_HASH_MISMATCH")
    nodes={n["node_id"]:n for n in model.road_nodes}; edges={e["edge_id"]:e for e in model.road_edges}
    if len(nodes)!=len(model.road_nodes) or len(edges)!=len(model.road_edges): raise MacroGenerationError("DUPLICATE_GRAPH_ID")
    for e in edges.values():
        if e["start_node_id"] not in nodes or e["end_node_id"] not in nodes: raise MacroGenerationError("DANGLING_ROAD_ENDPOINT",(e["edge_id"],))

if __name__=="__main__":
    m=generate_macro_world("fixture-world","00000000000000000000000000000001"); validate_model(m)
    print(f"P2 macro reference PASS: {len(m.road_nodes)} nodes / {len(m.road_edges)} edges / {m.canonical_model_hash}")
    print("Engine-independent only; Godot/GDScript runtime NOT certified.")
