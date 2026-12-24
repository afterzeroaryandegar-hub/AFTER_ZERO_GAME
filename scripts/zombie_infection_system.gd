extends Node
## One unresolved zombie-infection case with deterministic bite thresholds and deadlines.

signal infection_stage_changed(stage: StringName)
signal infection_warning(code: StringName, message: String)
signal infection_cleared

const HOUR_USEC: int = 3_600_000_000
const ACTIVE_WINDOW_USEC: int = 24 * HOUR_USEC
const CRITICAL_WINDOW_USEC: int = 48 * HOUR_USEC

var infection_case: Dictionary = {}
var _seen_bite_event_ids: Dictionary = {}
var _seen_treatment_event_ids: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SimulationClock.step_advanced.connect(_on_simulation_step)


func register_bite(event_id: String, encounter_id: int = 0) -> bool:
	if event_id.is_empty() or encounter_id < 0 or _seen_bite_event_ids.has(event_id):
		return false
	_seen_bite_event_ids[event_id] = true
	var now: int = SimulationClock.simulation_time_usec
	if infection_case.is_empty() or str(infection_case.get("stage", "clear")) == "clear":
		infection_case = {
			"case_id": "infection_%d_%s" % [now, event_id],
			"bite_count": 0,
			"stage": "clear",
			"active_started_at_usec": 0,
			"active_deadline_usec": 0,
			"critical_started_at_usec": 0,
			"critical_deadline_usec": 0,
			"expired": false,
			"warnings": _empty_warning_flags(),
			"last_encounter_id": encounter_id
		}
	infection_case["bite_count"] = int(infection_case.get("bite_count", 0)) + 1
	infection_case["last_encounter_id"] = encounter_id
	var count: int = int(infection_case["bite_count"])
	if count == 1 and str(infection_case["stage"]) == "clear":
		infection_case["stage"] = "suspicious"
		WorldSessionCoordinator.dispatch_signal(self, &"infection_warning", [&"suspicious", "Zombie bite recorded: infection risk is unresolved."])
		WorldSessionCoordinator.dispatch_signal(self, &"infection_stage_changed", [&"suspicious"])
	elif count >= 5 and str(infection_case["stage"]) != "critical":
		_enter_critical(now)
	elif count >= 2 and str(infection_case["stage"]) == "suspicious":
		_enter_active(now)
	return true


func apply_special_medicine(event_id: String) -> bool:
	if event_id.is_empty() or _seen_treatment_event_ids.has(event_id):
		return false
	var stage: String = str(infection_case.get("stage", "clear"))
	if stage not in ["active", "critical"]:
		return false
	_seen_treatment_event_ids[event_id] = true
	_clear_case()
	return true


func clear_with_doctor(event_id: String) -> bool:
	if event_id.is_empty() or _seen_treatment_event_ids.has(event_id):
		return false
	if str(infection_case.get("stage", "clear")) != "active":
		return false
	if SimulationClock.simulation_time_usec >= int(infection_case.get("active_deadline_usec", 0)):
		return false
	_seen_treatment_event_ids[event_id] = true
	_clear_case(event_id)
	return true


func get_stage() -> StringName:
	return StringName(str(infection_case.get("stage", "clear")))


func get_active_deadline_usec() -> int:
	return int(infection_case.get("active_deadline_usec", 0))


func get_critical_deadline_usec() -> int:
	return int(infection_case.get("critical_deadline_usec", 0))


func is_unresolved() -> bool:
	return not infection_case.is_empty() and str(infection_case.get("stage", "clear")) != "clear"


func snapshot() -> Dictionary:
	return {
		"infection_case": infection_case.duplicate(true),
		"seen_bite_event_ids": _seen_bite_event_ids.duplicate(true),
		"seen_treatment_event_ids": _seen_treatment_event_ids.duplicate(true)
	}


