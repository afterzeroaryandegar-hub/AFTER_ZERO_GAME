extends Node3D
## Shelter doctor NPC. Presence is discovered from the live world, not inferred from inventory.

@export var persistent_id: String = "shelter_doctor"


func _ready() -> void:
	add_to_group("doctors")
