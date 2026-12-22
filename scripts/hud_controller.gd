extends CanvasLayer
## Minimal HUD for survival status, combat threat feedback and contextual interaction feedback.

@export var player_path: NodePath = NodePath("../Player")

@onready var status_label: Label = $StatusLabel
var player: Node


func _ready() -> void:
	player = get_node_or_null(player_path)
	_refresh_status()


func _process(_delta: float) -> void:
	_refresh_status()


func _refresh_status() -> void:
	if not is_instance_valid(player):
		return
	var current_health: int = int(player.get("health"))
	var current_hunger: int = roundi(float(player.get("hunger")))
	var current_thirst: int = roundi(float(player.get("thirst")))
	var message: String = str(player.get("interaction_message"))
	if bool(player.get("is_blocking")):
		message = "GUARDING" if message.is_empty() else "GUARDING  •  " + message
	status_label.text = "HEALTH  %d / 100     HUNGER  %d     THIRST  %d\n%s\n%s\n%s\n%s\n%s" % [
		current_health,
		current_hunger,
		current_thirst,
		message,
		_threat_status_line(),
		_survival_status_line(),
		_inventory_status_line(),
		SessionController.get_objective_text()
	]


func _inventory_status_line() -> String:
	return "INVENTORY  FOOD %d  WATER %d  SCRAP %d" % [
		InventoryManager.get_count(&"food"),
		InventoryManager.get_count(&"water"),
		InventoryManager.get_count(&"scrap")
	]


func _survival_status_line() -> String:
	var hunger_value: float = float(player.get("hunger"))
	var thirst_value: float = float(player.get("thirst"))
	var warnings: PackedStringArray = []
	if hunger_value <= 0.0:
		warnings.append("STARVING")
	elif hunger_value < 20.0:
		warnings.append("HUNGRY")
	if thirst_value <= 0.0:
		warnings.append("DEHYDRATED")
	elif thirst_value < 20.0:
		warnings.append("THIRSTY")
	return "SURVIVAL  STABLE" if warnings.is_empty() else "SURVIVAL  " + "  •  ".join(warnings)


func _threat_status_line() -> String:
	var zombies: Array[Node] = get_tree().get_nodes_in_group("zombies")
	if zombies.is_empty():
		return "THREAT  NONE"

	var player_node: Node3D = player as Node3D
	if player_node == null:
		return "THREAT  UNKNOWN"
	var nearest_zombie: Node3D
	var nearest_distance: float = INF
	var living_zombie_count: int = 0
	for candidate in zombies:
		if not is_instance_valid(candidate):
			continue
		if bool(candidate.get("is_dead")):
			continue
		living_zombie_count += 1
		if not (candidate is Node3D):
			continue
		var distance: float = player_node.global_position.distance_to(candidate.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_zombie = candidate as Node3D

	if living_zombie_count == 0:
		return "THREAT  CLEARED"
	if not is_instance_valid(nearest_zombie):
		return "THREAT  ACTIVE"
	return "ZOMBIE  %d / %d" % [
		int(nearest_zombie.get("health")),
		int(nearest_zombie.get("max_health"))
	]
