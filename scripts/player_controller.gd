extends CharacterBody3D
## Minimal keyboard controller for the first AFTER ZERO 3D foundation.
## Movement is camera-relative; health is exposed for the first zombie combat loop.

const MOVE_SPEED: float = 4.5
const MAX_HEALTH: int = 100

@onready var camera: Camera3D = $Camera3D
@onready var body_mesh: MeshInstance3D = $BodyMesh

var gravity: float = 9.8
var health: int = MAX_HEALTH


func _ready() -> void:
	gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))
	_configure_input()
	camera.look_at(global_position + Vector3(0.0, 0.65, 0.0), Vector3.UP)


func _physics_process(delta: float) -> void:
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


func take_damage(amount: int) -> void:
	health = maxi(0, health - maxi(0, amount))


func _configure_input() -> void:
	_bind_key("move_forward", KEY_W)
	_bind_key("move_forward", KEY_UP)
	_bind_key("move_back", KEY_S)
	_bind_key("move_back", KEY_DOWN)
	_bind_key("move_left", KEY_A)
	_bind_key("move_left", KEY_LEFT)
	_bind_key("move_right", KEY_D)
	_bind_key("move_right", KEY_RIGHT)


func _bind_key(action_name: StringName, keycode: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)

	var event := InputEventKey.new()
	event.physical_keycode = keycode
	InputMap.action_add_event(action_name, event)
