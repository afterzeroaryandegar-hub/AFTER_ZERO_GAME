extends Node
## Owns the active-session barrier and restore generation for world/session transitions.

enum Lifecycle { ACTIVE, QUIESCING, READING, NORMALIZING, VALIDATING, PREPARING, COMMITTING, RESTORE_FAILED, NO_ACTIVE_WORLD }

var _lifecycle: Lifecycle = Lifecycle.ACTIVE
var lifecycle: Lifecycle:
	get:
		return _lifecycle
var restore_generation_id: int = 0
var _clock_was_enabled: bool = true
var _deferred_notifications: Array[Dictionary] = []
var _active_world_session: P2WorldSession = null
var _world_runtime_ready: bool = true


func set_active_world_session(session: P2WorldSession) -> bool:
	if _lifecycle != Lifecycle.ACTIVE or session == null or not session.is_valid():
		return false
	if _active_world_session != null and _active_world_session != session:
		return false
	_active_world_session = session
	_world_runtime_ready = false
	return true


func create_and_attach_world_session(macro_model: Dictionary, catalog_version: String = "", archetype_ids: Array = [], district_region_catalog: Dictionary = {}) -> Dictionary:
	if _lifecycle != Lifecycle.ACTIVE:
		return {"ok": false, "error": "WORLD_SESSION_ATTACH_REQUIRES_ACTIVE"}
	if _active_world_session != null and _active_world_session.is_valid():
		return {"ok": false, "error": "WORLD_SESSION_ALREADY_ACTIVE"}
	var created: Dictionary = P2WorldSession.create_from_macro_model(macro_model, catalog_version, archetype_ids, district_region_catalog)
	if not created.get("ok", false):
		return created
	var session: P2WorldSession = created["session"]
	if not set_active_world_session(session):
		return {"ok": false, "error": "WORLD_SESSION_ATTACH_FAILED"}
	return {"ok": true, "session": session}




func create_and_attach_from_authored_catalog(
	world_id: String,
	seed_hex: String,
	generator_version: String,
	authored_catalog: Dictionary,
	content_catalog: Dictionary
) -> Dictionary:
	if _lifecycle != Lifecycle.ACTIVE:
		return {"ok": false, "error": "WORLD_SESSION_ATTACH_REQUIRES_ACTIVE"}
	var catalog_version: String = str(authored_catalog.get("catalog_version", ""))
	var catalog_hash: String = str(authored_catalog.get("canonical_catalog_hash", ""))
	var content_version: String = str(content_catalog.get("catalog_version", ""))
	var archetype_ids: Variant = content_catalog.get("archetype_ids", null)
	if catalog_version.is_empty() or catalog_hash.length() != 64 or content_version.is_empty():
		return {"ok": false, "error": "INVALID_AUTHORED_CATALOG_ENVELOPE"}
	if not (authored_catalog.get("anchors", null) is Array) or not (authored_catalog.get("constraints", null) is Array) or not (authored_catalog.get("landmarks", null) is Array) or not (archetype_ids is Array):
		return {"ok": false, "error": "INVALID_AUTHORED_CATALOG_COLLECTIONS"}
	var model: Dictionary = P2MacroWorld.generate(
		world_id, seed_hex, generator_version, content_version, catalog_version,
		authored_catalog["anchors"], authored_catalog["constraints"], catalog_hash,
		authored_catalog["landmarks"]
	)
	# Successful macro generation returns the validated model directly; failures use an error envelope.
	if not model.has("canonical_model_hash"):
		return {"ok": false, "error": str(model.get("error", "MACRO_GENERATION_FAILED")), "refs": model.get("refs", [])}
	var model_validation: Dictionary = P2MacroWorld.validate_model(model)
	if not model_validation.get("ok", false):
		return model_validation
	var resolution: Dictionary = P2MacroWorld.validate_content_catalog_references(model, content_version, archetype_ids)
	if not resolution.get("ok", false):
		return resolution
	var region_catalog: Dictionary = authored_catalog.get("district_region_catalog", {})
	var attached: Dictionary = create_and_attach_world_session(model, content_version, archetype_ids, region_catalog)
	if not attached.get("ok", false):
		return attached
	attached["macro_model"] = model
	return attached


func process_distant_world_events_default() -> Dictionary:
	return process_distant_world_events_for_current_step(P2DistantSimulationPolicy.MAX_EVENTS_PER_PASS)


