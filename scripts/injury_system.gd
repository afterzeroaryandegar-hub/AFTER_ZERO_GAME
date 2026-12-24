extends Node
## Persistent independent physical injury cases. All Health damage is centralized.
## [PLACEHOLDER] PROVISIONAL BALANCE ONLY: injury Health-damage rates and movement/weapon multipliers below are integration scaffolding, not approved final balance; see docs/P1_PROVISIONAL_BALANCE_PROFILE.md.

signal injury_added(injury_id: String, severity: StringName)
signal critical_injury_detected(injury_id: String)

const HOUR_USEC: int = 3_600_000_000
const FAMILIES: Array[String] = ["wound_bite", "impact", "burn"]
const SEVERITIES: Array[String] = ["minor", "serious", "critical"]
const LOCATIONS: Array[String] = ["leg", "hand_arm", "torso", "other"]
const STATUSES: Array[String] = ["active", "under_treatment", "recovered"]

var injuries: Array[Dictionary] = []
var _seen_event_ids: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SimulationClock.step_advanced.connect(_on_simulation_step)


func add_injury(event_id: String, family: String, severity: String, location: String = "other") -> String:
	if event_id.is_empty() or _seen_event_ids.has(event_id):
		return ""
	if family not in FAMILIES or severity not in SEVERITIES or location not in LOCATIONS:
		return ""
	_seen_event_ids[event_id] = true
	var injury_id: String = "injury_" + event_id
	if _find_index(injury_id) >= 0:
		return ""
	var record: Dictionary = {
		"id": injury_id,
		"family": family,
		"severity": severity,
		"location": location,
		"source_event_id": event_id,
		"created_at_usec": SimulationClock.simulation_time_usec,
		"status": "active"
	}
	injuries.append(record)
	WorldSessionCoordinator.dispatch_signal(self, &"injury_added", [injury_id, StringName(severity)])
	if severity == "critical":
		WorldSessionCoordinator.dispatch_signal(self, &"critical_injury_detected", [injury_id])
	return injury_id


func has_source_event(event_id: String) -> bool:
	return not event_id.is_empty() and _seen_event_ids.has(event_id)


func mark_treatment_started(injury_id: String) -> bool:
	var index: int = _find_index(injury_id)
	if index < 0 or str(injuries[index]["status"]) != "active":
		return false
	injuries[index]["status"] = "under_treatment"
	return true


func complete_injury(injury_id: String) -> bool:
	var index: int = _find_index(injury_id)
	if index < 0 or str(injuries[index]["status"]) == "recovered":
		return false
	injuries[index]["status"] = "recovered"
	return true


func get_active_injuries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for injury in injuries:
		if str(injury["status"]) != "recovered":
			result.append(injury.duplicate(true))
	return result


func get_movement_multiplier() -> float:
	var multiplier: float = 1.0
	for injury in injuries:
		if str(injury["status"]) == "recovered":
			continue
		if str(injury["location"]) == "leg" or str(injury["location"]) == "torso":
			multiplier *= _severity_multiplier(str(injury["severity"]))
	return multiplier


func get_weapon_use_multiplier() -> float:
	var multiplier: float = 1.0
	for injury in injuries:
		if str(injury["status"]) == "recovered" or str(injury["location"]) != "hand_arm":
			continue
		multiplier *= _severity_multiplier(str(injury["severity"]))
	return multiplier


func get_health_damage_rate(injury: Dictionary) -> float:
	if str(injury.get("status", "recovered")) == "recovered":
		return 0.0
	var family: String = str(injury.get("family", ""))
	var severity: String = str(injury.get("severity", ""))
	if family == "wound_bite" and str(injury.get("status", "")) == "under_treatment":
		return 0.0
	match family:
		"wound_bite":
			match severity:
				"minor": return 0.25
				"serious": return 1.0
				"critical": return 2.0
		"impact":
			match severity:
				"serious": return 0.25
				"critical": return 1.0
		"burn":
			match severity:
				"serious": return 0.5
				"critical": return 1.5
	return 0.0


func get_total_health_damage_rate_per_hour() -> float:
	var total: float = 0.0
	for injury in injuries:
		total += get_health_damage_rate(injury)
	return total


func snapshot() -> Array[Dictionary]:
	return injuries.duplicate(true)


func restore_snapshot(data: Variant) -> bool:
	if not is_valid_snapshot(data):
		return false
	injuries.clear()
	_seen_event_ids.clear()
	for record in data:
		injuries.append(record.duplicate(true))
	for injury in injuries:
		_seen_event_ids[str(injury["source_event_id"])] = true
	return true


func prepare_restore(data: Variant) -> Dictionary:
	if not is_valid_snapshot(data):
		return {}
	return {"participant": "injury_system", "snapshot": data.duplicate(true)}


func commit_prepared_restore(prepared: Variant) -> bool:
	if not (prepared is Dictionary) or str(prepared.get("participant", "")) != "injury_system":
		return false
	var candidate: Variant = prepared.get("snapshot", null)
	if not is_valid_snapshot(candidate):
		return false
	return restore_snapshot(candidate)


func is_valid_snapshot(data: Variant) -> bool:
	if not (data is Array):
		return false
	var records: Array = data
	var ids: Dictionary = {}
	var source_event_ids: Dictionary = {}
	for record in records:
		if not (record is Dictionary):
			return false
		for key in ["id", "family", "severity", "location", "source_event_id", "status"]:
			if typeof(record.get(key, null)) != TYPE_STRING or String(record[key]).is_empty():
				return false
		if str(record["family"]) not in FAMILIES or str(record["severity"]) not in SEVERITIES:
			return false
		if str(record["location"]) not in LOCATIONS or str(record["status"]) not in STATUSES:
			return false
		if typeof(record.get("created_at_usec", null)) != TYPE_INT or int(record["created_at_usec"]) < 0:
			return false
		if ids.has(str(record["id"])) or source_event_ids.has(str(record["source_event_id"])):
			return false
		if str(record["id"]) != "injury_" + str(record["source_event_id"]):
			return false
		ids[str(record["id"])] = true
		source_event_ids[str(record["source_event_id"])] = true
	return true


func reset() -> void:
	injuries.clear()
	_seen_event_ids.clear()


func _on_simulation_step(step_usec: int) -> void:
	if step_usec <= 0:
		return
	var now: int = SimulationClock.simulation_time_usec
	for injury in injuries:
		var rate: float = get_health_damage_rate(injury)
		if rate <= 0.0:
			continue
		var amount: float = rate * float(step_usec) / float(HOUR_USEC)
		HealthAuthority.apply_periodic_damage("injury_" + str(injury["id"]), now, amount, &"injury")


func _find_index(injury_id: String) -> int:
	for index in range(injuries.size()):
		if str(injuries[index].get("id", "")) == injury_id:
			return index
	return -1


func _severity_multiplier(severity: String) -> float:
	match severity:
		"serious":
			return 0.9
		"critical":
			return 0.8
	return 1.0
