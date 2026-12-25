extends Node
## Authoritative owner of hunger, thirst, fatigue, environmental exposure and general illness.
## [PLACEHOLDER] PROVISIONAL BALANCE ONLY: need depletion/activity penalties, exposure accumulation/protection coefficients, and Health-damage magnitudes below are integration scaffolding. They are not user-approved final balance; see docs/P1_PROVISIONAL_BALANCE_PROFILE.md. Approved fatigue/stage durations and temperature/exposure thresholds remain governed by the DEC register.

signal state_changed
signal warning_raised(code: StringName, message: String)

const HOUR_USEC: int = 3_600_000_000
const DAY_USEC: int = 86_400_000_000
const MAX_NEED: float = 100.0

var hunger: float = 100.0
var thirst: float = 100.0
var fatigue: float = 100.0
var environmental_exposure_index: float = 0.0
var ambient_temperature_c: float = 20.0
var has_environment_sample: bool = false

var is_resting: bool = false
var is_sleeping: bool = false
var sleep_fatigue_at_start: float = 100.0
var sleep_elapsed_usec: int = 0
var rest_elapsed_usec: int = 0

var clothing_protection: bool = false
var shelter_protection: bool = false
var heat_cooling_source: bool = false
var wind_exposure: bool = false
var rain_exposure: bool = false
var wetness_exposure: bool = false
var safe_environment: bool = false
var suitable_shelter_conditions: bool = false

var hunger_damage_remainder: float = 0.0
var thirst_damage_remainder: float = 0.0
var exposure_damage_remainder: float = 0.0
var illness_damage_remainder: float = 0.0
var exposure_warning_emitted: bool = false
var _illness_exposure_events: Dictionary = {}
var general_illness: Dictionary = {}
var _last_warning_stage: String = ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	SimulationClock.step_advanced.connect(_on_simulation_step)
	EncounterCoordinator.threat_detected.connect(_on_threat_detected)


func set_hunger(value: float) -> void:
	if not is_finite(value):
		return
	hunger = clampf(value, 0.0, MAX_NEED)
	WorldSessionCoordinator.dispatch_signal(self, &"state_changed", [])


func set_thirst(value: float) -> void:
	if not is_finite(value):
		return
	thirst = clampf(value, 0.0, MAX_NEED)
	WorldSessionCoordinator.dispatch_signal(self, &"state_changed", [])


func set_environment_snapshot(
	temperature_c: float,
	clothing: bool,
	shelter: bool,
	heating_or_cooling: bool,
	wind: bool,
	rain: bool,
	wet: bool,
	safe: bool,
	suitable_shelter: bool
) -> void:
	if not is_finite(temperature_c):
		return
	ambient_temperature_c = temperature_c
	has_environment_sample = true
	clothing_protection = clothing
	shelter_protection = shelter
	heat_cooling_source = heating_or_cooling
	wind_exposure = wind
	rain_exposure = rain
	wetness_exposure = wet
	safe_environment = safe
	suitable_shelter_conditions = suitable_shelter


func clear_environment_snapshot() -> void:
	has_environment_sample = false
	safe_environment = false
	suitable_shelter_conditions = false


func start_rest() -> bool:
	if is_resting or EncounterCoordinator.has_active_threat():
		return false
	is_resting = true
	is_sleeping = false
	rest_elapsed_usec = 0
	SimulationClock.set_sleep_rest_mode(true)
	return true


func start_sleep(safe_location: bool) -> bool:
	if not safe_location or is_resting or EncounterCoordinator.has_active_threat():
		return false
	is_resting = true
	is_sleeping = true
	rest_elapsed_usec = 0
	sleep_fatigue_at_start = fatigue
	sleep_elapsed_usec = 0
	SimulationClock.set_sleep_rest_mode(true)
	return true


func end_rest() -> void:
	is_resting = false
	is_sleeping = false
	SimulationClock.set_sleep_rest_mode(false)


