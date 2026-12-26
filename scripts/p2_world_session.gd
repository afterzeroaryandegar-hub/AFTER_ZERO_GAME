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


static func create_from_macro_model(model: Dictionary, catalog_version: String = "", archetype_ids: Array = [], district_region_catalog: Dictionary = {}) -> Dictionary:
	var validation: Dictionary = P2MacroWorld.validate_model(model)
	if not validation.get("ok", false):
		return {"ok": false, "error": str(validation.get("error", "INVALID_MACRO_MODEL"))}
	var landmarks: Array = model.get("landmark_anchors", [])
	if not landmarks.is_empty() or not catalog_version.is_empty() or not archetype_ids.is_empty():
		validation = P2MacroWorld.validate_content_catalog_references(model, catalog_version, archetype_ids)
		if not validation.get("ok", false):
			return {"ok": false, "error": str(validation.get("error", "CONTENT_CATALOG_VALIDATION_FAILED"))}
	if not district_region_catalog.is_empty():
		var region_catalog_validation: Dictionary = P2DistrictSiteGenerator.validate_region_catalog(
			district_region_catalog, model, {"catalog_version": catalog_version, "archetype_ids": archetype_ids}
		)
		if not region_catalog_validation.get("ok", false):
			return region_catalog_validation
	var world_id: String = str(model.get("world_id", ""))
	if world_id.is_empty():
		return {"ok": false, "error": "WORLD_ID_REQUIRED"}
	var store := P2WorldPersistence.new(world_id, model, district_region_catalog)
	var session := P2WorldSession.new(model, store, catalog_version, archetype_ids)
	if not session.is_valid():
		return {"ok": false, "error": "WORLD_SESSION_CONSTRUCTION_FAILED"}
	return {"ok": true, "session": session}


static func restore_snapshot(raw_snapshot: String, catalog_version: String = "", archetype_ids: Array = []) -> Dictionary:
	var restored: Dictionary = P2WorldPersistence.restore_snapshot(raw_snapshot)
	if not restored.get("ok", false) or not (restored.get("store") is P2WorldPersistence):
		return {"ok": false, "error": str(restored.get("error", "INVALID_WORLD_SNAPSHOT"))}
	var store: P2WorldPersistence = restored["store"]
	var catalog_resolution: Dictionary = P2ContentCatalogRegistry.resolve_for_macro_model(
		store.macro_model, catalog_version, archetype_ids
	)
	if not catalog_resolution.get("ok", false):
		return catalog_resolution
	if not store.district_region_catalog.is_empty():
		var region_validation: Dictionary = P2DistrictSiteGenerator.validate_region_catalog(
			store.district_region_catalog, store.macro_model, catalog_resolution["catalog"]
		)
		if not region_validation.get("ok", false):
			return region_validation
	var session := P2WorldSession.new(
		store.macro_model, store,
		str(catalog_resolution["catalog_version"]),
		catalog_resolution["archetype_ids"]
	)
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


func _is_authoritative_clock_dispatching_step() -> bool:
	var main_loop: MainLoop = Engine.get_main_loop()
	if not (main_loop is SceneTree):
		return false
	var scene_tree: SceneTree = main_loop as SceneTree
	var clock: Node = scene_tree.root.get_node_or_null("SimulationClock")
	return clock != null and clock.has_method("is_dispatching_step") and bool(clock.call("is_dispatching_step"))


func reconcile_distant_region_default(domain_namespace: String, region_id: String, target_time_usec: int) -> Dictionary:
	if not _is_authoritative_clock_dispatching_step():
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_FIXED_STEP"}
	if distant_simulation == null:
		return {"ok": false, "error": "DISTANT_SIMULATION_NOT_INITIALIZED"}
	return distant_simulation.reconcile_region_default(domain_namespace, region_id, target_time_usec)


func reconcile_distant_region(domain_namespace: String, region_id: String, target_time_usec: int, max_steps: int) -> Dictionary:
	if not _is_authoritative_clock_dispatching_step():
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_FIXED_STEP"}
	if distant_simulation == null:
		return {"ok": false, "error": "DISTANT_SIMULATION_NOT_INITIALIZED"}
	return distant_simulation.reconcile_region(domain_namespace, region_id, target_time_usec, max_steps)


func process_distant_events_default(simulation_time_usec: int) -> Dictionary:
	if not _is_authoritative_clock_dispatching_step():
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_FIXED_STEP"}
	if distant_simulation == null:
		return {"ok": false, "error": "DISTANT_SIMULATION_NOT_INITIALIZED"}
	return distant_simulation.process_due_events_default(simulation_time_usec)


func process_distant_events(simulation_time_usec: int, max_events: int) -> Dictionary:
	if not _is_authoritative_clock_dispatching_step():
		return {"ok": false, "error": "DISTANT_SIMULATION_REQUIRES_FIXED_STEP"}
	if distant_simulation == null:
		return {"ok": false, "error": "DISTANT_SIMULATION_NOT_INITIALIZED"}
	return distant_simulation.process_due_events(simulation_time_usec, max_events)


func compose_district_content() -> Dictionary:
	if not is_valid() or persistence.district_region_catalog.is_empty():
		return {"ok": false, "error": "DISTRICT_REGION_CATALOG_UNAVAILABLE"}
	var resolved: Dictionary = P2ContentCatalogRegistry.resolve(resolved_catalog_version)
	if not resolved.get("ok", false):
		return resolved
	var region_catalog: Dictionary = persistence.district_region_catalog
	var site_generation: Dictionary = P2DistrictSiteGenerator.generate(
		macro_model, resolved["catalog"], region_catalog["regions"],
		float(region_catalog["frontage_spacing"]), float(region_catalog["road_half_width"]),
		float(region_catalog["setback"]), int(region_catalog["max_candidate_sites"]),
		float(region_catalog.get("parcel_frontage_width", 0.0)), float(region_catalog.get("parcel_depth", 0.0)),
		float(region_catalog.get("local_street_spacing", 0.0)), float(region_catalog.get("local_street_length", 0.0)),
		float(region_catalog.get("local_road_width", 0.0)), int(region_catalog.get("max_local_street_segments", 0)),
		str(region_catalog.get("catalog_version", "")), str(region_catalog.get("canonical_catalog_hash", ""))
	)
	if site_generation.has("error"):
		return site_generation
	var composition: Dictionary = P2DistrictWorldComposer.compose_candidate_sites(
		macro_model, resolved["catalog"], site_generation, region_catalog["regions"]
	)
	if composition.has("error"):
		return composition
	return {"ok": true, "site_generation": site_generation, "world_composition": composition}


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
	if not persistence.district_region_catalog.is_empty():
		var resolved: Dictionary = P2ContentCatalogRegistry.resolve(resolved_catalog_version)
		if not resolved.get("ok", false) or not P2WorldPersistence._validate_region_catalog_envelope(persistence.district_region_catalog, macro_model):
			return false
	if distant_simulation.world_store != persistence:
		return false
	return str(persistence.macro_model.get("canonical_model_hash", "")) == str(macro_model.get("canonical_model_hash", ""))


func snapshot() -> String:
	return persistence.snapshot() if is_valid() else ""
