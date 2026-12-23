import unittest
from p2_chunk_benchmark import build_fixture, chunk_key, default_sweep, evaluate, rect_cells, split_segment, split_segment_geometry, road_network_components, Rect

class ChunkBenchmarkFixtures(unittest.TestCase):
    def test_negative_coordinates_use_mathematical_floor(self):
        self.assertEqual(chunk_key(-0.001, -20, 20, 20), (-1, -1))
        self.assertEqual(chunk_key(-20, 20, 20, 20), (-1, 1))
        self.assertEqual(chunk_key(20, -20, 20, 20), (1, -1))

    def test_half_open_rect_does_not_claim_far_boundary_cell(self):
        r=Rect("r","building",0,0,20,20)
        self.assertEqual(rect_cells(r,20,20), {(0,0)})

    def test_rect_spanning_negative_and_positive_cells(self):
        r=Rect("r","road",-10,-10,10,10)
        self.assertEqual(rect_cells(r,20,20), {(-1,-1),(-1,0),(0,-1),(0,0)})

    def test_segment_piece_intervals_cover_exactly_once(self):
        pieces=split_segment((-45,-30),(55,50),20,20)
        self.assertTrue(pieces)
        self.assertAlmostEqual(pieces[0][2],0.0)
        self.assertAlmostEqual(pieces[-1][3],1.0)
        for left,right in zip(pieces,pieces[1:]):
            self.assertAlmostEqual(left[3],right[2])
        self.assertTrue(all(p[3]>p[2] for p in pieces))

    def test_segment_on_grid_line_has_single_deterministic_owner(self):
        pieces=split_segment((0,-30),(0,30),20,20)
        self.assertEqual({p[:2] for p in pieces}, {(0,-2),(0,-1),(0,0),(0,1)})


    def test_diagonal_corner_crossing_has_no_zero_length_piece(self):
        pieces=split_segment((0,0),(40,40),20,20)
        self.assertEqual(len(pieces),2)
        self.assertTrue(all(p[3]>p[2] for p in pieces))
        self.assertEqual([p[:2] for p in pieces],[(0,0),(1,1)])

    def test_tangent_touch_does_not_create_extra_cell_piece(self):
        pieces=split_segment((-10,10),(10,-10),20,20)
        self.assertEqual(len(pieces),2)
        self.assertTrue(all(p[3]>p[2] for p in pieces))

    def test_zero_length_segment_has_no_owned_piece(self):
        self.assertEqual(split_segment((20,20),(20,20),20,20),[])

    def test_clipped_geometry_reconstructs_source_and_has_stable_seams(self):
        a=(-30.0,-10.0); b=(30.0,10.0)
        pieces=split_segment_geometry("road_A",3,a,b,20,20)
        self.assertGreater(len(pieces),1)
        self.assertEqual(pieces[0]["start"],a)
        self.assertEqual(pieces[-1]["end"],b)
        for left,right in zip(pieces,pieces[1:]):
            self.assertAlmostEqual(left["t1"],right["t0"])
            self.assertEqual(left["end"],right["start"])
            self.assertTrue(left["end_connectors"])
            self.assertEqual(left["end_connectors"],right["start_connectors"])
        again=split_segment_geometry("road_A",3,a,b,20,20)
        self.assertEqual(pieces,again)
        self.assertEqual(len({p["piece_index"] for p in pieces}),len(pieces))

    def test_adjacent_source_segments_share_vertex_seam_identity(self):
        left=split_segment_geometry("road_A",0,(-10.0,0.0),(0.0,0.0),20,20)
        right=split_segment_geometry("road_A",1,(0.0,0.0),(10.0,10.0),20,20)
        self.assertTrue(left and right)
        self.assertEqual(left[-1]["end_connectors"],right[0]["start_connectors"])
        self.assertTrue(left[-1]["end_connectors"])

    def test_fixture_is_byte_reproducible(self):
        self.assertEqual(build_fixture().canonical_hash,"c438e64876718f316115277b7784b6ac11be582ec3a3f8fe195fd0302c4c6e63")

    def test_density_changes_detail_not_macro_roads(self):
        low,typ,stress=(build_fixture(x) for x in ("low","typical","stress"))
        self.assertEqual(low.roads,typ.roads)
        self.assertEqual(typ.roads,stress.roads)
        self.assertLess(len(low.rects),len(typ.rects))
        self.assertLess(len(typ.rects),len(stress.rects))

    def test_fixture_spans_negative_and_positive_world(self):
        f=build_fixture()
        self.assertLess(min(r.min_x for r in f.rects),0)
        self.assertGreater(max(r.max_x for r in f.rects),0)
        self.assertLess(min(r.min_z for r in f.rects),0)
        self.assertGreater(max(r.max_z for r in f.rects),0)

    def test_road_fixture_is_connected(self):
        self.assertEqual(road_network_components(build_fixture().roads), 1)

    def test_all_candidate_dimensions_are_experiment_inputs(self):
        self.assertEqual(default_sweep(),((20,20),(40,20),(20,40),(40,40),(80,40),(80,80)))
        f=build_fixture()
        results=[evaluate(f,w,d) for w,d in default_sweep()]
        self.assertTrue(all(r["geometry_only"] for r in results))
        self.assertEqual(len({(r["width"],r["depth"]) for r in results}),6)

    def test_candidate_metrics_are_deterministic(self):
        f=build_fixture()
        for w,d in default_sweep():
            self.assertEqual(evaluate(f,w,d),evaluate(f,w,d))

    def test_candidate_metrics_separate_content_from_hierarchy_metadata(self):
        fixture=build_fixture("typical")
        result=evaluate(fixture,40,40)
        self.assertEqual(
            result["content_object_chunk_references"],
            result["chunk_references_by_kind"]["building"] + result["chunk_references_by_kind"]["prop"])
        self.assertEqual(
            result["metadata_chunk_references"],
            result["chunk_references_by_kind"]["district"] + result["chunk_references_by_kind"]["parcel"])
        self.assertLessEqual(result["content_object_chunk_references"], result["object_chunk_references"])
        self.assertLessEqual(result["content_objects_spanning_chunks"], result["objects_spanning_chunks"])
        self.assertEqual(
            result["objects_spanning_chunks_by_kind"]["district"] + result["objects_spanning_chunks_by_kind"]["parcel"],
            result["metadata_objects_spanning_chunks"])

    def test_invalid_dimensions_fail_closed(self):
        with self.assertRaises(ValueError): chunk_key(1,1,0,20)
        with self.assertRaises(ValueError): split_segment((0,0),(1,1),20,0)

if __name__ == "__main__":
    unittest.main()