func _on_threat_detected(_encounter_id: int) -> void:
	interrupt_rest_on_threat()


func interrupt_rest_on_threat() -> void:
	end_rest()


func expose_to_contaminated_water(event_id: String) -> bool:
	if event_id.is_empty() or _illness_exposure_events.has(event_id):
		return false
	_illness_exposure_events[event_id] = true
	var now: int = SimulationClock.simulation_time_usec
	if general_illness.is_empty() or str(general_illness.get("severity", "none")) == "recovered":
		illness_damage_remainder = 0.0
		general_illness = {
			"case_id": "general_illness_%d" % now,
			"severity": "mild",
			"stage_started_at_usec": now,
			"critical_started_at_usec": 0,
			"recovery_remaining_usec": 0,
			"recovery_started": false,
			"medicine_active": false,
			"contamination_active": true
		}
	else:
		var severity: String = str(general_illness.get("severity", "mild"))
		if severity == "mild":
			general_illness["severity"] = "serious"
		elif severity == "serious":
			general_illness["severity"] = "critical"
			general_illness["critical_started_at_usec"] = now
		general_illness["stage_started_at_usec"] = now
		general_illness["contamination_active"] = true
		general_illness["recovery_remaining_usec"] = maxi(
			int(general_illness.get("recovery_remaining_usec", 0)),
			_illness_recovery_duration_usec(str(general_illness["severity"]))
		)
	WorldSessionCoordinator.dispatch_signal(self, &"state_changed", [])
	return true


func has_contaminated_water_event(event_id: String) -> bool:
	return not event_id.is_empty() and _illness_exposure_events.has(event_id)


func end_contaminated_water_exposure() -> void:
	if not general_illness.is_empty():
		general_illness["contamination_active"] = false
		WorldSessionCoordinator.dispatch_signal(self, &"state_changed", [])


func begin_general_illness_recovery(clean_water_available: bool, resting: bool) -> bool:
	if general_illness.is_empty() or bool(general_illness.get("contamination_active", false)):
		return false
	if not clean_water_available or not resting or not is_resting:
		return false
	if bool(general_illness.get("recovery_started", false)):
		return false
	if str(general_illness.get("severity", "none")) == "recovered":
		return false
	if int(general_illness.get("recovery_remaining_usec", 0)) <= 0:
		general_illness["recovery_remaining_usec"] = _illness_recovery_duration_usec(
			str(general_illness.get("severity", "mild"))
		)
	general_illness["recovery_started"] = true
	WorldSessionCoordinator.dispatch_signal(self, &"state_changed", [])
	return true


func activate_general_medicine() -> bool:
	if general_illness.is_empty() or str(general_illness.get("severity", "none")) == "recovered":
		return false
	if bool(general_illness.get("medicine_active", false)):
		return false
	general_illness["medicine_active"] = true
	return true


func get_activity_multiplier() -> float:
	var multiplier: float = 1.0
	if hunger >= 20.0 and hunger < 40.0:
		multiplier *= 0.9
	elif hunger > 0.0 and hunger < 20.0:
		multiplier *= 0.8
	if thirst >= 20.0 and thirst < 40.0:
		multiplier *= 0.9
	elif thirst > 0.0 and thirst < 20.0:
		multiplier *= 0.8
	if fatigue >= 10.0 and fatigue < 30.0:
		multiplier *= 0.9
	elif fatigue < 10.0:
		multiplier *= 0.8
	if environmental_exposure_index >= 50.0:
		multiplier *= 0.9
	return multiplier