func reconcile_distant_world_region_default(domain_namespace: String, region_id: String) -> Dictionary:
	return reconcile_distant_world_region_for_current_step(
		domain_namespace, region_id, P2DistantSimulationPolicy.MAX_CATCH_UP_STEPS_PER_PASS
	)


func process_distant_world_events(simulation_time_usec: int, max_events: int) -> Dictionary:
	if _lifecycle != Lifecycle.ACTIVE:
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_ACTIVE_WORLD"}
	if not SimulationClock.is_dispatching_step():
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_FIXED_STEP"}
	if _active_world_session == null or not _active_world_session.is_valid():
		return {"ok": false, "error": "NO_ACTIVE_WORLD_SESSION"}
	return _active_world_session.process_distant_events(simulation_time_usec, max_events)



func process_distant_world_events_for_current_step(max_events: int) -> Dictionary:
	if not SimulationClock.is_dispatching_step():
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_FIXED_STEP"}
	return process_distant_world_events(SimulationClock.simulation_time_usec, max_events)


func reconcile_distant_world_region(domain_namespace: String, region_id: String, target_time_usec: int, max_steps: int) -> Dictionary:
	if _lifecycle != Lifecycle.ACTIVE:
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_ACTIVE_WORLD"}
	if not SimulationClock.is_dispatching_step():
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_FIXED_STEP"}
	if _active_world_session == null or not _active_world_session.is_valid():
		return {"ok": false, "error": "NO_ACTIVE_WORLD_SESSION"}
	return _active_world_session.reconcile_distant_region(domain_namespace, region_id, target_time_usec, max_steps)


func reconcile_distant_world_region_for_current_step(domain_namespace: String, region_id: String, max_steps: int) -> Dictionary:
	if not SimulationClock.is_dispatching_step():
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_FIXED_STEP"}
	return reconcile_distant_world_region(domain_namespace, region_id, SimulationClock.simulation_time_usec, max_steps)


func get_active_world_session() -> P2WorldSession:
	return _active_world_session


func clear_active_world_session() -> bool:
	if _lifecycle != Lifecycle.ACTIVE:
		return false
	_active_world_session = null
	_world_runtime_ready = true
	return true


func capture_world_persistence_snapshot() -> Dictionary:
	if _lifecycle != Lifecycle.QUIESCING:
		return {"ok": false, "error": "WORLD_SNAPSHOT_REQUIRES_QUIESCENCE"}
	if _active_world_session == null:
		return {"ok": true, "present": false, "snapshot": ""}
	var raw_snapshot: String = _active_world_session.snapshot()
	if raw_snapshot.is_empty():
		return {"ok": false, "error": "WORLD_SNAPSHOT_NOT_COMMIT_READY"}
	return {"ok": true, "present": true, "snapshot": raw_snapshot}


func prepare_world_persistence_restore(raw_snapshot: String, catalog_version: String = "", archetype_ids: Array = []) -> Dictionary:
	if _lifecycle != Lifecycle.PREPARING:
		return {"ok": false, "error": "WORLD_RESTORE_REQUIRES_PREPARING"}
	if raw_snapshot.is_empty():
		# A P1-only legacy save must never silently erase an already active P2 world.
		if _active_world_session != null:
			return {"ok": false, "error": "SAVE_MISSING_ACTIVE_WORLD_SNAPSHOT"}
		return {
			"ok": true,
			"present": false,
			"candidate_session": null,
			"previous_session": _active_world_session
		}
	var restored: Dictionary = P2WorldSession.restore_snapshot(raw_snapshot, catalog_version, archetype_ids)
	if not restored.get("ok", false) or not (restored.get("session") is P2WorldSession):
		return {"ok": false, "error": str(restored.get("error", "INVALID_WORLD_SNAPSHOT"))}
	return {
		"ok": true,
		"present": true,
		"candidate_session": restored["session"],
		"previous_session": _active_world_session
	}


func commit_world_persistence_restore(prepared: Dictionary) -> bool:
	if _lifecycle != Lifecycle.COMMITTING or not prepared.get("ok", false):
		return false
	if bool(prepared.get("present", false)):
		if not (prepared.get("candidate_session") is P2WorldSession) or not prepared["candidate_session"].is_valid():
			return false
		_active_world_session = prepared["candidate_session"]
		_world_runtime_ready = false
	else:
		_active_world_session = null
		_world_runtime_ready = true
	return true


func capture_world_persistence_checkpoint() -> Dictionary:
	if _lifecycle != Lifecycle.PREPARING:
		return {}
	return {"active_session": _active_world_session, "runtime_ready": _world_runtime_ready}


