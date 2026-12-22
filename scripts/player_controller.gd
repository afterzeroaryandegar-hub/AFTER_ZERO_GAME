extends CharacterBody3D
## Camera-relative controller and first survival/scavenging gameplay loop.

const MOVE_SPEED: float = 4.5
const MAX_HEALTH: int = 100
const MAX_SURVIVAL_STAT: float = 100.0
const HUNGER_DECAY_PER_SECOND: float = 0.04
const THIRST_DECAY_PER_SECOND: float = 0.06
const STARVATION_DAMAGE_INTERVAL: float = 5.0
const STARVATION_DAMAGE: int = 5
const SCAVENGE_RANGE: float = 2.25
const SAFEHOUSE_RANGE: float = 3.5
const ATTACK_RANGE: float = 2.0
const ATTACK_DAMAGE: int = 35
const ATTACK_INTERVAL: float = 0.8
const ATTACK_ARC_DOT: float = 0.35
const BLOCK_DAMAGE_MULTIPLIER: float = 0.5

@onready var camera: Camera3D = $Camera3D
@onready var body_mesh: MeshInstance3D = $BodyMesh

var gravity: float = 9.8
var health: int = MAX_HEALTH
var hunger: float = MAX_SURVIVAL_STAT
var thirst: float = MAX_SURVIVAL_STAT
var interaction_message: String = ""
var is_dead: bool = false
var is_blocking: bool = false
var survival_damage_timer: float = STARVATION_DAMAGE_INTERVAL
var attack_cooldown: float = 0.0
var spawn_position: Vector3


func _ready() -> void:
	gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	spawn_position = global_position
	_configure_input()
	camera.look_at(global_position + Vector3(0.0, 0.65, 0.0), Vector3.UP)
	if SaveManager.load_game(self):
		interaction_message = "SAVE LOADED"
	if health <= 0:
		_die()


func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector3.ZERO
		if Input.is_action_just_pressed("restart"):
			get_tree().reload_current_scene()
		return

	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	is_blocking = Input.is_action_pressed("block")
	_update_survival(delta)

	if Input.is_action_just_pressed("interact"):
		_try_interact()
	if Input.is_action_just_pressed("attack"):
		_try_attack()

	if not is_on_floor():
		velocity.y -= gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	var input_vector: Vector2 = Input.get_vector(
		"move_left",
		"move_right",
		"move_forward",
		"move_back"
	)

	var forward: Vector3 = -camera.global_basis.z
	forward.y = 0.0
	forward = forward.normalized()

	var right: Vector3 = camera.global_basis.x
	right.y = 0.0
	right = right.normalized()

	var move_direction: Vector3 = (
		right * input_vector.x + forward * -input_vector.y
	).normalized()

	velocity.x = move_direction.x * MOVE_SPEED
	velocity.z = move_direction.z * MOVE_SPEED

	if move_direction.length_squared() > 0.001:
		body_mesh.rotation.y = atan2(move_direction.x, move_direction.z)

	move_and_slide()


func take_damage(amount: int, blockable: bool = true) -> void:
	if is_dead:
		return
	health = clampi(health, 0, MAX_HEALTH)
	if health <= 0:
		_die()
		return
	var incoming_damage: int = maxi(0, amount)
	if is_blocking and blockable and incoming_damage > 0:
		incoming_damage = maxi(1, floori(float(incoming_damage) * BLOCK_DAMAGE_MULTIPLIER))
	var applied_damage: int = mini(health, incoming_damage)
	health -= applied_damage
	if is_blocking and blockable and incoming_damage > 0:
		interaction_message = "BLOCKED: %d" % applied_damage
	elif applied_damage > 0:
		interaction_message = "DAMAGE TAKEN: %d" % applied_damage
	if health <= 0:
		_die()


func restore_stat(stat_name: StringName, amount: float) -> bool:
	if is_dead or amount <= 0.0:
		return false

	match stat_name:
		&"hunger":
			var restored_hunger: float = minf(MAX_SURVIVAL_STAT, hunger + amount)
			if restored_hunger <= hunger:
				return false
			hunger = restored_hunger
			return true
		&"thirst":
			var restored_thirst: float = minf(MAX_SURVIVAL_STAT, thirst + amount)
			if restored_thirst <= thirst:
				return false
			thirst = restored_thirst
			return true
	return false


