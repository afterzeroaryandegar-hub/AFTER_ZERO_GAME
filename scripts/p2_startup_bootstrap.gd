extends Node
## P2 startup adapter. World creation requires an explicit authored macro catalog.

const GENERATOR_VERSION: String = "macro_ref_v1"

var content_catalog: Dictionary = {}


func _ready() -> void:
	content_catalog = P2PlaceholderContentCatalog.content_catalog()
	if not _validate_placeholder_catalog():
		push_error("P2StartupBootstrap: placeholder content catalog failed validation.")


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
