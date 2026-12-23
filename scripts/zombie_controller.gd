extends CharacterBody3D
## Lightweight single-target zombie AI for the first playable slice.
## This deliberately uses direct pursuit; navigation/pathfinding is not part of this pass.

@export var persistent_id: String = "zombie_01"
@export var target_path: NodePath = NodePath("../Player")
@export var detection_range: float = 10.0
@export var attack_range: float = 1.45
@export var move_speed: float = 2.0
@export var attack_damage: int = 10
@export var attack_interval: float = 1.25
@export var max_health: int = 70
@export var hit_stagger_duration: float = 0.22
@export var hit_knockback_speed: float = 2.8

@onready var target: Node3D = get_node_or_null(target_path) as Node3D

var gravity: float = 9.8
var health: int = 70
var is_dead: bool = false
var attack_cooldown: float = 0.0
var hit_stagger_remaining: float = 0.0
var hit_reaction_velocity: Vector3 = Vector3.ZERO
var state: StringName = &"idle"


func _ready() -> void:
	gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	health = maxi(1, max_health)
	add_to_group("zombies")
	tree_exiting.connect(_on_tree_exiting)


func take_damage(amount: int) -> void:
	if is_dead or amount <= 0:
		return
	health = maxi(0, health - amount)
	if health <= 0:
		is_dead = true
		state = &"dead"
		velocity = Vector3.ZERO
		set_physics_process(false)
		EncounterCoordinator.report_zombie_state(persistent_id, &"dead")
		collision_layer = 0
		collision_mask = 0
		hide()
	else:
		var away_from_target: Vector3 = global_position - (target.global_position if is_instance_valid(target) else global_position + Vector3.FORWARD)
		away_from_target.y = 0.0
		if away_from_target.length_squared() < 0.001:
			away_from_target = Vector3.BACK
		hit_reaction_velocity = away_from_target.normalized() * hit_knockback_speed
		hit_stagger_remaining = maxf(0.0, hit_stagger_duration)


func restore_state(saved_health: int, saved_dead: bool) -> void:
	health = clampi(saved_health, 0, max_health)
	is_dead = saved_dead or health <= 0
	velocity = Vector3.ZERO
	hit_stagger_remaining = 0.0
	hit_reaction_velocity = Vector3.ZERO
	if is_dead:
		health = 0
		state = &"dead"
		set_physics_process(false)
		collision_layer = 0
		collision_mask = 0
		hide()
	else:
		state = &"idle"
		set_physics_process(true)
		collision_layer = 1
		collision_mask = 1
		show()


func _physics_process(delta: float) -> void:
	if is_dead:
		return
	attack_cooldown = maxf(0.0, attack_cooldown - delta)

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	if hit_stagger_remaining > 0.0:
		hit_stagger_remaining = maxf(0.0, hit_stagger_remaining - delta)
		velocity.x = hit_reaction_velocity.x
		velocity.z = hit_reaction_velocity.z
		move_and_slide()
		return

	if not is_instance_valid(target) or int(target.get("health")) <= 0:
		state = &"idle"
		EncounterCoordinator.report_zombie_state(persistent_id, state)
		_stop_horizontal_motion()
		move_and_slide()
		return

	var offset: Vector3 = target.global_position - global_position
	offset.y = 0.0
	var distance: float = offset.length()

	if distance <= attack_range:
		state = &"attack"
		_stop_horizontal_motion()
		if attack_cooldown <= 0.0 and target.has_method("take_damage"):
			EncounterCoordinator.report_zombie_state(persistent_id, &"attack")
			var bite_event_id: String = "bite_%s_%d" % [persistent_id, SimulationClock.simulation_time_usec]
			target.call("take_damage", attack_damage)
			if target.has_method("receive_zombie_bite"):
				target.call("receive_zombie_bite", bite_event_id)
			attack_cooldown = attack_interval
	elif distance <= detection_range:
		state = &"pursue"
		var direction: Vector3 = offset.normalized()
		velocity.x = direction.x * move_speed
		velocity.z = direction.z * move_speed
		rotation.y = atan2(direction.x, direction.z)
	else:
		state = &"idle"
		_stop_horizontal_motion()

	move_and_slide()
	EncounterCoordinator.report_zombie_state(persistent_id, state)


func _on_tree_exiting() -> void:
	EncounterCoordinator.report_zombie_state(persistent_id, &"dead")


func _stop_horizontal_motion() -> void:
	velocity.x = 0.0
	velocity.z = 0.0
