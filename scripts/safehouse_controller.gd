extends Node3D
## Lightweight safehouse interaction point.

func _ready() -> void:
	add_to_group("safehouses")


@export var persistent_id: String = "safehouse_main"
@export_range(0, 1, 1) var progress_level: int = 0
const MAX_PROGRESS_LEVEL: int = 1
const SCRAP_UPGRADE_COST: int = 3


func interact(player: Node3D) -> void:
	if not is_instance_valid(player):
		return
	SessionController.complete_at_safehouse()
	if SaveManager.save_game(player):
		player.set("interaction_message", "SAFEHOUSE  •  GAME SAVED")
		if SessionController.objective_completed:
			player.set("interaction_message", "SUPPLY RUN COMPLETE  •  GAME SAVED")
	else:
		player.set("interaction_message", "SAVE FAILED  •  CHECK STORAGE")


func upgrade(player: Node3D) -> bool:
	if not is_instance_valid(player):
		return false
	if progress_level >= MAX_PROGRESS_LEVEL:
		player.set("interaction_message", "SAFEHOUSE ALREADY SECURED")
		return false
	if not InventoryManager.remove_item(&"scrap", SCRAP_UPGRADE_COST):
		player.set("interaction_message", "NEED 3 SCRAP TO UPGRADE")
		return false
	progress_level += 1
	if SaveManager.save_game(player):
		player.set("interaction_message", "SAFEHOUSE UPGRADED  •  SAVED")
	else:
		player.set("interaction_message", "SAFEHOUSE UPGRADED  •  SAVE FAILED")
	return true


func restore_progress(value: int) -> void:
	progress_level = clampi(value, 0, MAX_PROGRESS_LEVEL)