func get_periodic_health_damage_rate_per_hour() -> float:
	var rate: float = 0.0
	if hunger <= 0.0:
		rate += 1.0
	if thirst <= 0.0:
		rate += 2.0
	if environmental_exposure_index >= 90.0:
		rate += 2.0
	elif environmental_exposure_index >= 75.0:
		rate += 1.0
	if not general_illness.is_empty() and not bool(general_illness.get("recovery_started", false)):
		var severity: String = str(general_illness.get("severity", "none"))
		if severity == "serious":
			rate += 1.0 / 6.0
		elif severity == "critical":
			var elapsed: int = SimulationClock.simulation_time_usec - int(general_illness.get("critical_started_at_usec", SimulationClock.simulation_time_usec))
			if elapsed >= 48 * HOUR_USEC:
				rate += 1.0
	return rate


func snapshot() -> Dictionary:
	return {
		"hunger": hunger,
		"thirst": thirst,
		"fatigue": fatigue,
		"ambient_temperature_c": ambient_temperature_c,
		"has_environment_sample": has_environment_sample,
		"clothing_protection": clothing_protection,
		"shelter_protection": shelter_protection,
		"heat_cooling_source": heat_cooling_source,
		"wind_exposure": wind_exposure,
		"rain_exposure": rain_exposure,
		"wetness_exposure": wetness_exposure,
		"safe_environment": safe_environment,
		"suitable_shelter_conditions": suitable_shelter_conditions,
		"last_warning_stage": _last_warning_stage,
		"environmental_exposure_index": environmental_exposure_index,
		"general_illness": general_illness.duplicate(true),
		"is_resting": is_resting,
		"is_sleeping": is_sleeping,
		"sleep_fatigue_at_start": sleep_fatigue_at_start,
		"sleep_elapsed_usec": sleep_elapsed_usec,
		"rest_elapsed_usec": rest_elapsed_usec,
		"hunger_damage_remainder": hunger_damage_remainder,
		"thirst_damage_remainder": thirst_damage_remainder,
		"exposure_damage_remainder": exposure_damage_remainder,
		"illness_damage_remainder": illness_damage_remainder,
		"exposure_warning_emitted": exposure_warning_emitted,
		"illness_exposure_events": _illness_exposure_events.duplicate(true)
	}


func restore_snapshot(data: Variant) -> bool:
	if not is_valid_snapshot(data):
		return false
	hunger = float(data["hunger"])
	thirst = float(data["thirst"])
	fatigue = float(data["fatigue"])
	ambient_temperature_c = float(data["ambient_temperature_c"])
	has_environment_sample = bool(data["has_environment_sample"])
	clothing_protection = bool(data["clothing_protection"])
	shelter_protection = bool(data["shelter_protection"])
	heat_cooling_source = bool(data["heat_cooling_source"])
	wind_exposure = bool(data["wind_exposure"])
	rain_exposure = bool(data["rain_exposure"])
	wetness_exposure = bool(data["wetness_exposure"])
	safe_environment = bool(data["safe_environment"])
	suitable_shelter_conditions = bool(data["suitable_shelter_conditions"])
	_last_warning_stage = str(data["last_warning_stage"])
	environmental_exposure_index = float(data["environmental_exposure_index"])
	general_illness = data["general_illness"].duplicate(true)
	is_resting = bool(data["is_resting"])
	is_sleeping = bool(data["is_sleeping"])
	sleep_fatigue_at_start = float(data["sleep_fatigue_at_start"])
	sleep_elapsed_usec = int(data["sleep_elapsed_usec"])
	rest_elapsed_usec = int(data["rest_elapsed_usec"])
	hunger_damage_remainder = float(data["hunger_damage_remainder"])
	thirst_damage_remainder = float(data["thirst_damage_remainder"])
	exposure_damage_remainder = float(data["exposure_damage_remainder"])
	illness_damage_remainder = float(data["illness_damage_remainder"])
	exposure_warning_emitted = bool(data["exposure_warning_emitted"])
	_illness_exposure_events = data["illness_exposure_events"].duplicate(true)
	SimulationClock.set_sleep_rest_mode(is_resting)
	WorldSessionCoordinator.dispatch_signal(self, &"state_changed", [])
	return true


