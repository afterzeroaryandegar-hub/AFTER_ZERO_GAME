extends Node
## Independent background injury and doctor-infection treatments.
## [PLACEHOLDER] PROVISIONAL BALANCE ONLY: injury/doctor treatment durations, facility/doctor time multipliers and one-item medicine consumption below are integration scaffolding, not approved final balance; see docs/P1_PROVISIONAL_BALANCE_PROFILE.md. Approved medicine/recovery and infection-rescue rules remain governed by the DEC register.

signal treatment_started(treatment_id: String, target_type: StringName)
signal treatment_completed(treatment_id: String, target_type: StringName)
signal treatment_failed(treatment_id: String, target_type: StringName)

const HOUR_USEC: int = 3_600_000_000

var facility_level: int = 0
var doctor_present: bool = false
var treatments: Array[Dictionary] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SimulationClock.step_advanced.connect(_on_simulation_step)


func configure_medical_support(level: int, has_doctor: bool) -> void:
	facility_level = clampi(level, 0, 2)
	doctor_present = has_doctor


func start_all_eligible_injury_treatments(at_treatment_facility: bool) -> int:
	if not at_treatment_facility:
		return 0
	var started: int = 0
	for injury in InjurySystem.get_active_injuries():
		var injury_id: String = str(injury["id"])
		if _has_treatment_for_target("injury", injury_id):
			continue
		var is_bite_wound: bool = str(injury["family"]) == "wound_bite"
		if is_bite_wound and not doctor_present:
			continue
		var base_hours: float = 6.0 if is_bite_wound else _injury_duration_hours(str(injury["severity"]))
		var duration_usec: int = _adjusted_duration_usec(base_hours * float(HOUR_USEC), true)
		var treatment_id: String = "physical_treatment_" + injury_id
		if not InjurySystem.mark_treatment_started(injury_id):
			continue
		treatments.append({
			"id": treatment_id,
			"target_type": "injury",
			"target_id": injury_id,
			"method": "doctor" if is_bite_wound else "facility",
			"started_at_usec": SimulationClock.simulation_time_usec,
			"due_at_usec": SimulationClock.simulation_time_usec + duration_usec,
			"duration_usec": duration_usec,
			"status": "active"
		})
		WorldSessionCoordinator.dispatch_signal(self, &"treatment_started", [treatment_id, &"injury"])
		started += 1
	return started


func start_doctor_infection_treatment(at_shelter: bool) -> bool:
	if not at_shelter or not doctor_present or ZombieInfectionSystem.get_stage() != &"active":
		return false
	var case_id: String = str(ZombieInfectionSystem.infection_case.get("case_id", ""))
	if case_id.is_empty() or _has_treatment_for_target("zombie_infection", case_id):
		return false
	var duration_usec: int = _adjusted_duration_usec(12.0 * float(HOUR_USEC), true)
	var due_at: int = SimulationClock.simulation_time_usec + duration_usec
	if due_at >= ZombieInfectionSystem.get_active_deadline_usec():
		return false
	var treatment_id: String = "doctor_infection_" + case_id
	treatments.append({
		"id": treatment_id,
		"target_type": "zombie_infection",
		"target_id": case_id,
		"method": "doctor",
		"started_at_usec": SimulationClock.simulation_time_usec,
		"due_at_usec": due_at,
		"duration_usec": duration_usec,
		"status": "active"
	})
	WorldSessionCoordinator.dispatch_signal(self, &"treatment_started", [treatment_id, &"zombie_infection"])
	return true


func use_special_anti_infection_medicine() -> bool:
	if InventoryManager.get_count(&"zombie_antibiotic") <= 0:
		return false
	var case_id: String = str(ZombieInfectionSystem.infection_case.get("case_id", ""))
	var event_id: String = "special_medicine_" + case_id
	if not ZombieInfectionSystem.apply_special_medicine(event_id):
		return false
	return InventoryManager.remove_item(&"zombie_antibiotic", 1)


func use_general_medicine() -> bool:
	if InventoryManager.get_count(&"general_medicine") <= 0:
		return false
	if not SurvivalState.activate_general_medicine():
		return false
	return InventoryManager.remove_item(&"general_medicine", 1)


func begin_general_illness_recovery(clean_water_available: bool, resting: bool) -> bool:
	return SurvivalState.begin_general_illness_recovery(clean_water_available, resting)


func cancel_treatments_for_target(target_type: String, target_id: String, except_treatment_id: String = "") -> void:
	for treatment in treatments:
		if str(treatment["status"]) != "active":
			continue
		if str(treatment["target_type"]) != target_type or str(treatment["target_id"]) != target_id:
			continue
		if str(treatment["id"]) == except_treatment_id:
			continue
		treatment["status"] = "failed"
		WorldSessionCoordinator.dispatch_signal(self, &"treatment_failed", [str(treatment["id"]), StringName(target_type)])


func get_active_treatment_count() -> int:
	var count: int = 0
	for treatment in treatments:
		if str(treatment["status"]) == "active":
			count += 1
	return count


func get_nearest_completion_remaining_usec() -> int:
	var nearest: int = -1
	for treatment in treatments:
		if str(treatment["status"]) != "active":
			continue
		var remaining: int = maxi(0, int(treatment["due_at_usec"]) - SimulationClock.simulation_time_usec)
		if nearest < 0 or remaining < nearest:
			nearest = remaining
	return nearest


func snapshot() -> Dictionary:
	return {
		"facility_level": facility_level,
		"doctor_present": doctor_present,
		"treatments": treatments.duplicate(true)
	}


