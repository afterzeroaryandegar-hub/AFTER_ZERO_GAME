extends Node
## Sole authority for player Health, idempotent damage/healing and death threshold.

signal health_changed(current: float, delta: float, source: StringName)
signal player_died

const MAX_HEALTH: float = 100.0
var current_health: float = MAX_HEALTH
var _applied_event_ids: Dictionary = {}
var _last_periodic_event_usec: Dictionary = {}


func set_health(value: float) -> void:
	if not is_finite(value):
		return
	var previous: float = current_health
	current_health = clampf(value, 0.0, MAX_HEALTH)
	if not is_equal_approx(previous, current_health):
		WorldSessionCoordinator.dispatch_signal(self, &"health_changed", [current_health, current_health - previous, &"restore"])
	if previous > 0.0 and current_health <= 0.0:
		WorldSessionCoordinator.dispatch_signal(self, &"player_died", [])


func apply_damage(event_id: String, amount: float, source: StringName = &"unknown") -> float:
	if event_id.is_empty() or not is_finite(amount) or amount <= 0.0 or _applied_event_ids.has(event_id) or current_health <= 0.0:
		return 0.0
	_applied_event_ids[event_id] = true
	var previous: float = current_health
	current_health = maxf(0.0, current_health - amount)
	var applied: float = previous - current_health
	if applied > 0.0:
		WorldSessionCoordinator.dispatch_signal(self, &"health_changed", [current_health, -applied, source])
	if current_health <= 0.0:
		WorldSessionCoordinator.dispatch_signal(self, &"player_died", [])
	return applied


func apply_periodic_damage(source_id: String, timestamp_usec: int, amount: float, source: StringName = &"periodic") -> float:
	if source_id.is_empty() or timestamp_usec < 0 or not is_finite(amount) or amount <= 0.0:
		return 0.0
	var last_timestamp: int = int(_last_periodic_event_usec.get(source_id, -1))
	if timestamp_usec <= last_timestamp or current_health <= 0.0:
		return 0.0
	_last_periodic_event_usec[source_id] = timestamp_usec
	var previous: float = current_health
	current_health = maxf(0.0, current_health - amount)
	var applied: float = previous - current_health
	if applied > 0.0:
		WorldSessionCoordinator.dispatch_signal(self, &"health_changed", [current_health, -applied, source])
	if previous > 0.0 and current_health <= 0.0:
		WorldSessionCoordinator.dispatch_signal(self, &"player_died", [])
	return applied


func apply_healing(event_id: String, amount: float, source: StringName = &"unknown") -> float:
	if event_id.is_empty() or not is_finite(amount) or amount <= 0.0 or _applied_event_ids.has(event_id) or current_health <= 0.0:
		return 0.0
	_applied_event_ids[event_id] = true
	var previous: float = current_health
	current_health = minf(MAX_HEALTH, current_health + amount)
	var applied: float = current_health - previous
	if applied > 0.0:
		WorldSessionCoordinator.dispatch_signal(self, &"health_changed", [current_health, applied, source])
	return applied


func get_total_periodic_damage_rate_per_hour() -> float:
	return SurvivalState.get_periodic_health_damage_rate_per_hour() + InjurySystem.get_total_health_damage_rate_per_hour()


func get_estimated_time_to_zero_hours() -> float:
	if current_health <= 0.0:
		return 0.0
	var rate: float = get_total_periodic_damage_rate_per_hour()
	if rate <= 0.0:
		return -1.0
	return current_health / rate


func snapshot() -> Dictionary:
	return {
		"current_health": current_health,
		"applied_event_ids": _applied_event_ids.duplicate(true),
		"last_periodic_event_usec": _last_periodic_event_usec.duplicate(true)
	}


func restore_snapshot(data: Variant) -> bool:
	if not is_valid_snapshot(data):
		return false
	current_health = float(data["current_health"])
	_applied_event_ids = data["applied_event_ids"].duplicate(true)
	_last_periodic_event_usec = data["last_periodic_event_usec"].duplicate(true)
	WorldSessionCoordinator.dispatch_signal(self, &"health_changed", [current_health, 0.0, &"restore_snapshot"])
	return true


func prepare_restore(data: Variant) -> Dictionary:
	if not is_valid_snapshot(data):
		return {}
	return {"participant": "health_authority", "snapshot": data.duplicate(true)}


func commit_prepared_restore(prepared: Variant) -> bool:
	if not (prepared is Dictionary) or str(prepared.get("participant", "")) != "health_authority":
		return false
	var candidate: Variant = prepared.get("snapshot", null)
	if not is_valid_snapshot(candidate):
		return false
	return restore_snapshot(candidate)


func is_valid_snapshot(data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var health: Variant = data.get("current_health", null)
	if typeof(health) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(health)) or float(health) < 0.0 or float(health) > MAX_HEALTH:
		return false
	for key in ["applied_event_ids", "last_periodic_event_usec"]:
		if not (data.get(key, null) is Dictionary):
			return false
	for event_id in data["applied_event_ids"].keys():
		if String(event_id).is_empty() or typeof(data["applied_event_ids"][event_id]) != TYPE_BOOL or not bool(data["applied_event_ids"][event_id]):
			return false
	for source_id in data["last_periodic_event_usec"].keys():
		var timestamp: Variant = data["last_periodic_event_usec"][source_id]
		if String(source_id).is_empty() or typeof(timestamp) != TYPE_INT or int(timestamp) < 0:
			return false
	return true


func reset() -> void:
	current_health = MAX_HEALTH
	_applied_event_ids.clear()
	_last_periodic_event_usec.clear()
	WorldSessionCoordinator.dispatch_signal(self, &"health_changed", [current_health, 0.0, &"reset"])


func restore(value: float) -> bool:
	if not is_finite(value) or value < 0.0 or value > MAX_HEALTH:
		return false
	var previous: float = current_health
	_applied_event_ids.clear()
	_last_periodic_event_usec.clear()
	current_health = value
	WorldSessionCoordinator.dispatch_signal(self, &"health_changed", [current_health, 0.0, &"restore"])
	if previous > 0.0 and current_health <= 0.0:
		WorldSessionCoordinator.dispatch_signal(self, &"player_died", [])
	return true