func prepare_restore(data: Variant) -> Dictionary:
	if not is_valid_snapshot(data):
		return {}
	return {"participant": "survival_state", "snapshot": data.duplicate(true)}


func commit_prepared_restore(prepared: Variant) -> bool:
	if not (prepared is Dictionary) or str(prepared.get("participant", "")) != "survival_state":
		return false
	var candidate: Variant = prepared.get("snapshot", null)
	if not is_valid_snapshot(candidate):
		return false
	return restore_snapshot(candidate)


func is_valid_snapshot(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	for key in ["hunger", "thirst", "fatigue", "environmental_exposure_index", "sleep_fatigue_at_start",
		"hunger_damage_remainder", "thirst_damage_remainder", "exposure_damage_remainder",
		"illness_damage_remainder"]:
		var value: Variant = data.get(key, null)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)) or float(value) < 0.0:
			return false
		if key.ends_with("remainder") and float(value) >= 1.0:
			return false
	if float(data["hunger"]) > 100.0 or float(data["thirst"]) > 100.0 or float(data["fatigue"]) > 100.0 or float(data["environmental_exposure_index"]) > 100.0:
		return false
	if float(data["sleep_fatigue_at_start"]) > 100.0:
		return false
	if typeof(data.get("sleep_elapsed_usec", null)) != TYPE_INT or int(data["sleep_elapsed_usec"]) < 0 or int(data["sleep_elapsed_usec"]) > 8 * HOUR_USEC:
		return false
	if typeof(data.get("rest_elapsed_usec", null)) != TYPE_INT or int(data["rest_elapsed_usec"]) < 0 or int(data["rest_elapsed_usec"]) > 2 * HOUR_USEC:
		return false
	for key in ["has_environment_sample", "clothing_protection", "shelter_protection", "heat_cooling_source", "wind_exposure", "rain_exposure", "wetness_exposure", "safe_environment", "suitable_shelter_conditions", "is_resting", "is_sleeping", "exposure_warning_emitted"]:
		if typeof(data.get(key, null)) != TYPE_BOOL:
			return false
	var temperature: Variant = data.get("ambient_temperature_c", null)
	if typeof(temperature) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(temperature)):
		return false
	if typeof(data.get("last_warning_stage", null)) != TYPE_STRING:
		return false
	if bool(data["is_sleeping"]) and not bool(data["is_resting"]):
		return false
	if not (data.get("general_illness", null) is Dictionary):
		return false
	if not (data.get("illness_exposure_events", null) is Dictionary):
		return false
	for event_id in data["illness_exposure_events"].keys():
		if String(event_id).is_empty() or typeof(data["illness_exposure_events"][event_id]) != TYPE_BOOL:
			return false
	var illness: Dictionary = data["general_illness"]
	if not illness.is_empty():
		if str(illness.get("severity", "")) not in ["mild", "serious", "critical", "recovered"]:
			return false
		if typeof(illness.get("case_id", null)) != TYPE_STRING or String(illness["case_id"]).is_empty():
			return false
		for key in ["stage_started_at_usec", "critical_started_at_usec", "recovery_remaining_usec"]:
			if typeof(illness.get(key, null)) != TYPE_INT or int(illness[key]) < 0:
				return false
		for key in ["recovery_started", "medicine_active", "contamination_active"]:
			if typeof(illness.get(key, null)) != TYPE_BOOL:
				return false
		var max_recovery_usec: int = 0
		match str(illness["severity"]):
			"mild":
				max_recovery_usec = 12 * HOUR_USEC
			"serious":
				max_recovery_usec = 24 * HOUR_USEC
			"critical":
				max_recovery_usec = 48 * HOUR_USEC
			"recovered":
				max_recovery_usec = 0
		if int(illness["recovery_remaining_usec"]) > max_recovery_usec:
			return false
		if str(illness["severity"]) == "recovered" and not bool(illness["recovery_started"]):
			return false
	return true


