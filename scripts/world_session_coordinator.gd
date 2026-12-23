extends Node
## Owns the active-session barrier and restore generation for world/session transitions.

enum Lifecycle { ACTIVE, QUIESCING, READING, NORMALIZING, VALIDATING, PREPARING, COMMITTING, RESTORE_FAILED, NO_ACTIVE_WORLD }

var lifecycle: Lifecycle = Lifecycle.ACTIVE
var restore_generation_id: int = 0
var _clock_was_enabled: bool = true
var _deferred_notifications: Array[Dictionary] = []
var _active_world_persistence: P2WorldPersistence = null


func set_active_world_persistence(store: P2WorldPersistence) -> bool:
	if lifecycle != Lifecycle.ACTIVE or store == null or store.world_id.is_empty():
		return false
	var macro_validation: Dictionary = P2MacroWorld.validate_model(store.macro_model)
	if not macro_validation.get("ok", false) or str(store.macro_model.get("world_id", "")) != store.world_id:
		return false
	_active_world_persistence = store
	return true


func clear_active_world_persistence() -> bool:
	if lifecycle != Lifecycle.ACTIVE:
		return false
	_active_world_persistence = null
	return true


func capture_world_persistence_snapshot() -> Dictionary:
	if lifecycle != Lifecycle.QUIESCING:
		return {"ok": false, "error": "WORLD_SNAPSHOT_REQUIRES_QUIESCENCE"}
	if _active_world_persistence == null:
		return {"ok": true, "present": false, "snapshot": ""}
	var raw_snapshot: String = _active_world_persistence.snapshot()
	if raw_snapshot.is_empty():
		return {"ok": false, "error": "WORLD_SNAPSHOT_NOT_COMMIT_READY"}
	return {"ok": true, "present": true, "snapshot": raw_snapshot}


func prepare_world_persistence_restore(raw_snapshot: String) -> Dictionary:
	if lifecycle != Lifecycle.PREPARING:
		return {"ok": false, "error": "WORLD_RESTORE_REQUIRES_PREPARING"}
	if raw_snapshot.is_empty():
		# A P1-only legacy save must never silently erase an already active P2 world.
		if _active_world_persistence != null:
			return {"ok": false, "error": "SAVE_MISSING_ACTIVE_WORLD_SNAPSHOT"}
		return {
			"ok": true,
			"present": false,
			"candidate_store": null,
			"previous_store": _active_world_persistence
		}
	var restored: Dictionary = P2WorldPersistence.restore_snapshot(raw_snapshot)
	if not restored.get("ok", false) or not (restored.get("store") is P2WorldPersistence):
		return {"ok": false, "error": str(restored.get("error", "INVALID_WORLD_SNAPSHOT"))}
	return {
		"ok": true,
		"present": true,
		"candidate_store": restored["store"],
		"previous_store": _active_world_persistence
	}


func commit_world_persistence_restore(prepared: Dictionary) -> bool:
	if lifecycle != Lifecycle.COMMITTING or not prepared.get("ok", false):
		return false
	if bool(prepared.get("present", false)):
		if not (prepared.get("candidate_store") is P2WorldPersistence):
			return false
		_active_world_persistence = prepared["candidate_store"]
	else:
		_active_world_persistence = null
	return true


func capture_world_persistence_checkpoint() -> Dictionary:
	if lifecycle != Lifecycle.PREPARING:
		return {}
	return {"active_store": _active_world_persistence}


func restore_world_persistence_checkpoint(checkpoint: Dictionary) -> bool:
	if lifecycle != Lifecycle.COMMITTING or not checkpoint.has("active_store"):
		return false
	var prior: Variant = checkpoint["active_store"]
	if prior != null and not (prior is P2WorldPersistence):
		return false
	_active_world_persistence = prior
	return true


func is_active() -> bool:
	return lifecycle == Lifecycle.ACTIVE


