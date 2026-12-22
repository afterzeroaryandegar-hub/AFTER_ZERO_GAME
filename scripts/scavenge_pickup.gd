extends Area3D
## Simple collectible resource used to validate the scavenging interaction loop.

@export var persistent_id: String = "pickup_unassigned"
@export var stat_to_restore: StringName = &"hunger"
@export_range(1.0, 100.0, 1.0) var restore_amount: float = 25.0

@onready var visual: MeshInstance3D = $Visual

var collected: bool = false


func _ready() -> void:
	add_to_group("scavenge_pickups")
	var material := StandardMaterial3D.new()
	if stat_to_restore == &"thirst":
		material.albedo_color = Color(0.25, 0.55, 0.78, 1.0)
	else:
		material.albedo_color = Color(0.72, 0.58, 0.28, 1.0)
	material.roughness = 1.0
	visual.material_override = material
	_refresh_collected_state()


func collect(player: Node) -> bool:
	if collected or not is_instance_valid(player) or not player.has_method("restore_stat"):
		return false
	if bool(player.get("is_dead")):
		return false
	if stat_to_restore != &"hunger" and stat_to_restore != &"thirst":
		return false
	var restored: bool = bool(player.call("restore_stat", stat_to_restore, restore_amount))
	if not restored:
		return false
	collected = true
	_refresh_collected_state()
	return true


func restore_collected(value: bool) -> void:
	collected = value
	_refresh_collected_state()


func _refresh_collected_state() -> void:
	if is_instance_valid(visual):
		visual.visible = not collected