func restore_snapshot(data: Variant) -> bool:
	if not is_valid_snapshot(data):
		return false
	infection_case = data["infection_case"].duplicate(true)
	_seen_bite_event_ids = data["seen_bite_event_ids"].duplicate(true)
	_seen_treatment_event_ids = data["seen_treatment_event_ids"].duplicate(true)
	return true


func prepare_restore(data: Variant) -> Dictionary:
	if not is_valid_snapshot(data):
		return {}
	return {"participant": "zombie_infection_system", "snapshot": data.duplicate(true)}


func commit_prepared_restore(prepared: Variant) -> bool:
	if not (prepared is Dictionary) or str(prepared.get("participant", "")) != "zombie_infection_system":
		return false
	var candidate: Variant = prepared.get("snapshot", null)
	if not is_valid_snapshot(candidate):
		return false
	return restore_snapshot(candidate)


func is_valid_snapshot(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	for key in ["seen_bite_event_ids", "seen_treatment_event_ids"]:
		var events: Variant = data.get(key, null)
		if not (events is Dictionary):
			return false
		for event_id in events.keys():
			if String(event_id).is_empty() or typeof(events[event_id]) != TYPE_BOOL or not bool(events[event_id]):
				return false
	var current: Variant = data.get("infection_case", null)
	if not (current is Dictionary):
		return false
	if current.is_empty():
		return true
	if typeof(current.get("case_id", null)) != TYPE_STRING or String(current["case_id"]).is_empty():
		return false
	if typeof(current.get("bite_count", null)) != TYPE_INT or int(current["bite_count"]) < 1:
		return false
	var bite_count: int = int(current["bite_count"])
	var stage: String = str(current.get("stage", ""))
	if stage not in ["suspicious", "active", "critical"]:
		return false
	var recorded_bite_count: int = 0
	for recorded_event_id in data["seen_bite_event_ids"].keys():
		if bool(data["seen_bite_event_ids"][recorded_event_id]):
			recorded_bite_count += 1
	if bite_count > recorded_bite_count:
		return false
	if (stage == "suspicious" and bite_count != 1) or (stage == "active" and bite_count not in [2, 3, 4]) or (stage == "critical" and bite_count < 5):
		return false
	for key in ["active_started_at_usec", "active_deadline_usec", "critical_started_at_usec", "critical_deadline_usec", "last_encounter_id"]:
		if typeof(current.get(key, null)) != TYPE_INT or int(current[key]) < 0:
			return false
	if typeof(current.get("expired", null)) != TYPE_BOOL:
		return false
	var active_started: int = int(current["active_started_at_usec"])
	var active_deadline: int = int(current["active_deadline_usec"])
	var critical_started: int = int(current["critical_started_at_usec"])
	var critical_deadline: int = int(current["critical_deadline_usec"])
	if stage == "suspicious":
		if active_started != 0 or active_deadline != 0 or critical_started != 0 or critical_deadline != 0 or bool(current["expired"]):
			return false
	elif stage == "active":
		if active_deadline != active_started + ACTIVE_WINDOW_USEC or critical_started != 0 or critical_deadline != 0 or bool(current["expired"]):
			return false
	elif stage == "critical":
		if active_deadline != active_started + ACTIVE_WINDOW_USEC or critical_deadline != critical_started + CRITICAL_WINDOW_USEC:
			return false
	var warnings: Variant = current.get("warnings", null)
	if not (warnings is Dictionary):
		return false
	for key in _empty_warning_flags().keys():
		if typeof(warnings.get(key, null)) != TYPE_BOOL:
			return false
	if stage in ["active", "critical"] and not bool(warnings["active_start"]):
		return false
	if stage == "critical" and not bool(warnings["critical_start"]):
		return false
	return true


func reset() -> void:
	infection_case.clear()
	_seen_bite_event_ids.clear()
	_seen_treatment_event_ids.clear()


func _on_simulation_step(step_usec: int) -> void:
	if infection_case.is_empty() or step_usec <= 0:
		return
	var now: int = SimulationClock.simulation_time_usec
	var stage: String = str(infection_case.get("stage", "clear"))
	if stage == "active":
		var deadline: int = int(infection_case["active_deadline_usec"])
		var remaining: int = deadline - now
		_emit_countdown_warning("active_6h", remaining, 6 * HOUR_USEC, &"active_6h", "Zombie infection: six in-game hours remain for treatment.")
		_emit_countdown_warning("active_1h", remaining, HOUR_USEC, &"active_1h", "URGENT: one in-game hour remains to treat zombie infection.")
		if now >= deadline:
			_enter_critical(now)
	elif stage == "critical":
		var deadline: int = int(infection_case["critical_deadline_usec"])
		var remaining: int = deadline - now
		_emit_countdown_warning("critical_24h", remaining, 24 * HOUR_USEC, &"critical_24h", "Critical infection: 24 in-game hours remain.")
		_emit_countdown_warning("critical_6h", remaining, 6 * HOUR_USEC, &"critical_6h", "CRITICAL: six in-game hours remain.")
		_emit_countdown_warning("critical_1h", remaining, HOUR_USEC, &"critical_1h", "FINAL WARNING: one in-game hour remains.")
		if now >= deadline and not bool(infection_case.get("expired", false)):
			infection_case["expired"] = true
			HealthAuthority.apply_damage(
				"zombie_infection_fatal_" + str(infection_case["case_id"]),
				HealthAuthority.current_health,
				&"zombie_infection"
			)


func _enter_active(now: int) -> void:
	infection_case["stage"] = "active"
	infection_case["active_started_at_usec"] = now
	infection_case["active_deadline_usec"] = now + ACTIVE_WINDOW_USEC
	infection_case["warnings"]["active_start"] = true
	WorldSessionCoordinator.dispatch_signal(self, &"infection_warning", [&"active_start", "Zombie infection is active. You have 24 in-game hours to treat it."])
	WorldSessionCoordinator.dispatch_signal(self, &"infection_stage_changed", [&"active"])


func _enter_critical(now: int) -> void:
	var active_case_id: String = str(infection_case.get("case_id", ""))
	if not active_case_id.is_empty():
		TreatmentSystem.cancel_treatments_for_target("zombie_infection", active_case_id)
	infection_case["stage"] = "critical"
	infection_case["critical_started_at_usec"] = now
	infection_case["critical_deadline_usec"] = now + CRITICAL_WINDOW_USEC
	infection_case["warnings"]["critical_start"] = true
	WorldSessionCoordinator.dispatch_signal(self, &"infection_warning", [&"critical_start", "Critical zombie infection. Only special anti-infection medicine can save you; 48 in-game hours remain."])
	WorldSessionCoordinator.dispatch_signal(self, &"infection_stage_changed", [&"critical"])


func _clear_case(except_treatment_id: String = "") -> void:
	var cleared_case_id: String = str(infection_case.get("case_id", ""))
	if not cleared_case_id.is_empty():
		TreatmentSystem.cancel_treatments_for_target("zombie_infection", cleared_case_id, except_treatment_id)
	infection_case.clear()
	WorldSessionCoordinator.dispatch_signal(self, &"infection_cleared", [])
	WorldSessionCoordinator.dispatch_signal(self, &"infection_stage_changed", [&"clear"])


func _emit_countdown_warning(flag: String, remaining: int, threshold: int, code: StringName, message: String) -> void:
	if remaining <= threshold and remaining > threshold - 1_000_000 and not bool(infection_case["warnings"].get(flag, false)):
		infection_case["warnings"][flag] = true
		WorldSessionCoordinator.dispatch_signal(self, &"infection_warning", [code, message])


func _empty_warning_flags() -> Dictionary:
	return {
		"active_start": false,
		"active_6h": false,
		"active_1h": false,
		"critical_start": false,
		"critical_24h": false,
		"critical_6h": false,
		"critical_1h": false
	}
