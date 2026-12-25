class_name P2ChunkSceneRuntime
extends RefCounted
## Main-thread bridge joining persisted chunk data, lifecycle tokens and explicit scene materialization.

var world_store: P2WorldPersistence
var scene_parent: Node3D
var road_width: float
var road_thickness: float
var archetype_scenes: Dictionary
var lifecycle := P2ChunkLifecycleCoordinator.new()
var active_nodes: Dictionary = {}
var active_district_content: Dictionary = {}
var validated_district_content_hash: String = ""
var validated_local_street_hash: String = ""


func _init(
	store: P2WorldPersistence,
	parent: Node3D,
	initial_road_width: float,
	initial_road_thickness: float,
	initial_archetype_scenes: Dictionary = {}
) -> void:
	world_store = store
	scene_parent = parent
	road_width = initial_road_width
	road_thickness = initial_road_thickness
	archetype_scenes = initial_archetype_scenes.duplicate()


func activate_chunk(key: Dictionary, chunk_width: float, chunk_depth: float, district_compositions: Array = [], local_street_generation: Dictionary = {}, district_content: Dictionary = {}) -> Dictionary:
	if world_store == null or not is_instance_valid(scene_parent) or not scene_parent.is_inside_tree():
		return _failure("CHUNK_SCENE_RUNTIME_NOT_READY")
	if not is_finite(road_width) or not is_finite(road_thickness) or road_width <= 0.0 or road_thickness <= 0.0:
		return _failure("INVALID_ROAD_MATERIALIZATION_DIMENSIONS")
	if not district_content.is_empty():
		var content_catalog_ids: Array = archetype_scenes.keys()
		content_catalog_ids.sort()
		var content_catalog := {
			"catalog_version": str(world_store.macro_model.get("content_catalog_version", "")),
			"archetype_ids": content_catalog_ids
		}
		var world_composition: Dictionary = district_content.get("world_composition", {})
		var site_generation: Dictionary = district_content.get("site_generation", {})
		var content_hash: String = "%s:%s" % [
			str(world_composition.get("world_composition_hash", "")),
			str(site_generation.get("site_generation_hash", ""))
		]
		if content_hash != validated_district_content_hash:
			var content_validation: Dictionary = P2DistrictWorldComposer.validate_candidate_world_composition(
				district_content, world_store.macro_model, content_catalog,
				world_store.district_region_catalog.get("regions", [])
			)
			if not content_validation.get("ok", false):
				return _failure("DISTRICT_CONTENT_VALIDATION_FAILED", [str(content_validation.get("error", ""))])
			validated_district_content_hash = content_hash
		district_compositions = world_composition.get("district_compositions", [])
		local_street_generation = site_generation.get("local_street_generation", {})
		active_district_content = district_content.duplicate(true)
	var token: int = lifecycle.request_load(key)
	if token < 0:
		return _failure("CHUNK_LOAD_REQUEST_REJECTED")
	var identity: String = _key_string(key)
	if not lifecycle.transition(key, token, "GENERATING_DATA"):
		return _abort_activation(key, token, identity, "CHUNK_GENERATION_TRANSITION_FAILED")
	var effective: Dictionary = world_store.load_chunk(key, chunk_width, chunk_depth)
	if effective.has("error"):
		return _abort_activation(key, token, identity, str(effective.get("error", "CHUNK_DATA_GENERATION_FAILED")))
	if not lifecycle.transition(key, token, "VALIDATING_DATA"):
		return _abort_activation(key, token, identity, "CHUNK_VALIDATION_TRANSITION_FAILED")
	var descriptor: Dictionary = world_store.chunk_descriptors.get(identity, {})
	var validation: Dictionary = P2ChunkWorld.validate_chunk_descriptor(descriptor)
	if not validation.get("ok", false):
		return _abort_activation(key, token, identity, str(validation.get("error", "INVALID_CHUNK_DESCRIPTOR")))
	if not lifecycle.transition(key, token, "INSTANTIATING"):
		return _abort_activation(key, token, identity, "CHUNK_INSTANTIATION_TRANSITION_FAILED")
	if not local_street_generation.is_empty():
		var local_hash: String = str(local_street_generation.get("local_street_generation_hash", ""))
		if local_hash != validated_local_street_hash:
			var local_validation: Dictionary = P2DistrictLocalStreetGenerator.validate_generation(
				local_street_generation, world_store.macro_model,
				world_store.district_region_catalog.get("regions", [])
			)
			if not local_validation.get("ok", false):
				return _abort_activation(key, token, identity, str(local_validation.get("error", "INVALID_LOCAL_STREET_GENERATION")))
			validated_local_street_hash = local_hash
	var materialized: Dictionary = P2ChunkMaterializer.materialize(
		descriptor, road_width, road_thickness, archetype_scenes, district_compositions, local_street_generation,
		world_store.district_region_catalog.get("regions", [])
	)
	if not materialized.get("ok", false):
		return _abort_activation(key, token, identity, str(materialized.get("error", "CHUNK_MATERIALIZATION_FAILED")))
	if not lifecycle.transition(key, token, "APPLYING_PERSISTENT_DELTA"):
		materialized["node"].free()
		return _abort_activation(key, token, identity, "CHUNK_DELTA_TRANSITION_FAILED")
	var chunk_root: Node3D = materialized["node"]
	chunk_root.set_meta("persistent_delta_revision", int(effective.get("revision", 0)))
	chunk_root.set_meta("persistent_mutations_by_id", effective.get("mutations_by_id", {}).duplicate(true))
	chunk_root.set_meta("persistent_entities_by_id", effective.get("chunk_entities_by_id", {}).duplicate(true))
	chunk_root.set_meta("persistent_tombstones", effective.get("tombstones", []).duplicate())
	scene_parent.add_child(chunk_root)
	if not lifecycle.transition(key, token, "ACTIVE"):
		scene_parent.remove_child(chunk_root)
		chunk_root.free()
		return _abort_activation(key, token, identity, "CHUNK_ACTIVATION_TRANSITION_FAILED")
	active_nodes[identity] = {"token": token, "node": chunk_root, "chunk_key": key.duplicate(true)}
	return {"ok": true, "token": token, "node": chunk_root, "descriptor_hash": descriptor["descriptor_hash"]}


