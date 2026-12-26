extends SceneTree
class_name P2ChunkWorldLoadProbe

func _initialize() -> void:
	print("P2_CHUNK_LOAD_PROBE: started")
	print("P2_CHUNK_LOAD_PROBE: simulation_clock_node=", root.get_node_or_null("SimulationClock") != null)

	var session_script: Script = load("res://scripts/p2_world_session.gd")
	print("P2_CHUNK_LOAD_PROBE: session_script_loaded=", session_script != null)
	if session_script != null:
		var session_factory_found := false
		for method_info in session_script.get_script_method_list():
			if str(method_info.get("name", "")) == "create_from_macro_model":
				session_factory_found = true
				break
		print("P2_CHUNK_LOAD_PROBE: session_factory_present=", session_factory_found)

	print("P2_CHUNK_LOAD_PROBE: loading_chunk_test")
	var chunk_test_script: Script = load("res://tests/p2_chunk_world_test.gd")
	print("P2_CHUNK_LOAD_PROBE: chunk_test_script_loaded=", chunk_test_script != null)
	if chunk_test_script != null:
		var run_method_found := false
		for method_info in chunk_test_script.get_script_method_list():
			if str(method_info.get("name", "")) == "_run":
				run_method_found = true
				break
		print("P2_CHUNK_LOAD_PROBE: chunk_test_run_method_present=", run_method_found)

	quit(0 if session_script != null and chunk_test_script != null else 2)
