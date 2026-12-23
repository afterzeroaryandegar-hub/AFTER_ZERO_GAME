extends StaticBody3D
## One-time searchable loot container with a stable save identity.

@export var persistent_id: String = "container_unassigned"
@export_enum("food", "water", "scrap", "general_medicine", "zombie_antibiotic") var item_id: String = "food"
@export_range(1, 10, 1) var item_quantity: int = 1
@export var searched: bool = false

@onready var visual: Node3D = $Visual
@onready var collision_shape: CollisionShape3D = $CollisionShape3D


func _ready() -> void:
	add_to_group("searchable_containers")
	_refresh_visual()


func search() -> int:
	if searched:
		return 0
	if InventoryManager.get_count(StringName(item_id)) + item_quantity > InventoryManager.MAX_STACK:
		return 0
	var added: int = InventoryManager.add_item(StringName(item_id), item_quantity)
	if added <= 0:
		return 0
	searched = true
	_refresh_visual()
	return added


func restore_searched(value: bool) -> void:
	searched = value
	_refresh_visual()


func _refresh_visual() -> void:
	if is_instance_valid(visual):
		visual.visible = not searched
	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", searched)
