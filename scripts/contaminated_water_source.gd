extends StaticBody3D
## One-shot contaminated drinking-water source. Consumption identity is persisted by SurvivalState.

@export var persistent_id: String = "contaminated_water_unassigned"
@onready var visual: MeshInstance3D = $Visual
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var consumed: bool = false


func _ready() -> void:
	add_to_group("contaminated_water_sources")
	consumed = SurvivalState.has_contaminated_water_event(persistent_id)
	_refresh_state()


func drink(player: Node) -> bool:
	if consumed or not is_instance_valid(player) or bool(player.get("is_dead")):
		return false
	if not player.has_method("restore_stat") or not bool(player.call("restore_stat", &"thirst", 40.0)):
		return false
	if not SurvivalState.expose_to_contaminated_water(persistent_id):
		return false
	SurvivalState.end_contaminated_water_exposure()
	consumed = true
	_refresh_state()
	return true


func restore_consumed(value: bool) -> void:
	consumed = value
	_refresh_state()


func _refresh_state() -> void:
	if is_instance_valid(visual):
		visual.visible = not consumed
	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", consumed)