func restore_snapshot(data: Variant) -> bool:
	if not is_valid_snapshot(data):
		return false
	facility_level = int(data["facility_level"])
	doctor_present = bool(data["doctor_present"])
	treatments.clear()
	for record in data["treatments"]:
		treatments.append(record.duplicate(true))
	return true


func is_valid_snapshot(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var level: Variant = data.get("facility_level", null)
	if typeof(level) != TYPE_INT or int(level) < 0 or int(level) > 2:
		return false
	if typeof(data.get("doctor_present", null)) != TYPE_BOOL:
		return false
	var records: Variant = data.get("treatments", null)
	if not (records is Array):
		return false
	var ids: Dictionary = {}
	var active_targets: Dictionary = {}
	for record in records:
		if not (record is Dictionary):
			return false
		for key in ["id", "target_type", "target_id", "method", "status"]:
			if typeof(record.get(key, null)) != TYPE_STRING or String(record[key]).is_empty():
				return false
		if str(record["target_type"]) not in ["injury", "zombie_infection"]:
			return false
		if str(record["method"]) not in ["facility", "doctor"]:
			return false
		if str(record["status"]) not in ["active", "completed", "failed"]:
			return false
		for key in ["started_at_usec", "due_at_usec", "duration_usec"]:
			if typeof(record.get(key, null)) != TYPE_INT or int(record[key]) < 0:
				return false
		if int(record["duration_usec"]) <= 0 or int(record["due_at_usec"]) < int(record["started_at_usec"]):
			return false
		if int(record["duration_usec"]) != int(record["due_at_usec"]) - int(record["started_at_usec"]):
			return false
		if ids.has(str(record["id"])):
			return false
		ids[str(record["id"])] = true
		if str(record["status"]) == "active":
			var target_key: String = str(record["target_type"]) + ":" + str(record["target_id"])
			if active_targets.has(target_key):
				return false
			active_targets[target_key] = true
	return true


func prepare_treatments_restore(data: Variant) -> Dictionary:
	if not is_valid_treatments(data):
		return {}
	return {"participant": "treatments", "snapshot": data.duplicate(true)}


func commit_prepared_treatments_restore(prepared: Variant) -> bool:
	if not (prepared is Dictionary) or str(prepared.get("participant", "")) != "treatments":
		return false
	var candidate: Variant = prepared.get("snapshot", null)
	if not is_valid_treatments(candidate):
		return false
	return restore_treatments(candidate)


func is_valid_treatments(records: Variant) -> bool:
	return is_valid_snapshot({
		"facility_level": facility_level,
		"doctor_present": doctor_present,
		"treatments": records
	})


func restore_treatments(records: Variant) -> bool:
	if not is_valid_treatments(records):
		return false
	treatments.clear()
	for record in records:
		treatments.append(record.duplicate(true))
	return true


func prepare_medical_restore(data: Variant) -> Dictionary:
	if not is_valid_medical_state(data):
		return {}
	return {"participant": "treatment_medical", "snapshot": data.duplicate(true)}


func commit_prepared_medical_restore(prepared: Variant) -> bool:
	if not (prepared is Dictionary) or str(prepared.get("participant", "")) != "treatment_medical":
		return false
	var candidate: Variant = prepared.get("snapshot", null)
	if not is_valid_medical_state(candidate):
		return false
	return restore_medical_state(candidate)


func is_valid_medical_state(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var level: Variant = data.get("facility_level", null)
	return typeof(level) == TYPE_INT and int(level) >= 0 and int(level) <= 2 and typeof(data.get("doctor_present", null)) == TYPE_BOOL


func restore_medical_state(data: Variant) -> bool:
	if not is_valid_medical_state(data):
		return false
	facility_level = int(data["facility_level"])
	doctor_present = bool(data["doctor_present"])
	return true


func reset() -> void:
	facility_level = 0
	doctor_present = false
	treatments.clear()


func _on_simulation_step(step_usec: int) -> void:
	if step_usec <= 0:
		return
	var now: int = SimulationClock.simulation_time_usec
	for treatment in treatments:
		if str(treatment["status"]) != "active" or now < int(treatment["due_at_usec"]):
			continue
		var completed: bool = false
		match str(treatment["target_type"]):
			"injury":
				completed = InjurySystem.complete_injury(str(treatment["target_id"]))
			"zombie_infection":
				completed = ZombieInfectionSystem.clear_with_doctor(str(treatment["id"]))
		treatment["status"] = "completed" if completed else "failed"
		if completed:
			WorldSessionCoordinator.dispatch_signal(self, &"treatment_completed", [str(treatment["id"]), StringName(str(treatment["target_type"]))])
		else:
			WorldSessionCoordinator.dispatch_signal(self, &"treatment_failed", [str(treatment["id"]), StringName(str(treatment["target_type"]))])


func _has_treatment_for_target(target_type: String, target_id: String) -> bool:
	for treatment in treatments:
		if str(treatment["target_type"]) == target_type and str(treatment["target_id"]) == target_id:
			if str(treatment["status"]) in ["active", "completed"]:
				return true
	return false


func _adjusted_duration_usec(base_usec: float, doctor_eligible: bool) -> int:
	var multiplier: float = 1.0
	if facility_level == 1:
		multiplier *= 0.75
	elif facility_level == 2:
		multiplier *= 0.5
	if doctor_present and doctor_eligible:
		multiplier *= 0.75
	return maxi(1, roundi(base_usec * multiplier))


func _injury_duration_hours(severity: String) -> float:
	match severity:
		"minor":
			return 4.0
		"serious":
			return 12.0
		"critical":
			return 24.0
	return 0.0