func reset() -> void:
	hunger = 100.0
	thirst = 100.0
	fatigue = 100.0
	environmental_exposure_index = 0.0
	ambient_temperature_c = 20.0
	has_environment_sample = false
	end_rest()
	sleep_fatigue_at_start = 100.0
	sleep_elapsed_usec = 0
	rest_elapsed_usec = 0
	hunger_damage_remainder = 0.0
	thirst_damage_remainder = 0.0
	exposure_damage_remainder = 0.0
	illness_damage_remainder = 0.0
	exposure_warning_emitted = false
	_illness_exposure_events.clear()
	general_illness.clear()
	_last_warning_stage = ""
	WorldSessionCoordinator.dispatch_signal(self, &"state_changed", [])


func _on_simulation_step(step_usec: int) -> void:
	if step_usec <= 0:
		return
	var hours: float = float(step_usec) / float(HOUR_USEC)
	hunger = maxf(0.0, hunger - hours)
	thirst = maxf(0.0, thirst - 2.0 * hours)

	if is_sleeping:
		sleep_elapsed_usec = mini(8 * HOUR_USEC, sleep_elapsed_usec + step_usec)
		var deficit: float = 100.0 - sleep_fatigue_at_start
		fatigue = minf(100.0, sleep_fatigue_at_start + deficit * float(sleep_elapsed_usec) / float(8 * HOUR_USEC))
		if sleep_elapsed_usec >= 8 * HOUR_USEC:
			end_rest()
	elif is_resting:
		rest_elapsed_usec = mini(2 * HOUR_USEC, rest_elapsed_usec + step_usec)
		fatigue = minf(100.0, fatigue + 10.0 * hours)
		if rest_elapsed_usec >= 2 * HOUR_USEC:
			end_rest()
	else:
		fatigue = maxf(0.0, fatigue - (100.0 / 24.0) * hours)

	_advance_need_damage(step_usec)
	_advance_environment(step_usec)
	_advance_illness(step_usec)
	WorldSessionCoordinator.dispatch_signal(self, &"state_changed", [])


func _advance_need_damage(step_usec: int) -> void:
	if hunger <= 0.0:
		hunger_damage_remainder += float(step_usec) / float(HOUR_USEC)
		while hunger_damage_remainder >= 1.0:
			hunger_damage_remainder -= 1.0
			HealthAuthority.apply_damage("hunger_%d" % SimulationClock.simulation_time_usec, 1.0, &"hunger")
	if thirst <= 0.0:
		thirst_damage_remainder += 2.0 * float(step_usec) / float(HOUR_USEC)
		while thirst_damage_remainder >= 1.0:
			thirst_damage_remainder -= 1.0
			HealthAuthority.apply_damage("thirst_%d_%d" % [SimulationClock.simulation_time_usec, roundi(thirst_damage_remainder * 1000.0)], 1.0, &"thirst")


