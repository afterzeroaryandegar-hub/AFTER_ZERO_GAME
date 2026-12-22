extends Node3D
## Lightweight safehouse interaction point.

func _ready() -> void:
	add_to_group("safehouses")


func interact(player: Node3D) -> void:
	if not is_instance_valid(player):
		return

	if SaveManager.save_game(player):
		player.set("interaction_message", "SAFEHOUSE  •  GAME SAVED")
	else:
		player.set("interaction_message", "SAVE FAILED  •  CHECK STORAGE")
