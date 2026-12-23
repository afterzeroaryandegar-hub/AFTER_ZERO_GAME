extends Node
## Tracks only zombies that have contributed to the current continuous encounter.

signal encounter_started(encounter_id: int)
signal encounter_closed(encounter_id: int)
signal threat_detected(encounter_id: int)

const SAFE_EXIT_USEC: int = 10_000_000

var encounter_active: bool = false
var current_encounter_id: int = 0
var safe_elapsed_usec: int = 0
var direct_threat_active: bool = false
var contributors: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SimulationClock.step_advanced.connect(_on_simulation_step)


func report_zombie_state(zombie_id: String, zombie_state: StringName) -> void:
	if zombie_id.is_empty():
		return
	if zombie_state == &"pursue" or zombie_state == &"attack":
		var threat_was_active: bool = has_active_threat()
		if not encounter_active:
			_start_encounter()
		contributors[zombie_id] = true
		safe_elapsed_usec = 0
		if not threat_was_active:
			WorldSessionCoordinator.dispatch_signal(self, &"threat_detected", [current_encounter_id])
	elif contributors.has(zombie_id):
		contributors[zombie_id] = false


func set_direct_threat_active(active: bool) -> void:
	var threat_was_active: bool = has_active_threat()
	direct_threat_active = active
	if active:
		if not encounter_active:
			_start_encounter()
		safe_elapsed_usec = 0
		if not threat_was_active:
			WorldSessionCoordinator.dispatch_signal(self, &"threat_detected", [current_encounter_id])


func has_active_threat() -> bool:
	if direct_threat_active:
		return true
	for contributor_id in contributors.keys():
		if bool(contributors[contributor_id]):
			return true
	return false


func get_current_encounter_id() -> int:
	return current_encounter_id if encounter_active else 0


func reset() -> void:
	encounter_active = false
	current_encounter_id = 0
	safe_elapsed_usec = 0
	direct_threat_active = false
	contributors.clear()


func _start_encounter() -> void:
	encounter_active = true
	current_encounter_id += 1
	safe_elapsed_usec = 0
	contributors.clear()
	WorldSessionCoordinator.dispatch_signal(self, &"encounter_started", [current_encounter_id])


func _on_simulation_step(step_usec: int) -> void:
	if not encounter_active or step_usec <= 0:
		return
	var active_contributor: bool = false
	for contributor_id in contributors.keys():
		if bool(contributors[contributor_id]):
			active_contributor = true
			break
	if active_contributor or direct_threat_active:
		safe_elapsed_usec = 0
		return
	safe_elapsed_usec += step_usec
	if safe_elapsed_usec >= SAFE_EXIT_USEC:
		var closed_id: int = current_encounter_id
		encounter_active = false
		contributors.clear()
		safe_elapsed_usec = 0
		direct_threat_active = false
		WorldSessionCoordinator.dispatch_signal(self, &"encounter_closed", [closed_id])
