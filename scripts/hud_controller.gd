extends CanvasLayer
## Minimal HUD that reads the player's current health value.

@export var player_path: NodePath = NodePath("../Player")

@onready var health_label: Label = $HealthLabel
var player: Node


func _ready() -> void:
	player = get_node_or_null(player_path)
	_refresh_health()


func _process(_delta: float) -> void:
	_refresh_health()


func _refresh_health() -> void:
	if not is_instance_valid(player):
		return
	var current_health: int = int(player.get("health"))
	health_label.text = "HEALTH  %d / 100" % current_health