func dispatch_signal(source: Object, signal_name: StringName, args: Array = []) -> void:
	if not is_instance_valid(source):
		return
	if lifecycle == Lifecycle.ACTIVE:
		Callable(source, "emit_signal").callv([signal_name] + args)
		return
	_deferred_notifications.append({"source": source, "signal_name": signal_name, "args": args.duplicate(true)})


func _flush_notifications() -> void:
	var pending: Array[Dictionary] = _deferred_notifications
	_deferred_notifications = []
	for notification in pending:
		var source: Object = notification.get("source")
		if is_instance_valid(source):
			Callable(source, "emit_signal").callv([notification["signal_name"]] + notification["args"])


func _discard_notifications() -> void:
	_deferred_notifications.clear()


func discard_pending_notifications() -> void:
	_discard_notifications()


func begin_snapshot() -> bool:
	if lifecycle != Lifecycle.ACTIVE or SimulationClock.is_dispatching_step():
		return false
	_clock_was_enabled = SimulationClock.simulation_enabled
	lifecycle = Lifecycle.QUIESCING
	SimulationClock.set_simulation_enabled(false)
	return true


func end_snapshot() -> void:
	if lifecycle != Lifecycle.QUIESCING:
		return
	lifecycle = Lifecycle.ACTIVE
	SimulationClock.set_simulation_enabled(_clock_was_enabled)
	_flush_notifications()


func begin_restore() -> int:
	if lifecycle != Lifecycle.ACTIVE:
		return -1
	restore_generation_id += 1
	_clock_was_enabled = SimulationClock.simulation_enabled
	lifecycle = Lifecycle.QUIESCING
	SimulationClock.set_simulation_enabled(false)
	lifecycle = Lifecycle.READING
	return restore_generation_id


func advance_restore(generation: int, next_stage: Lifecycle) -> bool:
	if generation != restore_generation_id or lifecycle == Lifecycle.ACTIVE:
		return false
	var allowed := {
		Lifecycle.READING: Lifecycle.NORMALIZING,
		Lifecycle.NORMALIZING: Lifecycle.VALIDATING,
		Lifecycle.VALIDATING: Lifecycle.PREPARING,
		Lifecycle.PREPARING: Lifecycle.COMMITTING
	}
	if allowed.get(lifecycle, -1) != next_stage:
		return false
	lifecycle = next_stage
	return true


func complete_restore(generation: int) -> bool:
	if generation != restore_generation_id or lifecycle != Lifecycle.COMMITTING:
		return false
	lifecycle = Lifecycle.ACTIVE
	SimulationClock.set_simulation_enabled(_clock_was_enabled)
	_flush_notifications()
	return true


func abort_restore(generation: int) -> bool:
	if generation != restore_generation_id or lifecycle == Lifecycle.ACTIVE:
		return false
	var commit_started: bool = lifecycle == Lifecycle.COMMITTING
	lifecycle = Lifecycle.RESTORE_FAILED
	if commit_started:
		# A partially committed candidate must never resume as an active world.
		lifecycle = Lifecycle.NO_ACTIVE_WORLD
		SimulationClock.set_simulation_enabled(false)
	else:
		lifecycle = Lifecycle.ACTIVE
		SimulationClock.set_simulation_enabled(_clock_was_enabled)
		_flush_notifications()
	return true


func complete_rollback(generation: int, rollback_succeeded: bool, restored_clock_enabled: bool) -> bool:
	if generation != restore_generation_id or lifecycle != Lifecycle.COMMITTING:
		return false
	if not rollback_succeeded:
		lifecycle = Lifecycle.NO_ACTIVE_WORLD
		SimulationClock.set_simulation_enabled(false)
		_discard_notifications()
		return false
	lifecycle = Lifecycle.ACTIVE
	SimulationClock.set_simulation_enabled(restored_clock_enabled)
	_flush_notifications()
	return true


func invalidate_pending_restore() -> void:
	restore_generation_id += 1
	if lifecycle != Lifecycle.ACTIVE:
		lifecycle = Lifecycle.ACTIVE
		SimulationClock.set_simulation_enabled(_clock_was_enabled)
		_flush_notifications()
