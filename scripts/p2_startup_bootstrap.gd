extends Node
## P2 startup adapter. World creation requires an explicit authored macro catalog.

const GENERATOR_VERSION: String = "macro_ref_v1"
const AUTHORED_CATALOG_PATH: String = "res://data/p2_authored_macro_catalog_v2.json"

var content_catalog: Dictionary = {}


func _ready() -> void:
	content_catalog = P2PlaceholderContentCatalog.content_catalog()
	if not _validate_placeholder_catalog():
		push_error("P2StartupBootstrap: placeholder content catalog failed validation.")


func load_authored_catalog() -> Dictionary:
	if not FileAccess.file_exists(AUTHORED_CATALOG_PATH):
		return {"ok": false, "error": "AUTHORED_CATALOG_FILE_MISSING"}
	var file := FileAccess.open(AUTHORED_CATALOG_PATH, FileAccess.READ)
	if file == null:
		return {"ok": false, "error": "AUTHORED_CATALOG_FILE_OPEN_FAILED"}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return {"ok": false, "error": "AUTHORED_CATALOG_JSON_INVALID"}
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
