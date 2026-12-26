extends SceneTree
class_name P2AutoloadMainLoopProbe

func _initialize() -> void:
	print("P2_MAINLOOP_AUTOLOAD_PROBE: started")
	var names: Array[String] = []
	for child in root.get_children():
		names.append(str(child.name))
	print("P2_MAINLOOP_AUTOLOAD_PROBE: root_children=", names)
	var clock = root.get_node_or_null("SimulationClock")
	print("P2_MAINLOOP_AUTOLOAD_PROBE: simulation_clock_node=", clock != null)
	var session_script: Script = load("res://scripts/p2_world_session.gd")
	print("P2_MAINLOOP_AUTOLOAD_PROBE: world_session_script_loaded=", session_script != null)
	if session_script != null:
		var factory_found := false
		for method_info in session_script.get_script_method_list():
			if str(method_info.get("name", "")) == "create_from_macro_model":
				factory_found = true
				break
		print("P2_MAINLOOP_AUTOLOAD_PROBE: world_session_factory_present=", factory_found)
	quit(0)
