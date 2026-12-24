class_name P2PlaceholderContentCatalog
extends RefCounted
## Temporary, replaceable primitive scenes. These are not final production assets.

const CATALOG_VERSION: String = "placeholder_content_v1"
const ARCHETYPE_IDS: Array[String] = [
	"placeholder.residential.v1",
	"placeholder.commercial.v1",
	"placeholder.industrial.v1",
	"placeholder.medical.v1",
	"placeholder.military.v1",
	"placeholder.outskirts.v1"
]

static func catalog_version() -> String:
	return CATALOG_VERSION


static func archetype_ids() -> Array:
	return ARCHETYPE_IDS.duplicate()


static func archetype_scenes() -> Dictionary:
	return {
		"placeholder.residential.v1": load("res://scenes/p2_placeholders/residential.tscn") as PackedScene,
		"placeholder.commercial.v1": load("res://scenes/p2_placeholders/commercial.tscn") as PackedScene,
		"placeholder.industrial.v1": load("res://scenes/p2_placeholders/industrial.tscn") as PackedScene,
		"placeholder.medical.v1": load("res://scenes/p2_placeholders/medical.tscn") as PackedScene,
		"placeholder.military.v1": load("res://scenes/p2_placeholders/military.tscn") as PackedScene,
		"placeholder.outskirts.v1": load("res://scenes/p2_placeholders/outskirts.tscn") as PackedScene
	}


static func content_catalog() -> Dictionary:
	return {
		"catalog_version": CATALOG_VERSION,
		"archetype_ids": archetype_ids(),
		"archetype_scenes": archetype_scenes(),
		"placeholder_only": true
	}
