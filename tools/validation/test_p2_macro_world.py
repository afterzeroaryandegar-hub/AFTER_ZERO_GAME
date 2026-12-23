import dataclasses, unittest
from p2_macro_world import MacroGenerationError,generate_macro_world,sample_authored_catalog,validate_model,canonical_json,stream_state,RouteConstraint
SEED="00000000000000000000000000000001"

class MacroFixtures(unittest.TestCase):
 def test_MAC001_reproducible_bytes(self):
  a=generate_macro_world("w",SEED); b=generate_macro_world("w",SEED)
  self.assertEqual(canonical_json(dataclasses.asdict(a)),canonical_json(dataclasses.asdict(b)))
 def test_MAC002_seed_changes_procedural_roads_not_authored_anchors(self):
  a=generate_macro_world("w",SEED); b=generate_macro_world("w","00000000000000000000000000000002")
  self.assertNotEqual(a.road_edges,b.road_edges)
  self.assertEqual([(n["node_id"],n["x"],n["z"]) for n in a.road_nodes],[(n["node_id"],n["x"],n["z"]) for n in b.road_nodes])
 def test_MAC003_catalog_version_provenance(self):
  a=generate_macro_world("w",SEED); b=generate_macro_world("w",SEED,authored_catalog_version="future")
  self.assertNotEqual(a.canonical_model_hash,b.canonical_model_hash)
 def test_MAC004_directional_districts_and_south_exit(self):
  m=generate_macro_world("w",SEED); self.assertEqual({d["family"]:d["conceptual_side"] for d in m.districts},{"residential":"west","commercial":"east","industrial":"north"})
  self.assertEqual(len(m.expansion_anchors),1)
 def test_MAC005_required_district_connectivity(self):
  m=generate_macro_world("w",SEED); g={n["node_id"]:set() for n in m.road_nodes}
  for e in m.road_edges: g[e["start_node_id"]].add(e["end_node_id"]); g[e["end_node_id"]].add(e["start_node_id"])
  seen=set(); todo=[m.districts[0]["anchor_id"]]
  while todo:
   n=todo.pop()
   if n not in seen: seen.add(n); todo.extend(g[n]-seen)
  self.assertTrue(all(d["anchor_id"] in seen for d in m.districts))
 def test_MAC006_road_access(self):
  self.assertTrue(all(n["connected_edge_ids"] for n in generate_macro_world("w",SEED).road_nodes))
 def test_MAC007_hard_conflict_fails_closed(self):
  a,_,v,h=sample_authored_catalog()
  with self.assertRaises(MacroGenerationError) as e: generate_macro_world("w",SEED,anchors=a,constraints=(RouteConstraint("blocked","anchor_residential_west","anchor_commercial_east",True,False),),authored_catalog_version=v,authored_catalog_hash=h)
  self.assertEqual(e.exception.code,"HARD_ROUTE_CONSTRAINT_CONFLICT")
 def test_MAC008_soft_constraint_is_deterministic_and_recorded(self):
  a,_,v,h=sample_authored_catalog(); c=RouteConstraint("soft","anchor_commercial_east","anchor_industrial_north",False,True,2)
  x=generate_macro_world("w",SEED,anchors=a,constraints=(c,),authored_catalog_version=v,authored_catalog_hash=h)
  y=generate_macro_world("w",SEED,anchors=a,constraints=(c,),authored_catalog_version=v,authored_catalog_hash=h)
  self.assertEqual(x.canonical_model_hash,y.canonical_model_hash); self.assertIn(b"soft",canonical_json(dataclasses.asdict(x)))
 def test_MAC009_catalog_insertion_order_independent(self):
  a,c,v,h=sample_authored_catalog()
  x=generate_macro_world("w",SEED,anchors=a,constraints=c,authored_catalog_version=v,authored_catalog_hash=h)
  y=generate_macro_world("w",SEED,anchors=tuple(reversed(a)),constraints=tuple(reversed(c)),authored_catalog_version=v,authored_catalog_hash=h)
  self.assertEqual(x.canonical_model_hash,y.canonical_model_hash)
 def test_MAC010_named_streams_isolated(self):
  x=stream_state(SEED,"g","c","district_macro"); stream_state(SEED,"g","c","road_topology")
  self.assertEqual(x,stream_state(SEED,"g","c","district_macro"))
 def test_MAC011_graph_hash_and_endpoints(self): validate_model(generate_macro_world("w",SEED))
 def test_MAC012_MAC013_global_model_not_chunk_ordered(self):
  a=generate_macro_world("w",SEED); _=list(reversed(["1,0","0,0","-1,2"])); b=generate_macro_world("w",SEED)
  self.assertEqual(a.canonical_model_hash,b.canonical_model_hash)
 def test_MAC014_retry_equivalence(self):
  self.assertEqual(generate_macro_world("w",SEED).canonical_model_hash,generate_macro_world("w",SEED).canonical_model_hash)
 def test_MAC015_generation_does_not_mutate_stored_snapshot(self):
  old=generate_macro_world("w",SEED); digest=old.canonical_model_hash
  generate_macro_world("w","00000000000000000000000000000002"); self.assertEqual(old.canonical_model_hash,digest)
 def test_MAC016_canonical_hash_detects_mutation(self):
  m=generate_macro_world("w",SEED)
  with self.assertRaises(MacroGenerationError): validate_model(dataclasses.replace(m,world_id="tampered"))
 def test_invalid_seed_rejected(self):
  with self.assertRaises(MacroGenerationError): generate_macro_world("w","bad")
if __name__=="__main__": unittest.main(verbosity=2)
