extends CharacterBody3D
## Camera-relative controller and first survival/scavenging gameplay loop.

const MOVE_SPEED: float = 4.5
const MAX_HEALTH: int = 100
const SCAVENGE_RANGE: float = 2.25
const MAX_SURVIVAL_STAT: float = 100.0
const SAFEHOUSE_RANGE: float = 3.5
const ATTACK_RANGE: float = 2.0
const ATTACK_DAMAGE: int = 35
const ATTACK_INTERVAL: float = 0.8
const ATTACK_ARC_DOT: float = 0.35
const BLOCK_DAMAGE_MULTIPLIER: float = 0.5

@onready var camera: Camera3D = $Camera3D
@onready var body_mesh: MeshInstance3D = $BodyMesh

var gravity: float = 9.8
var health: float:
	get:
		return HealthAuthority.current_health
	set(value):
		HealthAuthority.set_health(value)
var hunger: float:
	get:
		return SurvivalState.hunger
	set(value):
		SurvivalState.set_hunger(value)
var thirst: float:
	get:
		return SurvivalState.thirst
	set(value):
		SurvivalState.set_thirst(value)
var interaction_message: String = ""
var is_dead: bool = false
var is_blocking: bool = false
var _damage_event_sequence: int = 0
var attack_cooldown: float = 0.0
var spawn_position: Vector3


func _ready() -> void:
	gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	spawn_position = global_position
	add_to_group("player")
	HealthAuthority.player_died.connect(_die)
	_configure_input()
	camera.look_at(global_position + Vector3(0.0, 0.65, 0.0), Vector3.UP)
	# Wait until sibling world nodes have entered their groups before restoring them.
	await get_tree().process_frame
	if SaveManager.load_game(self):
		interaction_message = "SAVE LOADED"
	var startup_bootstrap: Node = get_parent().get_node_or_null("P2StartupBootstrap")
	if startup_bootstrap != null and startup_bootstrap.has_method("on_player_restore_finished"):
		startup_bootstrap.call("on_player_restore_finished")
	if health <= 0:
		_die()


func _physics_process(delta: float) -> void:
	if not WorldSessionCoordinator.is_active():
		velocity = Vector3.ZERO
		return
	var startup_bootstrap: Node = get_parent().get_node_or_null("P2StartupBootstrap")
	if startup_bootstrap != null and startup_bootstrap.has_method("is_world_runtime_ready") and not bool(startup_bootstrap.call("is_world_runtime_ready")):
		velocity = Vector3.ZERO
		return
	if is_dead or SessionController.objective_completed:
		velocity = Vector3.ZERO
		if Input.is_action_just_pressed("restart"):
			_restart_run()
		return

	attack_cooldown = maxf(0.0, attack_cooldown - delta)
	is_blocking = Input.is_action_pressed("block")

	if Input.is_action_just_pressed("interact"):
		_try_interact()
	if Input.is_action_just_pressed("attack"):
		_try_attack()
	if Input.is_action_just_pressed("consume_food"):
		_consume_inventory_item(&"food", &"hunger", 35.0)
	if Input.is_action_just_pressed("consume_water"):
		_consume_inventory_item(&"water", &"thirst", 40.0)
	if Input.is_action_just_pressed("upgrade_shelter"):
		_try_upgrade_shelter()
	if Input.is_action_just_pressed("start_rest"):
		_try_safehouse_action("start_rest")
	if Input.is_action_just_pressed("start_sleep"):
		_try_safehouse_action("start_sleep")
	if Input.is_action_just_pressed("start_treatment"):
		_try_safehouse_action("start_medical_treatment")
	if Input.is_action_just_pressed("use_general_medicine"):
		interaction_message = "GENERAL MEDICINE ACTIVATED" if TreatmentSystem.use_general_medicine() else "NO USABLE GENERAL MEDICINE"
	if Input.is_action_just_pressed("use_zombie_antibiotic"):
		interaction_message = "ZOMBIE INFECTION TREATED" if TreatmentSystem.use_special_anti_infection_medicine() else "NO EFFECTIVE ANTI-INFECTION DOSE"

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

	var activity_multiplier: float = SurvivalState.get_activity_multiplier() * InjurySystem.get_movement_multiplier()
	velocity.x = move_direction.x * MOVE_SPEED * activity_multiplier
	velocity.z = move_direction.z * MOVE_SPEED * activity_multiplier

	if move_direction.length_squared() > 0.001:
		body_mesh.rotation.y = atan2(move_direction.x, move_direction.z)

	move_and_slide()


func take_damage(amount: int, blockable: bool = true) -> void:
	if is_dead or amount <= 0:
		return
	var incoming_damage: float = float(amount)
	if is_blocking and blockable:
		incoming_damage = maxf(1.0, floorf(incoming_damage * BLOCK_DAMAGE_MULTIPLIER))
	_damage_event_sequence += 1
	var source: StringName = &"combat" if blockable else &"environment"
	var applied_damage: float = HealthAuthority.apply_damage("player_hit_%d" % _damage_event_sequence, incoming_damage, source)
	if is_blocking and blockable and applied_damage > 0.0:
		interaction_message = "BLOCKED: %d" % roundi(applied_damage)
	elif applied_damage > 0.0:
		interaction_message = "DAMAGE TAKEN: %d" % roundi(applied_damage)


func receive_injury_event(event_id: String, family: String, severity: String, location: String) -> bool:
	if is_dead or event_id.is_empty():
		return false
	var injury_id: String = InjurySystem.add_injury(event_id, family, severity, location)
	if injury_id.is_empty():
		return false
	interaction_message = "%s INJURY  •  %s" % [severity.to_upper(), family.to_upper()]
	return true