func release_chunk(key: Dictionary, token: int) -> Dictionary:
	if key.size() != 2 or typeof(key.get("x", null)) != TYPE_INT or typeof(key.get("z", null)) != TYPE_INT:
		return _failure("INVALID_CHUNK_KEY")
	var identity: String = _key_string(key)
	if not active_nodes.has(identity) or int(active_nodes[identity]["token"]) != token:
		return _failure("CHUNK_SCENE_TOKEN_MISMATCH")
	if not world_store.loaded_chunks.has(identity):
		return _failure("CHUNK_NOT_ACTIVE_IN_PERSISTENCE")
	if world_store.dirty_chunks.has(identity):
		return _failure("CHUNK_HAS_UNCOMMITTED_MUTATIONS")
	var captured_delta: Dictionary = world_store.capture_chunk_delta(key)
	if not captured_delta.get("ok", false):
		return _failure(str(captured_delta.get("error", "CHUNK_DELTA_CAPTURE_FAILED")))
	if not lifecycle.request_unload(key, token):
		return _failure("CHUNK_UNLOAD_REQUEST_REJECTED")
	if not lifecycle.transition(key, token, "CAPTURING_DELTA"):
		return _failure("CHUNK_DELTA_CAPTURE_TRANSITION_FAILED")
	if not lifecycle.transition(key, token, "SAVING"):
		return _failure("CHUNK_SAVE_TRANSITION_FAILED")
	if not world_store.unload_chunk(key):
		lifecycle.rollback_unload(key, token)
		return _failure("CHUNK_PERSISTENCE_UNLOAD_REJECTED")
	if not lifecycle.transition(key, token, "UNLOADED"):
		var restored: Dictionary = world_store.load_chunk(key, P2ChunkScalePolicy.CHUNK_WIDTH, P2ChunkScalePolicy.CHUNK_DEPTH)
		if restored.has("error") or not lifecycle.rollback_unload(key, token):
			return _failure("CHUNK_UNLOAD_FINALIZATION_RECOVERY_FAILED", [identity])
		return _failure("CHUNK_UNLOAD_FINALIZATION_FAILED", [identity])
	var chunk_root: Node3D = active_nodes[identity]["node"]
	active_nodes.erase(identity)
	if is_instance_valid(chunk_root):
		chunk_root.queue_free()
	return {"ok": true}



func set_district_content(district_content: Dictionary) -> Dictionary:
	active_district_content = district_content.duplicate(true)
	validated_district_content_hash = ""
	validated_local_street_hash = ""
	return {"ok": true}