func restore_world_persistence_checkpoint(checkpoint: Dictionary) -> bool:
	if _lifecycle != Lifecycle.COMMITTING or not checkpoint.has("active_session") or typeof(checkpoint.get("runtime_ready", null)) != TYPE_BOOL:
		return false
	var prior: Variant = checkpoint["active_session"]
	if prior != null and (not (prior is P2WorldSession) or not prior.is_valid()):
		return false
	_active_world_session = prior
	_world_runtime_ready = bool(checkpoint["runtime_ready"])
	return true


func is_active() -> bool:
	return _lifecycle == Lifecycle.ACTIVE


func set_world_runtime_ready(ready: bool) -> bool:
	if _lifecycle != Lifecycle.ACTIVE:
		return false
	_world_runtime_ready = ready
	return true


func is_world_runtime_ready() -> bool:
	return _world_runtime_ready


func dispatch_signal(source: Object, signal_name: StringName, args: Array = []) -> void:
	if not is_instance_valid(source):
		return
	if _lifecycle == Lifecycle.ACTIVE:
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
	if _lifecycle != Lifecycle.ACTIVE or SimulationClock.is_dispatching_step():
		return false
	_clock_was_enabled = SimulationClock.simulation_enabled
	_lifecycle = Lifecycle.QUIESCING
	SimulationClock.set_simulation_enabled(false)
	return true


func end_snapshot() -> void:
	if _lifecycle != Lifecycle.QUIESCING:
		return
	_lifecycle = Lifecycle.ACTIVE
	SimulationClock.set_simulation_enabled(_clock_was_enabled)
	_flush_notifications()


func begin_restore() -> int:
	if _lifecycle != Lifecycle.ACTIVE:
		return -1
	restore_generation_id += 1
	_clock_was_enabled = SimulationClock.simulation_enabled
	_lifecycle = Lifecycle.QUIESCING
	SimulationClock.set_simulation_enabled(false)
	_lifecycle = Lifecycle.READING
	return restore_generation_id


func advance_restore(generation: int, next_stage: Lifecycle) -> bool:
	if generation != restore_generation_id or _lifecycle == Lifecycle.ACTIVE:
		return false
	var allowed := {
		Lifecycle.READING: Lifecycle.NORMALIZING,
		Lifecycle.NORMALIZING: Lifecycle.VALIDATING,
		Lifecycle.VALIDATING: Lifecycle.PREPARING,
		Lifecycle.PREPARING: Lifecycle.COMMITTING
	}
	if allowed.get(_lifecycle, -1) != next_stage:
		return false
	_lifecycle = next_stage
	return true


func complete_restore(generation: int) -> bool:
	if generation != restore_generation_id or _lifecycle != Lifecycle.COMMITTING:
		return false
	_lifecycle = Lifecycle.ACTIVE
	SimulationClock.set_simulation_enabled(_clock_was_enabled)
	_flush_notifications()
	return true


func abort_restore(generation: int) -> bool:
	if generation != restore_generation_id or _lifecycle == Lifecycle.ACTIVE:
		return false
	var commit_started: bool = _lifecycle == Lifecycle.COMMITTING
	_lifecycle = Lifecycle.RESTORE_FAILED
	if commit_started:
		# A partially committed candidate must never resume as an active world.
		_lifecycle = Lifecycle.NO_ACTIVE_WORLD
		SimulationClock.set_simulation_enabled(false)
	else:
		_lifecycle = Lifecycle.ACTIVE
		SimulationClock.set_simulation_enabled(_clock_was_enabled)
		_flush_notifications()
	return true


func complete_rollback(generation: int, rollback_succeeded: bool, restored_clock_enabled: bool) -> bool:
	if generation != restore_generation_id or _lifecycle != Lifecycle.COMMITTING:
		return false
	if not rollback_succeeded:
		_lifecycle = Lifecycle.NO_ACTIVE_WORLD
		SimulationClock.set_simulation_enabled(false)
		_discard_notifications()
		return false
	_lifecycle = Lifecycle.ACTIVE
	SimulationClock.set_simulation_enabled(restored_clock_enabled)
	_flush_notifications()
	return true


func invalidate_pending_restore() -> void:
	restore_generation_id += 1
	if _lifecycle != Lifecycle.ACTIVE:
		_lifecycle = Lifecycle.ACTIVE
		SimulationClock.set_simulation_enabled(_clock_was_enabled)
		_flush_notifications()