func _update_survival(delta: float) -> void:
	if is_dead or delta <= 0.0:
		return
	hunger = maxf(0.0, hunger - HUNGER_DECAY_PER_SECOND * delta)
	thirst = maxf(0.0, thirst - THIRST_DECAY_PER_SECOND * delta)

	if hunger <= 0.0 or thirst <= 0.0:
		survival_damage_timer -= delta
		if survival_damage_timer <= 0.0:
			take_damage(STARVATION_DAMAGE, false)
			survival_damage_timer = STARVATION_DAMAGE_INTERVAL
	else:
		survival_damage_timer = STARVATION_DAMAGE_INTERVAL


func _die() -> void:
	is_dead = true
	health = 0
	velocity = Vector3.ZERO
	interaction_message = "YOU DIED  •  PRESS R TO RESTART"


func _try_attack() -> void:
	if is_dead:
		return
	if attack_cooldown > 0.0:
		interaction_message = "ATTACK NOT READY"
		return

	var facing: Vector3 = body_mesh.global_basis.z
	facing.y = 0.0
	facing = facing.normalized()
	var nearest_zombie: Node3D
	var nearest_distance: float = ATTACK_RANGE

	for candidate in get_tree().get_nodes_in_group("zombies"):
		if not (candidate is Node3D) or not candidate.has_method("take_damage"):
			continue
		var zombie := candidate as Node3D
		if bool(zombie.get("is_dead")):
			continue
		var offset: Vector3 = zombie.global_position - global_position
		offset.y = 0.0
		var distance: float = offset.length()
		if distance > nearest_distance or distance <= 0.001:
			continue
		if facing.dot(offset.normalized()) < ATTACK_ARC_DOT:
			continue
		nearest_distance = distance
		nearest_zombie = zombie

	attack_cooldown = ATTACK_INTERVAL
	if is_instance_valid(nearest_zombie):
		nearest_zombie.call("take_damage", ATTACK_DAMAGE)
		interaction_message = "HIT CONFIRMED"
	else:
		interaction_message = "ATTACK MISSED"


func _try_interact() -> void:
	var nearest_safehouse: Node3D
	var safehouse_distance: float = SAFEHOUSE_RANGE

	for candidate in get_tree().get_nodes_in_group("safehouses"):
		if not (candidate is Node3D):
			continue
		var safehouse := candidate as Node3D
		var distance: float = global_position.distance_to(safehouse.global_position)
		if distance <= safehouse_distance:
			safehouse_distance = distance
			nearest_safehouse = safehouse

	if is_instance_valid(nearest_safehouse) and nearest_safehouse.has_method("interact"):
		nearest_safehouse.call("interact", self)
		return

	var nearest_pickup: Node3D
	var pickup_distance: float = SCAVENGE_RANGE

	for candidate in get_tree().get_nodes_in_group("scavenge_pickups"):
		if not (candidate is Node3D):
			continue
		var pickup := candidate as Node3D
		var distance: float = global_position.distance_to(pickup.global_position)
		if distance <= pickup_distance:
			pickup_distance = distance
			nearest_pickup = pickup

	if is_instance_valid(nearest_pickup) and nearest_pickup.has_method("collect"):
		var collected: bool = bool(nearest_pickup.call("collect", self))
		interaction_message = "RESOURCE COLLECTED" if collected else "CANNOT COLLECT RESOURCE"
	else:
		interaction_message = "NOTHING IN REACH"


func _configure_input() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_forward", KEY_UP)
	_bind_key("move_back", KEY_S)
	_bind_key("move_back", KEY_DOWN)
	_bind_key("move_left", KEY_A)
	_bind_key("move_left", KEY_LEFT)
	_bind_key("move_right", KEY_D)
	_bind_key("move_right", KEY_RIGHT)
	_bind_key("interact", KEY_E)
	_bind_key("attack", KEY_SPACE)
	_bind_key("block", KEY_SHIFT)
	_bind_key("restart", KEY_R)


func _bind_key(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	for existing_event in InputMap.action_get_events(action_name):
		if existing_event is InputEventKey:
			var existing_key := existing_event as InputEventKey
			if existing_key.physical_keycode == keycode:
				return

	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action_name, event)