func update_streaming(
	player_position: Vector2,
	movement_velocity: Vector2,
	candidate_keys: Array = [],
	route_relevance_keys: Array = [],
	safety_priority_keys: Array = []
) -> Dictionary:
	if candidate_keys.is_empty():
		candidate_keys = P2ChunkScalePolicy.candidate_keys(player_position)
	if candidate_keys.is_empty():
		return _failure("EMPTY_STREAMING_CANDIDATE_SET")
	var active_states: Array = []
	for identity in active_nodes:
		var active_record: Dictionary = active_nodes[identity]
		var key: Dictionary = active_record.get("chunk_key", {})
		active_states.append({
			"chunk_key": key.duplicate(true),
			"dirty": world_store.dirty_chunks.has(identity),
			"authoritative_ownership": false,
			"save_in_flight": false,
			"capture_in_flight": false,
			"lifecycle_token_valid": lifecycle.state(key) == "ACTIVE" and int(active_record.get("token", 0)) > 0
		})
	var plan: Dictionary = P2ChunkStreamingPlanner.plan(
		player_position, movement_velocity,
		P2ChunkScalePolicy.CHUNK_WIDTH, P2ChunkScalePolicy.CHUNK_DEPTH,
		P2ChunkScalePolicy.ENTER_RADIUS, P2ChunkScalePolicy.RELEASE_RADIUS,
		candidate_keys, active_states, route_relevance_keys, safety_priority_keys,
		P2ChunkScalePolicy.MAX_LOADS_PER_PASS, P2ChunkScalePolicy.MAX_UNLOADS_PER_PASS
	)
	if not plan.get("ok", false):
		return plan
	var player_chunk_result: Dictionary = P2ChunkWorld.chunk_key_for_position(
		player_position.x, player_position.y,
		P2ChunkScalePolicy.CHUNK_WIDTH, P2ChunkScalePolicy.CHUNK_DEPTH
	)
	if not player_chunk_result.get("ok", false):
		return player_chunk_result
	var player_chunk: Dictionary = player_chunk_result["key"]
	var player_identity: String = _identity(player_chunk)
	var loaded: Array = []
	var unloaded: Array = []
	var failures: Array = []
	var critical_failures: Array = []
	for key in plan["unload_now"]:
		var identity: String = _identity(key)
		if not active_nodes.has(identity):
			continue
		var active_record: Dictionary = active_nodes[identity]
		var release: Dictionary = release_chunk(key, int(active_record.get("token", 0)))
		if release.get("ok", false):
			unloaded.append(key.duplicate(true))
		else:
			failures.append({"chunk_key": key.duplicate(true), "error": str(release.get("error", "CHUNK_UNLOAD_FAILED"))})
	var available_slots: int = maxi(0, P2ChunkScalePolicy.MAX_ACTIVE_CHUNKS - active_nodes.size())
	var load_count: int = mini(plan["load_now"].size(), available_slots)
	for index in range(load_count):
		var key: Dictionary = plan["load_now"][index]
		var identity: String = _identity(key)
		var activation: Dictionary = activate_chunk(
			key, P2ChunkScalePolicy.CHUNK_WIDTH, P2ChunkScalePolicy.CHUNK_DEPTH,
			[], {}, active_district_content
		)
		if activation.get("ok", false):
			loaded.append({"chunk_key": key.duplicate(true), "token": int(activation["token"])})
		else:
			var failure: Dictionary = {"chunk_key": key.duplicate(true), "error": str(activation.get("error", "CHUNK_LOAD_FAILED"))}
			failures.append(failure)
			if identity == player_identity:
				critical_failures.append(failure.duplicate(true))
	var capacity_deferred: Array = []
	for index in range(load_count, plan["load_now"].size()):
		capacity_deferred.append(plan["load_now"][index].duplicate(true))
	var player_record: Dictionary = active_nodes.get(player_identity, {})
	var player_token: int = int(player_record.get("token", 0))
	var player_node: Variant = player_record.get("node", null)
	var player_ready: bool = (
		player_token > 0
		and lifecycle.is_active(player_chunk)
		and world_store.loaded_chunks.has(player_identity)
		and player_node is Node3D
		and is_instance_valid(player_node)
		and (player_node as Node3D).is_inside_tree()
	)
	return {
		"ok": critical_failures.is_empty(),
		"ready": player_ready,
		"degraded": not failures.is_empty(),
		"plan": plan,
		"loaded": loaded,
		"unloaded": unloaded,
		"capacity_deferred": capacity_deferred,
		"failures": failures,
		"critical_failures": critical_failures,
		"active_chunk_count": active_nodes.size()
	}

static func _identity(key: Dictionary) -> String:
	return "%d,%d" % [int(key.get("x", 0)), int(key.get("z", 0))]


func _abort_activation(key: Dictionary, token: int, identity: String, code: String) -> Dictionary:
	if world_store != null and world_store.loaded_chunks.has(identity) and not world_store.dirty_chunks.has(identity):
		if not world_store.unload_chunk(key):
			return _failure("CHUNK_ACTIVATION_CLEANUP_FAILED", [identity, code])
	if not lifecycle.cancel_load(key, token):
		return _failure("CHUNK_ACTIVATION_LIFECYCLE_CLEANUP_FAILED", [identity, code])
	return _failure(code, [identity])


func _key_string(key: Dictionary) -> String:
	return "%d,%d" % [int(key.get("x", 0)), int(key.get("z", 0))]


static func _failure(code: String, refs: Array = []) -> Dictionary:
	return {"ok": false, "error": code, "refs": refs}
