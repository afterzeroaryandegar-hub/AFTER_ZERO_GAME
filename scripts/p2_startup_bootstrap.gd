extends Node
## P2 startup adapter. World creation requires an explicit authored macro catalog.

const GENERATOR_VERSION: String = "macro_ref_v1"
const AUTHORED_CATALOG_PATH: String = "res://data/p2_authored_macro_catalog_v2.json"

var content_catalog: Dictionary = {}
var chunk_runtime: P2ChunkSceneRuntime
var _runtime_update_elapsed: float = 0.0
const RUNTIME_UPDATE_INTERVAL_SEC: float = 0.25


func _ready() -> void:
	WorldSessionCoordinator.set_world_runtime_ready(false)
	if not SimulationClock.step_advanced.is_connected(_on_simulation_step_advanced):
		SimulationClock.step_advanced.connect(_on_simulation_step_advanced)
	content_catalog = P2PlaceholderContentCatalog.content_catalog()
	if not _validate_placeholder_catalog():
		push_error("P2StartupBootstrap: placeholder content catalog failed validation.")
		return
	var has_save_artifact: bool = (
		FileAccess.file_exists(SaveManager.SAVE_PATH)
		or FileAccess.file_exists(SaveManager.BACKUP_PATH)
		or FileAccess.file_exists(SaveManager.TEMP_PATH)
	)
	if WorldSessionCoordinator.get_active_world_session() == null and not has_save_artifact:
		var created: Dictionary = create_authored_sample_world()
		if not created.get("ok", false):
			push_error("P2StartupBootstrap: new authored world creation failed: " + str(created.get("error", "")))
			return
	# PlayerController notifies this bootstrap after SaveManager restore returns.


func _process(delta: float) -> void:
	_runtime_update_elapsed += delta
	if _runtime_update_elapsed < RUNTIME_UPDATE_INTERVAL_SEC:
		return
	_runtime_update_elapsed = 0.0
	if chunk_runtime != null and WorldSessionCoordinator.is_active():
		var player: CharacterBody3D = get_tree().get_first_node_in_group("player") as CharacterBody3D
		if player != null:
			var player_position := Vector2(player.global_position.x, player.global_position.z)
			var player_velocity := Vector2(player.velocity.x, player.velocity.z)
			var streaming: Dictionary = chunk_runtime.update_streaming(player_position, player_velocity)
			WorldSessionCoordinator.set_world_runtime_ready(bool(streaming.get("ready", false)))
			if bool(streaming.get("degraded", false)):
				push_warning("P2StartupBootstrap: non-critical chunk failures were isolated: " + str(streaming.get("failures", [])))
			if not WorldSessionCoordinator.is_world_runtime_ready():
				push_warning("P2StartupBootstrap: player chunk is not ready: " + str(streaming.get("critical_failures", streaming.get("failures", []))))
	var directional_light: DirectionalLight3D = get_parent().get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	if directional_light != null:
		var presentation: Dictionary = P2WorldTimePresentationController.apply_current(null, directional_light)
		if not presentation.get("ok", false):
			push_warning("P2StartupBootstrap: world-time presentation failed: " + str(presentation.get("error", "")))

func _on_simulation_step_advanced(_step_usec: int) -> void:
	if chunk_runtime == null or not WorldSessionCoordinator.is_world_runtime_ready():
		return
	var event_pass: Dictionary = WorldSessionCoordinator.process_distant_world_events_for_current_step(
		P2DistantSimulationPolicy.MAX_EVENTS_PER_PASS
	)
	if not event_pass.get("ok", false):
		push_warning("P2StartupBootstrap: fixed-step distant event pass failed: " + str(event_pass.get("error", "")))


func is_world_runtime_ready() -> bool:
	return WorldSessionCoordinator.is_world_runtime_ready()


func on_player_restore_finished() -> void:
	_initialize_world_runtime()


