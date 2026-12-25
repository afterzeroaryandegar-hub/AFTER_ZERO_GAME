extends Node
## Single authoritative fixed-step simulation clock. No wall-clock/offline progression.

signal step_advanced(step_usec: int)
signal emergency_paused(reason: String)

const STEP_USEC: int = 1_000_000
const MAX_INT64: int = 9_223_372_036_854_775_807
const MAX_STEPS_PER_FRAME: int = 6
const MAX_FRAME_DELTA_SEC: float = 0.5
const NORMAL_RATE: int = 12
const SLEEP_REST_RATE: int = 60

var simulation_time_usec: int = 0
var pending_simulation_usec: int = 0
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
		# The rejected long-stall delta is never added. Previously accepted pending
		# whole steps and the fractional remainder remain valid and are preserved.
		emergency_pause_active = true
		simulation_enabled = false
		get_tree().paused = true
		WorldSessionCoordinator.dispatch_signal(self, &"emergency_paused", ["FRAME_STALL_OVER_500MS"])
		return

	var rate: int = SLEEP_REST_RATE if sleep_rest_mode else NORMAL_RATE
	var incoming_usec: int = roundi(delta * float(rate) * 1_000_000.0)
	var accumulated_usec: int = simulation_step_remainder_usec + incoming_usec
	var newly_pending_usec: int = accumulated_usec - (accumulated_usec % STEP_USEC)
	var next_remainder_usec: int = accumulated_usec % STEP_USEC
	if pending_simulation_usec > MAX_INT64 - newly_pending_usec or simulation_time_usec > MAX_INT64 - pending_simulation_usec - newly_pending_usec - next_remainder_usec:
		_pause_for_clock_overflow()
		return
	pending_simulation_usec += newly_pending_usec
	simulation_step_remainder_usec = next_remainder_usec
	var steps: int = 0
	while pending_simulation_usec >= STEP_USEC and steps < MAX_STEPS_PER_FRAME:
		if simulation_time_usec > MAX_INT64 - STEP_USEC:
			_pause_for_clock_overflow()
			return
		pending_simulation_usec -= STEP_USEC
		simulation_time_usec += STEP_USEC
		_dispatching_step = true
		WorldSessionCoordinator.dispatch_signal(self, &"step_advanced", [STEP_USEC])
		_dispatching_step = false
		steps += 1


func _pause_for_clock_overflow() -> void:
	push_error("SimulationClock: signed 64-bit simulation time capacity exhausted.")
	emergency_pause_active = true
	simulation_enabled = false
	get_tree().paused = true
	WorldSessionCoordinator.dispatch_signal(self, &"emergency_paused", ["SIMULATION_CLOCK_OVERFLOW"])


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
		"pending_simulation_usec": pending_simulation_usec,
		"simulation_step_remainder_usec": simulation_step_remainder_usec,
		"sleep_rest_mode": sleep_rest_mode,
		"simulation_enabled": simulation_enabled,
		"emergency_pause_active": emergency_pause_active
	}


func restore_snapshot(data: Variant) -> bool:
	if not is_valid_snapshot(data):
		return false
	simulation_time_usec = int(data["simulation_time_usec"])
	pending_simulation_usec = int(data["pending_simulation_usec"])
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
	var pending: Variant = data.get("pending_simulation_usec", null)
	var remainder: Variant = data.get("simulation_step_remainder_usec", null)
	if typeof(time) != TYPE_INT or int(time) < 0 or int(time) % STEP_USEC != 0:
		return false
	if typeof(pending) != TYPE_INT or int(pending) < 0 or int(pending) % STEP_USEC != 0:
		return false
	if typeof(remainder) != TYPE_INT or int(remainder) < 0 or int(remainder) >= STEP_USEC:
		return false
	if int(time) > MAX_INT64 - int(pending) - int(remainder):
		return false
	for key in ["sleep_rest_mode", "simulation_enabled", "emergency_pause_active"]:
		if typeof(data.get(key, null)) != TYPE_BOOL:
			return false
	return true


func reset_clock() -> void:
	simulation_time_usec = 0
	pending_simulation_usec = 0
	simulation_step_remainder_usec = 0
	sleep_rest_mode = false
	simulation_enabled = true
	emergency_pause_active = false


func restore_clock(time_usec: int, remainder_usec: int, pending_usec: int = 0) -> bool:
	if time_usec < 0 or time_usec % STEP_USEC != 0 or pending_usec < 0 or pending_usec % STEP_USEC != 0 or remainder_usec < 0 or remainder_usec >= STEP_USEC or time_usec > MAX_INT64 - pending_usec - remainder_usec:
		return false
	simulation_time_usec = time_usec
	pending_simulation_usec = pending_usec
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
