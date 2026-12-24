class_name P2WorldSession
extends RefCounted
## Owns one validated macro world and its authoritative persistence store.

var world_id: String = ""
var macro_model: Dictionary = {}
var persistence: P2WorldPersistence = null
var distant_simulation: P2DistantSimulationCoordinator = null
var resolved_catalog_version: String = ""
var resolved_archetype_ids: Array = []


func _init(
	model: Dictionary = {},
	store: P2WorldPersistence = null,
	catalog_version: String = "",
	archetype_ids: Array = []
) -> void:
	macro_model = model.duplicate(true)
	world_id = str(macro_model.get("world_id", ""))
	persistence = store
	distant_simulation = P2DistantSimulationCoordinator.new(store) if store != null else null
	resolved_catalog_version = catalog_version
	resolved_archetype_ids = archetype_ids.duplicate()


static func create_from_macro_model(model: Dictionary, catalog_version: String = "", archetype_ids: Array = []) -> Dictionary:
	var validation: Dictionary = P2MacroWorld.validate_model(model)
	if not validation.get("ok", false):
		return {"ok": false, "error": str(validation.get("error", "INVALID_MACRO_MODEL"))}
	var landmarks: Array = model.get("landmark_anchors", [])
	if not landmarks.is_empty() or not catalog_version.is_empty() or not archetype_ids.is_empty():
		validation = P2MacroWorld.validate_content_catalog_references(model, catalog_version, archetype_ids)
		if not validation.get("ok", false):
			return {"ok": false, "error": str(validation.get("error", "CONTENT_CATALOG_VALIDATION_FAILED"))}
	var world_id: String = str(model.get("world_id", ""))
	if world_id.is_empty():
		return {"ok": false, "error": "WORLD_ID_REQUIRED"}
	var store := P2WorldPersistence.new(world_id, model)
	var session := P2WorldSession.new(model, store, catalog_version, archetype_ids)
	if not session.is_valid():
		return {"ok": false, "error": "WORLD_SESSION_CONSTRUCTION_FAILED"}
	return {"ok": true, "session": session}


static func restore_snapshot(raw_snapshot: String, catalog_version: String = "", archetype_ids: Array = []) -> Dictionary:
	var restored: Dictionary = P2WorldPersistence.restore_snapshot(raw_snapshot)
	if not restored.get("ok", false) or not (restored.get("store") is P2WorldPersistence):
		return {"ok": false, "error": str(restored.get("error", "INVALID_WORLD_SNAPSHOT"))}
	var store: P2WorldPersistence = restored["store"]
	var landmarks: Array = store.macro_model.get("landmark_anchors", [])
	if not landmarks.is_empty() or not catalog_version.is_empty() or not archetype_ids.is_empty():
		var catalog_validation: Dictionary = P2MacroWorld.validate_content_catalog_references(
			store.macro_model, catalog_version, archetype_ids
		)
		if not catalog_validation.get("ok", false):
			return catalog_validation
	var session := P2WorldSession.new(store.macro_model, store, catalog_version, archetype_ids)
	if not session.is_valid():
		return {"ok": false, "error": "RESTORED_WORLD_SESSION_INVALID"}
	return {"ok": true, "session": session}



func register_distant_adapter(consumer_id: String, handler: Callable) -> bool:
	return distant_simulation != null and distant_simulation.register_adapter(consumer_id, handler)


func unregister_distant_adapter(consumer_id: String) -> bool:
	return distant_simulation != null and distant_simulation.unregister_adapter(consumer_id)


func register_distant_catch_up_adapter(domain_namespace: String, handler: Callable) -> bool:
	return distant_simulation != null and distant_simulation.register_catch_up_adapter(domain_namespace, handler)


func unregister_distant_catch_up_adapter(domain_namespace: String) -> bool:
	return distant_simulation != null and distant_simulation.unregister_catch_up_adapter(domain_namespace)


func reconcile_distant_region(domain_namespace: String, region_id: String, target_time_usec: int, max_steps: int) -> Dictionary:
	if distant_simulation == null:
		return {"ok": false, "error": "DISTANT_SIMULATION_NOT_INITIALIZED"}
	return distant_simulation.reconcile_region(domain_namespace, region_id, target_time_usec, max_steps)


func process_distant_events(simulation_time_usec: int, max_events: int) -> Dictionary:
	if distant_simulation == null:
		return {"ok": false, "error": "DISTANT_SIMULATION_NOT_INITIALIZED"}
	return distant_simulation.process_due_events(simulation_time_usec, max_events)


func is_valid() -> bool:
	if world_id.is_empty() or persistence == null or distant_simulation == null:
		return false
	if str(macro_model.get("world_id", "")) != world_id or persistence.world_id != world_id:
		return false
	if not P2MacroWorld.validate_model(macro_model).get("ok", false):
		return false
	var landmarks: Array = macro_model.get("landmark_anchors", [])
	if not landmarks.is_empty():
		if not P2MacroWorld.validate_content_catalog_references(
			macro_model, resolved_catalog_version, resolved_archetype_ids
		).get("ok", false):
			return false
	if distant_simulation.world_store != persistence:
		return false
	return str(persistence.macro_model.get("canonical_model_hash", "")) == str(macro_model.get("canonical_model_hash", ""))


func snapshot() -> String:
	return persistence.snapshot() if is_valid() else ""
