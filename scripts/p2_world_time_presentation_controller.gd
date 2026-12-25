class_name P2WorldTimePresentationController
extends RefCounted
## Renderer-only adapter. It reads a presentation sample and never mutates SimulationClock.

static func apply(
	sample: Dictionary,
	world_environment: Environment,
	key_light: DirectionalLight3D
) -> Dictionary:
	if not sample.get("ok", false):
		return _failure("VALID_WORLD_TIME_SAMPLE_REQUIRED")
	var intensity: float = float(sample.get("presentation_value", -1.0))
	if not is_finite(intensity) or intensity < 0.0 or intensity > 1.0:
		return _failure("INVALID_PRESENTATION_INTENSITY")
	if world_environment == null and key_light == null:
		return _failure("WORLD_PRESENTATION_TARGET_REQUIRED")
	if world_environment != null:
		world_environment.ambient_light_energy = intensity
	if key_light != null:
		key_light.light_energy = intensity
	return {"ok": true, "presentation_value": intensity}


static func apply_current(
	world_environment: Environment,
	key_light: DirectionalLight3D
) -> Dictionary:
	var main_loop: MainLoop = Engine.get_main_loop()
	if not main_loop is SceneTree:
		return _failure("SIMULATION_CLOCK_SCENE_TREE_UNAVAILABLE")
	var clock: Node = (main_loop as SceneTree).root.get_node_or_null("SimulationClock")
	if clock == null:
		return _failure("SIMULATION_CLOCK_AUTOLOAD_UNAVAILABLE")
	var current_time: Variant = clock.get("simulation_time_usec")
	if typeof(current_time) != TYPE_INT:
		return _failure("SIMULATION_CLOCK_TIME_INVALID")
	return apply(
		P2WorldTimePresentationConfig.sample(int(current_time)),
		world_environment,
		key_light
	)


static func _failure(code: String) -> Dictionary:
	return {"ok": false, "error": code}