func _initialize_world_runtime() -> void:
	if chunk_runtime != null:
		return
	WorldSessionCoordinator.set_world_runtime_ready(false)
	var session: P2WorldSession = WorldSessionCoordinator.get_active_world_session()
	if session == null or not session.is_valid():
		push_error("P2StartupBootstrap: no valid world session is available; existing saves are never replaced automatically.")
		return
	var parent_node: Node3D = get_parent() as Node3D
	var player: CharacterBody3D = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if parent_node == null or player == null:
		push_error("P2StartupBootstrap: scene root or player is unavailable for chunk runtime.")
		return
	var district_content: Dictionary = session.compose_district_content()
	if not district_content.get("ok", false):
		push_error("P2StartupBootstrap: district content composition failed: " + str(district_content.get("error", "")))
		return
	var archetype_scenes: Dictionary = content_catalog.get("archetype_scenes", {})
	chunk_runtime = P2ChunkSceneRuntime.new(
		session.persistence, parent_node, 5.0, 0.2, archetype_scenes
	)
	chunk_runtime.set_district_content(district_content)
	var initial_stream: Dictionary = chunk_runtime.update_streaming(
		Vector2(player.global_position.x, player.global_position.z),
		Vector2(player.velocity.x, player.velocity.z)
	)
	WorldSessionCoordinator.set_world_runtime_ready(bool(initial_stream.get("ready", false)))
	if bool(initial_stream.get("degraded", false)):
		push_warning("P2StartupBootstrap: initial streaming isolated non-critical chunk failures: " + str(initial_stream.get("failures", [])))
	if not WorldSessionCoordinator.is_world_runtime_ready():
		push_warning("P2StartupBootstrap: initial player chunk is not ready: " + str(initial_stream.get("critical_failures", initial_stream.get("failures", []))))


func load_authored_catalog() -> Dictionary:
	if not FileAccess.file_exists(AUTHORED_CATALOG_PATH):
		return {"ok": false, "error": "AUTHORED_CATALOG_FILE_MISSING"}
	var file := FileAccess.open(AUTHORED_CATALOG_PATH, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "AUTHORED_CATALOG_FILE_OPEN_FAILED"}
	var raw_text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(raw_text)
	if not (parsed is Dictionary):
		return {"ok": false, "error": "AUTHORED_CATALOG_JSON_INVALID"}
	parsed = P2RawJson.restore_numeric_types(parsed, raw_text)
	return {"ok": true, "catalog": parsed}


func create_authored_sample_world() -> Dictionary:
	var loaded: Dictionary = load_authored_catalog()
	if not loaded.get("ok", false):
		return loaded
	if content_catalog.is_empty():
		content_catalog = P2PlaceholderContentCatalog.content_catalog()
	return create_new_world(loaded["catalog"])


func create_new_world(authored_catalog: Dictionary) -> Dictionary:
	if not _validate_placeholder_catalog():
		return {"ok": false, "error": "PLACEHOLDER_CONTENT_CATALOG_INVALID"}
	if not (authored_catalog is Dictionary) or authored_catalog.is_empty():
		return {"ok": false, "error": "EXPLICIT_AUTHORED_CATALOG_REQUIRED"}
	var crypto := Crypto.new()
	var seed_bytes: PackedByteArray = crypto.generate_random_bytes(16)
	if seed_bytes.size() != 16:
		return {"ok": false, "error": "WORLD_SEED_GENERATION_FAILED"}
	var seed_hex: String = seed_bytes.hex_encode()
	var world_id: String = "world_" + seed_hex
	return WorldSessionCoordinator.create_and_attach_from_authored_catalog(
		world_id,
		seed_hex,
		GENERATOR_VERSION,
		authored_catalog,
		content_catalog
	)


func _validate_placeholder_catalog() -> bool:
	if str(content_catalog.get("catalog_version", "")) != P2PlaceholderContentCatalog.catalog_version():
		return false
	var ids: Array = P2PlaceholderContentCatalog.archetype_ids()
	var scenes: Dictionary = content_catalog.get("archetype_scenes", {})
	if content_catalog.get("placeholder_only", false) != true or content_catalog.get("archetype_ids", []) != ids:
		return false
	for archetype_id in ids:
		var scene: Variant = scenes.get(archetype_id, null)
		if not (scene is PackedScene) or not scene.can_instantiate():
			return false
	return true
