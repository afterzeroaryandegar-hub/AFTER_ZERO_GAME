class_name P2WorldTimePresentationConfig
extends RefCounted
## Versioned P2 visual baseline derived from the approved P1 clock conversion.
## Values are normalized presentation intensity only; they do not alter gameplay.

const CONFIG_VERSION: int = 1
const DAY_LENGTH_USEC: int = 86400000000
const NIGHT_INTENSITY: float = 0.15
const DAWN_DUSK_INTENSITY: float = 0.50
const NOON_INTENSITY: float = 1.0

static var _cached_daylight_curve: Curve


static func daylight_curve() -> Curve:
	if _cached_daylight_curve == null:
		_cached_daylight_curve = Curve.new()
		_cached_daylight_curve.add_point(Vector2(0.0, NIGHT_INTENSITY))
		_cached_daylight_curve.add_point(Vector2(0.25, DAWN_DUSK_INTENSITY))
		_cached_daylight_curve.add_point(Vector2(0.5, NOON_INTENSITY))
		_cached_daylight_curve.add_point(Vector2(0.75, DAWN_DUSK_INTENSITY))
		_cached_daylight_curve.add_point(Vector2(1.0, NIGHT_INTENSITY))
		_cached_daylight_curve.bake()
	return _cached_daylight_curve


static func sample(simulation_time_usec: int) -> Dictionary:
	return P2WorldTimeAdapter.sample(
		simulation_time_usec,
		DAY_LENGTH_USEC,
		daylight_curve()
	)
