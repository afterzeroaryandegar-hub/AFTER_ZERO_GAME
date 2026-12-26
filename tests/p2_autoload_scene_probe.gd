extends Node

func _ready() -> void:
	print("P2_AUTOLOAD_SCENE_PROBE: started")

	var clock := get_node_or_null("/root/SimulationClock")
	if clock == null:
		push_error("P2_AUTOLOAD_SCENE_PROBE: SimulationClock autoload is missing")
		get_tree().quit(21)
		return
	print("P2_AUTOLOAD_SCENE_PROBE: SimulationClock available")

	var session_script: Script = load("res://scripts/p2_world_session.gd")
	if session_script == null:
		push_error("P2_AUTOLOAD_SCENE_PROBE: p2_world_session.gd failed to load")
		get_tree().quit(22)
		return

	var session = session_script.new()
	if not session.has_method("get") or not session.has_method("set"):
		push_error("P2_AUTOLOAD_SCENE_PROBE: loaded script instance is invalid")
		get_tree().quit(23)
		return
	if not session.has_method("create_from_macro_model"):
		# The factory is static; verify it through the Script's method list.
		var found_factory := false
		for method_info in session_script.get_script_method_list():
			if str(method_info.get("name", "")) == "create_from_macro_model":
				found_factory = true
				break
		if not found_factory:
			push_error("P2_AUTOLOAD_SCENE_PROBE: create_from_macro_model was not compiled")
			get_tree().quit(24)
			return

	print("P2_AUTOLOAD_SCENE_PROBE: P2WorldSession compiled; factory is present")
	get_tree().quit(0)