func receive_zombie_bite(event_id: String) -> void:
	if is_dead or event_id.is_empty():
		return
	InjurySystem.add_injury(event_id, "wound_bite", "minor", "other")
	ZombieInfectionSystem.register_bite(event_id, EncounterCoordinator.get_current_encounter_id())
	interaction_message = "ZOMBIE BITE  •  INFECTION RISK"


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


func _die() -> void:
	if is_dead:
		return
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

	attack_cooldown = ATTACK_INTERVAL / maxf(0.1, InjurySystem.get_weapon_use_multiplier())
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

	var nearest_water_source: Node3D
	var water_distance: float = SCAVENGE_RANGE
	for candidate in get_tree().get_nodes_in_group("contaminated_water_sources"):
		if not (candidate is Node3D) or not candidate.has_method("drink"):
			continue
		var source := candidate as Node3D
		if bool(source.get("consumed")):
			continue
		var distance: float = global_position.distance_to(source.global_position)
		if distance <= water_distance:
			water_distance = distance
			nearest_water_source = source
	if is_instance_valid(nearest_water_source):
		var drank: bool = bool(nearest_water_source.call("drink", self))
		interaction_message = "CONTAMINATED WATER  •  ILLNESS RISK" if drank else "THIRST IS ALREADY FULL"
		return

	var nearest_container: Node3D
	var nearest_searched_container: Node3D
	var container_distance: float = SCAVENGE_RANGE
	var searched_distance: float = SCAVENGE_RANGE
	for candidate in get_tree().get_nodes_in_group("searchable_containers"):
		if not (candidate is Node3D):
			continue
		var container := candidate as Node3D
		var distance: float = global_position.distance_to(container.global_position)
		if distance > SCAVENGE_RANGE:
			continue
		if bool(container.get("searched")):
			if distance <= searched_distance:
				searched_distance = distance
				nearest_searched_container = container
		elif distance <= container_distance:
			container_distance = distance
			nearest_container = container

	if is_instance_valid(nearest_container) and nearest_container.has_method("search"):
		var found: int = int(nearest_container.call("search"))
		interaction_message = "FOUND %d %s" % [found, str(nearest_container.get("item_id")).to_upper()] if found > 0 else "INVENTORY FULL"
		return
	var nearest_pickup: Node3D
	var pickup_distance: float = SCAVENGE_RANGE

	for candidate in get_tree().get_nodes_in_group("scavenge_pickups"):
		if not (candidate is Node3D):
			continue
		var pickup := candidate as Node3D
		if bool(pickup.get("collected")):
			continue
		var distance: float = global_position.distance_to(pickup.global_position)
		if distance <= pickup_distance:
			pickup_distance = distance
			nearest_pickup = pickup

	if is_instance_valid(nearest_pickup) and nearest_pickup.has_method("collect"):
		var collected: bool = bool(nearest_pickup.call("collect", self))
		interaction_message = "RESOURCE COLLECTED" if collected else "CANNOT COLLECT RESOURCE"
	elif is_instance_valid(nearest_searched_container):
		interaction_message = "ALREADY SEARCHED"
	else:
		interaction_message = "NOTHING IN REACH"


func _try_safehouse_action(method_name: String) -> void:
	var nearest_safehouse: Node3D
	var nearest_distance: float = SAFEHOUSE_RANGE
	for candidate in get_tree().get_nodes_in_group("safehouses"):
		if not (candidate is Node3D):
			continue
		var safehouse := candidate as Node3D
		var distance: float = global_position.distance_to(safehouse.global_position)
		if distance <= nearest_distance:
			nearest_distance = distance
			nearest_safehouse = safehouse
	if is_instance_valid(nearest_safehouse) and nearest_safehouse.has_method(method_name):
		nearest_safehouse.call(method_name, self)
	else:
		interaction_message = "SAFEHOUSE TREATMENT AREA REQUIRED"


func _consume_inventory_item(item_id: StringName, stat_name: StringName, restore_amount: float) -> void:
	if is_dead or InventoryManager.get_count(item_id) <= 0:
		interaction_message = "NO %s IN INVENTORY" % String(item_id).to_upper()
		return
	if not restore_stat(stat_name, restore_amount):
		interaction_message = "%s ALREADY FULL" % String(stat_name).to_upper()
		return
	if InventoryManager.remove_item(item_id, 1):
		interaction_message = "USED %s" % String(item_id).to_upper()


func _try_upgrade_shelter() -> void:
	var nearest_safehouse: Node3D
	var nearest_distance: float = SAFEHOUSE_RANGE
	for candidate in get_tree().get_nodes_in_group("safehouses"):
		if not (candidate is Node3D):
			continue
		var shelter := candidate as Node3D
		var distance: float = global_position.distance_to(shelter.global_position)
		if distance <= nearest_distance:
			nearest_distance = distance
			nearest_safehouse = shelter
	if is_instance_valid(nearest_safehouse) and nearest_safehouse.has_method("upgrade"):
		nearest_safehouse.call("upgrade", self)
	else:
		interaction_message = "NO SAFEHOUSE IN REACH"


func _restart_run() -> void:
	get_tree().paused = false
	SaveManager.clear_save_data()
	SessionController.reset_run()
	get_tree().reload_current_scene()


func _configure_input() -> void:
	_bind_key("pause", KEY_ESCAPE)
	_bind_key("consume_food", KEY_F)
	_bind_key("consume_water", KEY_G)
	_bind_key("upgrade_shelter", KEY_B)
	_bind_key("start_rest", KEY_J)
	_bind_key("start_sleep", KEY_K)
	_bind_key("start_treatment", KEY_T)
	_bind_key("use_general_medicine", KEY_M)
	_bind_key("use_zombie_antibiotic", KEY_N)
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
