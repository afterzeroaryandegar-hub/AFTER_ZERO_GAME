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
	return apply(
		P2WorldTimePresentationConfig.sample(SimulationClock.simulation_time_usec),
		world_environment,
		key_light
	)


static func _failure(code: String) -> Dictionary:
	return {"ok": false, "error": code}
