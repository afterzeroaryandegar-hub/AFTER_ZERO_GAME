extends Node
## Single authoritative fixed-step simulation clock. No wall-clock/offline progression.

signal step_advanced(step_usec: int)
signal emergency_paused(reason: String)

const STEP_USEC: int = 1_000_000
const MAX_STEPS_PER_FRAME: int = 6
const MAX_FRAME_DELTA_SEC: float = 0.5
const NORMAL_RATE: int = 12
const SLEEP_REST_RATE: int = 60

var simulation_time_usec: int = 0
var simulation_step_remainder_usec: int = 0
var sleep_rest_mode: bool = false
var simulation_enabled: bool = true
var emergency_pause_active: bool = false
var _dispatching_step: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	if not WorldSessionCoordinator.is_active() or not WorldSessionCoordinator.is_world_runtime_ready():
		return
	if not simulation_enabled or get_tree().paused or delta <= 0.0:
		return
	if delta > MAX_FRAME_DELTA_SEC:
		emergency_pause_active = true
		simulation_enabled = false
		simulation_step_remainder_usec = 0
		get_tree().paused = true
		WorldSessionCoordinator.dispatch_signal(self, &"emergency_paused", ["FRAME_STALL_OVER_500MS"])
		return

	var rate: int = SLEEP_REST_RATE if sleep_rest_mode else NORMAL_RATE
	var incoming_usec: int = roundi(delta * float(rate) * 1_000_000.0)
	var accumulator_cap: int = (MAX_STEPS_PER_FRAME + 1) * STEP_USEC - 1
	var available_capacity: int = maxi(0, accumulator_cap - simulation_step_remainder_usec)
	simulation_step_remainder_usec += mini(incoming_usec, available_capacity)
	var steps: int = 0
	while simulation_step_remainder_usec >= STEP_USEC and steps < MAX_STEPS_PER_FRAME:
		simulation_step_remainder_usec -= STEP_USEC
		simulation_time_usec += STEP_USEC
		_dispatching_step = true
		WorldSessionCoordinator.dispatch_signal(self, &"step_advanced", [STEP_USEC])
		_dispatching_step = false
		steps += 1


func is_dispatching_step() -> bool:
	return _dispatching_step


func set_sleep_rest_mode(active: bool) -> void:
	sleep_rest_mode = active


func set_simulation_enabled(active: bool) -> void:
	simulation_enabled = active
	if active:
		emergency_pause_active = false


func snapshot() -> Dictionary:
	return {
		"simulation_time_usec": simulation_time_usec,
		"simulation_step_remainder_usec": simulation_step_remainder_usec,
		"sleep_rest_mode": sleep_rest_mode,
		"simulation_enabled": simulation_enabled,
		"emergency_pause_active": emergency_pause_active
	}


func restore_snapshot(data: Variant) -> bool:
	if not is_valid_snapshot(data):
		return false
	simulation_time_usec = int(data["simulation_time_usec"])
	simulation_step_remainder_usec = int(data["simulation_step_remainder_usec"])
	sleep_rest_mode = bool(data["sleep_rest_mode"])
	simulation_enabled = bool(data["simulation_enabled"])
	emergency_pause_active = bool(data["emergency_pause_active"])
	return true


func prepare_restore(data: Variant) -> Dictionary:
	if not is_valid_snapshot(data):
		return {}
	return {"participant": "simulation_clock", "snapshot": data.duplicate(true)}


func commit_prepared_restore(prepared: Variant) -> bool:
	if not (prepared is Dictionary) or str(prepared.get("participant", "")) != "simulation_clock":
		return false
	var candidate: Variant = prepared.get("snapshot", null)
	if not is_valid_snapshot(candidate):
		return false
	return restore_snapshot(candidate)


func is_valid_snapshot(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var time: Variant = data.get("simulation_time_usec", null)
	var remainder: Variant = data.get("simulation_step_remainder_usec", null)
	if typeof(time) != TYPE_INT or int(time) < 0 or int(time) % STEP_USEC != 0:
		return false
	if typeof(remainder) != TYPE_INT or int(remainder) < 0 or int(remainder) >= STEP_USEC:
		return false
	for key in ["sleep_rest_mode", "simulation_enabled", "emergency_pause_active"]:
		if typeof(data.get(key, null)) != TYPE_BOOL:
			return false
	return true


func reset_clock() -> void:
	simulation_time_usec = 0
	simulation_step_remainder_usec = 0
	sleep_rest_mode = false
	simulation_enabled = true
	emergency_pause_active = false


func restore_clock(time_usec: int, remainder_usec: int) -> bool:
	if time_usec < 0 or time_usec % STEP_USEC != 0 or remainder_usec < 0 or remainder_usec >= STEP_USEC:
		return false
	simulation_time_usec = time_usec
	simulation_step_remainder_usec = remainder_usec
	sleep_rest_mode = false
	simulation_enabled = true
	emergency_pause_active = false
	return true


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		simulation_enabled = false
		get_tree().paused = true
		WorldSessionCoordinator.dispatch_signal(self, &"emergency_paused", ["APPLICATION_FOCUS_LOST"])