func _advance_environment(step_usec: int) -> void:
	var hourly_rate: float = 0.0
	if has_environment_sample and ambient_temperature_c < 5.0 and ambient_temperature_c > 0.0:
		hourly_rate = 1.0
	elif has_environment_sample and ambient_temperature_c <= 0.0 and ambient_temperature_c >= -10.0:
		hourly_rate = 2.0
	elif has_environment_sample and ambient_temperature_c < -10.0:
		hourly_rate = 3.0
	elif has_environment_sample and ambient_temperature_c > 30.0 and ambient_temperature_c <= 35.0:
		hourly_rate = 1.0
	elif has_environment_sample and ambient_temperature_c > 35.0 and ambient_temperature_c <= 40.0:
		hourly_rate = 2.0
	elif has_environment_sample and ambient_temperature_c > 40.0:
		hourly_rate = 3.0

	if hourly_rate > 0.0:
		if clothing_protection:
			hourly_rate *= 0.7
		if shelter_protection:
			hourly_rate *= 0.5
		if heat_cooling_source:
			hourly_rate *= 0.25
		if wind_exposure:
			hourly_rate *= 1.25
		if rain_exposure:
			hourly_rate *= 1.25
		if wetness_exposure:
			hourly_rate *= 1.25
		environmental_exposure_index = minf(100.0, environmental_exposure_index + hourly_rate * float(step_usec) / float(HOUR_USEC))
	elif has_environment_sample and safe_environment:
		var recovery_rate: float = 3.0 if shelter_protection and suitable_shelter_conditions else 2.0
		environmental_exposure_index = maxf(0.0, environmental_exposure_index - recovery_rate * float(step_usec) / float(HOUR_USEC))

	if environmental_exposure_index >= 25.0 and not exposure_warning_emitted:
		exposure_warning_emitted = true
		WorldSessionCoordinator.dispatch_signal(self, &"warning_raised", [&"environment_exposure", "Environmental exposure is becoming dangerous."])
	elif environmental_exposure_index < 25.0:
		exposure_warning_emitted = false

	if environmental_exposure_index >= 90.0:
		exposure_damage_remainder += 2.0 * float(step_usec) / float(HOUR_USEC)
	elif environmental_exposure_index >= 75.0:
		exposure_damage_remainder += float(step_usec) / float(HOUR_USEC)
	var damage_event_index: int = 0
	while exposure_damage_remainder >= 1.0:
		exposure_damage_remainder -= 1.0
		HealthAuthority.apply_damage(
			"exposure_%d_%d" % [SimulationClock.simulation_time_usec, damage_event_index],
			1.0,
			&"environment"
		)
		damage_event_index += 1


func _advance_illness(step_usec: int) -> void:
	if general_illness.is_empty():
		return
	var now: int = SimulationClock.simulation_time_usec
	var severity: String = str(general_illness.get("severity", "none"))
	if severity == "recovered":
		return
	if bool(general_illness.get("recovery_started", false)):
		if not bool(general_illness.get("contamination_active", false)):
			var recovery_rate: float = 2.0 if bool(general_illness.get("medicine_active", false)) else 1.0
			var remaining: int = maxi(0, int(general_illness["recovery_remaining_usec"]) - roundi(float(step_usec) * recovery_rate))
			general_illness["recovery_remaining_usec"] = remaining
			if remaining == 0:
				general_illness["severity"] = "recovered"
				general_illness["medicine_active"] = false
				illness_damage_remainder = 0.0
		return

	var stage_elapsed: int = now - int(general_illness.get("stage_started_at_usec", now))
	if severity == "mild" and stage_elapsed >= 12 * HOUR_USEC:
		general_illness["severity"] = "serious"
		general_illness["stage_started_at_usec"] = now
	elif severity == "serious" and stage_elapsed >= 24 * HOUR_USEC:
		general_illness["severity"] = "critical"
		general_illness["stage_started_at_usec"] = now
		general_illness["critical_started_at_usec"] = now
		severity = "critical"

	severity = str(general_illness.get("severity", severity))
	if severity == "serious":
		illness_damage_remainder += float(step_usec) / float(6 * HOUR_USEC)
	elif severity == "critical":
		var critical_elapsed: int = now - int(general_illness.get("critical_started_at_usec", now))
		if critical_elapsed >= 48 * HOUR_USEC:
			illness_damage_remainder += float(step_usec) / float(HOUR_USEC)
	while illness_damage_remainder >= 1.0:
		illness_damage_remainder -= 1.0
		HealthAuthority.apply_damage("illness_%d" % SimulationClock.simulation_time_usec, 1.0, &"general_illness")


func _illness_recovery_duration_usec(severity: String) -> int:
	match severity:
		"mild":
			return 12 * HOUR_USEC
		"serious":
			return 24 * HOUR_USEC
		"critical":
			return 48 * HOUR_USEC
	return 0
