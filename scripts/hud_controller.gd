extends CanvasLayer
## Minimal HUD for health, survival stats and contextual interaction feedback.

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
	status_label.text = "HEALTH  %d / 100     HUNGER  %d     THIRST  %d\n%s" % [
		current_health,
		current_hunger,
		current_thirst,
		message
	]
