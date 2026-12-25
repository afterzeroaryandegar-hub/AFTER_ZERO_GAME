class_name P2WorldTimeAdapter
extends RefCounted
## Read-only presentation adapter. The caller supplies the approved day length and authored curve.

static func sample(
	simulation_time_usec: int,
	day_length_usec: int,
	presentation_curve: Curve
) -> Dictionary:
	if simulation_time_usec < 0 or day_length_usec <= 0:
		return _failure("INVALID_WORLD_TIME_RANGE")
	if presentation_curve == null:
		return _failure("WORLD_PRESENTATION_CURVE_REQUIRED")
	var phase_usec: int = simulation_time_usec % day_length_usec
	var phase: float = float(phase_usec) / float(day_length_usec)
	var value: float = presentation_curve.sample_baked(phase)
	if not is_finite(value):
		return _failure("INVALID_WORLD_PRESENTATION_SAMPLE")
	return {
		"ok": true,
		"simulation_time_usec": simulation_time_usec,
		"day_length_usec": day_length_usec,
		"day_phase": phase,
		"presentation_value": value
	}


static func sample_current(day_length_usec: int, presentation_curve: Curve) -> Dictionary:
	var main_loop: MainLoop = Engine.get_main_loop()
	if not main_loop is SceneTree:
		return _failure("SIMULATION_CLOCK_SCENE_TREE_UNAVAILABLE")
	var clock: Node = (main_loop as SceneTree).root.get_node_or_null("SimulationClock")
	if clock == null:
		return _failure("SIMULATION_CLOCK_AUTOLOAD_UNAVAILABLE")
	var current_time: Variant = clock.get("simulation_time_usec")
	if typeof(current_time) != TYPE_INT:
		return _failure("SIMULATION_CLOCK_TIME_INVALID")
	return sample(int(current_time), day_length_usec, presentation_curve)


static func _failure(code: String) -> Dictionary:
	return {"ok": false, "error": code}
