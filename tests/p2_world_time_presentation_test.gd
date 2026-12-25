extends SceneTree
class_name P2WorldTimePresentationTestLoop

var failures: Array[String] = []


func _initialize() -> void:
	var midnight: Dictionary = P2WorldTimePresentationConfig.sample(0)
	_check(midnight.get("ok", false) and is_equal_approx(float(midnight.get("presentation_value", -1.0)), P2WorldTimePresentationConfig.NIGHT_INTENSITY), "P2-F samples the authored night presentation baseline")
	var dawn: Dictionary = P2WorldTimePresentationConfig.sample(P2WorldTimePresentationConfig.DAY_LENGTH_USEC / 4)
	_check(dawn.get("ok", false) and is_equal_approx(float(dawn.get("presentation_value", -1.0)), P2WorldTimePresentationConfig.DAWN_DUSK_INTENSITY), "P2-F samples the dawn presentation band")
	var noon: Dictionary = P2WorldTimePresentationConfig.sample(P2WorldTimePresentationConfig.DAY_LENGTH_USEC / 2)
	_check(noon.get("ok", false) and is_equal_approx(float(noon.get("presentation_value", -1.0)), P2WorldTimePresentationConfig.NOON_INTENSITY), "P2-F samples the noon presentation peak")
	var dusk: Dictionary = P2WorldTimePresentationConfig.sample(P2WorldTimePresentationConfig.DAY_LENGTH_USEC * 3 / 4)
	_check(dusk.get("ok", false) and is_equal_approx(float(dusk.get("presentation_value", -1.0)), P2WorldTimePresentationConfig.DAWN_DUSK_INTENSITY), "P2-F samples the dusk presentation band")
	var wrapped: Dictionary = P2WorldTimePresentationConfig.sample(P2WorldTimePresentationConfig.DAY_LENGTH_USEC)
	_check(wrapped.get("ok", false) and is_equal_approx(float(wrapped.get("day_phase", -1.0)), 0.0), "P2-F presentation wraps from the authoritative day length")
	var environment := Environment.new()
	var light := DirectionalLight3D.new()
	var applied: Dictionary = P2WorldTimePresentationController.apply(noon, environment, light)
	_check(applied.get("ok", false) and is_equal_approx(environment.ambient_light_energy, 1.0) and is_equal_approx(light.light_energy, 1.0), "P2-F applies presentation intensity to renderer targets without touching gameplay time")
	var invalid: Dictionary = P2WorldTimePresentationController.apply({"ok": true, "presentation_value": 2.0}, environment, light)
	_check(not invalid.get("ok", true), "P2-F rejects out-of-range presentation intensity")
	environment = null
	light.free()
	if failures.is_empty():
		print("P2 world-time presentation tests passed")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
