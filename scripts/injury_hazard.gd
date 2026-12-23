extends Area3D
## Deterministic one-shot world producer for approved physical injury families.

@export var persistent_id: String = "injury_hazard_unassigned"
@export_enum("impact", "burn") var injury_family: String = "impact"
@export_enum("minor", "serious", "critical") var injury_severity: String = "minor"
@export_enum("leg", "hand_arm", "torso", "other") var injury_location: String = "other"

@onready var visual: MeshInstance3D = $Visual
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var triggered: bool = false


func _ready() -> void:
	triggered = InjurySystem.has_source_event("hazard_" + persistent_id)
	body_entered.connect(_on_body_entered)
	_refresh_state()


func _on_body_entered(body: Node3D) -> void:
	if triggered or not body.is_in_group("player") or not body.has_method("receive_injury_event"):
		return
	triggered = bool(body.call(
		"receive_injury_event",
		"hazard_" + persistent_id,
		injury_family,
		injury_severity,
		injury_location
	))
	_refresh_state()


func _refresh_state() -> void:
	monitoring = not triggered
	monitorable = not triggered
	if is_instance_valid(visual):
		visual.visible = not triggered
	if is_instance_valid(collision_shape):
		collision_shape.set_deferred("disabled", triggered)
