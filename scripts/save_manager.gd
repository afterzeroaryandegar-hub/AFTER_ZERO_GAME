extends Node
## Versioned offline save with atomic replacement, backup recovery and MVP world state.

const SAVE_VERSION: int = 4
const SAVE_PATH: String = "user://after_zero_save.json"
const TEMP_PATH: String = "user://after_zero_save.tmp"
const BACKUP_PATH: String = "user://after_zero_save.bak"


func save_game(player: Node3D) -> bool:
	if not is_instance_valid(player) or int(player.get("health")) <= 0:
		return false

	var searched_containers: Dictionary = {}
	for container in get_tree().get_nodes_in_group("searchable_containers"):
		if not is_instance_valid(container):
			continue
		var identity: String = str(container.get("persistent_id"))
		if not identity.is_empty():
			searched_containers[identity] = bool(container.get("searched"))

	var safehouse_level: int = 0
	var safehouses: Array[Node] = get_tree().get_nodes_in_group("safehouses")
	if not safehouses.is_empty():
		safehouse_level = clampi(int(safehouses[0].get("progress_level")), 0, 1)

	var collected_pickups: Dictionary = {}
	for pickup in get_tree().get_nodes_in_group("scavenge_pickups"):
		if not is_instance_valid(pickup):
			continue
		var pickup_id: String = str(pickup.get("persistent_id"))
		if not pickup_id.is_empty():
			collected_pickups[pickup_id] = bool(pickup.get("collected"))

	var zombie_states: Dictionary = {}
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(zombie):
			continue
		var zombie_id: String = str(zombie.get("persistent_id"))
		if not zombie_id.is_empty():
			zombie_states[zombie_id] = {
				"health": int(zombie.get("health")),
				"is_dead": bool(zombie.get("is_dead"))
			}

	var payload := {
		"version": SAVE_VERSION,
		"health": clampf(float(player.get("health")), 1.0, 100.0),
		"hunger": clampf(float(player.get("hunger")), 0.0, 100.0),
		"thirst": clampf(float(player.get("thirst")), 0.0, 100.0),
		"player_position": [
			player.global_position.x,
			player.global_position.y,
			player.global_position.z
		],
		"inventory": InventoryManager.snapshot(),
		"searched_containers": searched_containers,
		"collected_pickups": collected_pickups,
		"zombies": zombie_states,
		"safehouse_level": safehouse_level,
		"objective_completed": SessionController.objective_completed
	}

	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: unable to open temporary save file.")
		return false
	file.store_string(JSON.stringify(payload))
	file.flush()
	file.close()

	var save_absolute := ProjectSettings.globalize_path(SAVE_PATH)
	var temp_absolute := ProjectSettings.globalize_path(TEMP_PATH)
	var backup_absolute := ProjectSettings.globalize_path(BACKUP_PATH)
	var moved_old_save := false
	if FileAccess.file_exists(SAVE_PATH):
		if FileAccess.file_exists(BACKUP_PATH):
			var remove_backup_error := DirAccess.remove_absolute(backup_absolute)
			if remove_backup_error != OK:
				push_error("SaveManager: unable to remove previous backup.")
				return false
		var backup_error := DirAccess.rename_absolute(save_absolute, backup_absolute)
		if backup_error != OK:
			push_error("SaveManager: unable to rotate previous save.")
			return false
		moved_old_save = true

	var write_error := DirAccess.rename_absolute(temp_absolute, save_absolute)
	if write_error != OK:
		if moved_old_save:
			DirAccess.rename_absolute(backup_absolute, save_absolute)
		push_error("SaveManager: unable to finalize save file.")
		return false
	return true


func load_game(player: Node3D) -> bool:
	if not is_instance_valid(player):
		return false
	var payload: Variant = _read_payload(SAVE_PATH)
	if not _is_compatible_payload(payload):
		payload = _read_payload(BACKUP_PATH)
	if not _is_compatible_payload(payload):
		push_warning("SaveManager: no compatible primary or backup save was found.")
		return false

	var data: Dictionary = payload
	var position_data: Array = data.get("player_position", [])
	player.set("health", clampf(float(data.get("health", 100.0)), 0.0, 100.0))
	player.set("hunger", clampf(float(data.get("hunger", 100.0)), 0.0, 100.0))
	player.set("thirst", clampf(float(data.get("thirst", 100.0)), 0.0, 100.0))
	player.global_position = Vector3(
		float(position_data[0]),
		float(position_data[1]),
		float(position_data[2])
	)
	call_deferred("_restore_world_state", data)
	return true


func _restore_world_state(data: Dictionary) -> void:
	var version: int = int(data.get("version", 1))
	if version >= 2:
		InventoryManager.restore_snapshot(data.get("inventory", {}))
		SessionController.objective_completed = bool(data.get("objective_completed", false))
		var searched: Dictionary = data.get("searched_containers", {})
		for container in get_tree().get_nodes_in_group("searchable_containers"):
			var identity: String = str(container.get("persistent_id"))
			container.call("restore_searched", bool(searched.get(identity, false)))
		if version >= 3:
			var collected_pickups: Dictionary = data.get("collected_pickups", {})
			for pickup in get_tree().get_nodes_in_group("scavenge_pickups"):
				var pickup_id: String = str(pickup.get("persistent_id"))
				pickup.call("restore_collected", bool(collected_pickups.get(pickup_id, false)))
		else:
			for pickup in get_tree().get_nodes_in_group("scavenge_pickups"):
				pickup.call("restore_collected", false)
		if version >= 4:
			var zombie_states: Dictionary = data.get("zombies", {})
			for zombie in get_tree().get_nodes_in_group("zombies"):
				var zombie_id: String = str(zombie.get("persistent_id"))
				if zombie_states.has(zombie_id):
					var state: Dictionary = zombie_states[zombie_id]
					zombie.call("restore_state", int(state.get("health", 0)), bool(state.get("is_dead", false)))
		var safehouses: Array[Node] = get_tree().get_nodes_in_group("safehouses")
		if not safehouses.is_empty():
			safehouses[0].call("restore_progress", int(data.get("safehouse_level", 0)))
	else:
		InventoryManager.clear()
		SessionController.objective_completed = false
		for container in get_tree().get_nodes_in_group("searchable_containers"):
			container.call("restore_searched", false)
		for pickup in get_tree().get_nodes_in_group("scavenge_pickups"):
			pickup.call("restore_collected", false)
		for safehouse in get_tree().get_nodes_in_group("safehouses"):
			safehouse.call("restore_progress", 0)


func clear_save_data() -> void:
	for path in [SAVE_PATH, TEMP_PATH, BACKUP_PATH]:
		if FileAccess.file_exists(path):
			var error: int = DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
			if error != OK:
				push_warning("SaveManager: unable to remove save artifact: " + path)


func _read_payload(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		return null
	return parsed


func _is_compatible_payload(payload: Variant) -> bool:
	if not (payload is Dictionary):
		return false
	var data: Dictionary = payload
	var version: int = int(data.get("version", -1))
	if version not in [1, 2, 3, SAVE_VERSION]:
		return false
	for key in ["health", "hunger", "thirst"]:
		var value: Variant = data.get(key)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
			return false
		if float(value) < 0.0 or float(value) > 100.0:
			return false

	var position_data: Variant = data.get("player_position", [])
	if not (position_data is Array) or position_data.size() != 3:
		return false
	for coordinate in position_data:
		if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT]:
			return false

	if version >= 2:
		if not InventoryManager.is_valid_snapshot(data.get("inventory", null)):
			return false
		var searched: Variant = data.get("searched_containers", null)
		if not (searched is Dictionary):
			return false
		for identity in searched.keys():
			if String(identity).is_empty() or typeof(searched[identity]) != TYPE_BOOL:
				return false
		if version >= 3:
			var collected: Variant = data.get("collected_pickups", null)
			if not (collected is Dictionary):
				return false
			for pickup_id in collected.keys():
				if String(pickup_id).is_empty() or typeof(collected[pickup_id]) != TYPE_BOOL:
					return false
		if version >= 4:
			var zombies: Variant = data.get("zombies", null)
			if not (zombies is Dictionary):
				return false
			for zombie_id in zombies.keys():
				if String(zombie_id).is_empty() or not (zombies[zombie_id] is Dictionary):
					return false
				var zombie_state: Dictionary = zombies[zombie_id]
				var zombie_health: Variant = zombie_state.get("health", null)
				if typeof(zombie_health) != TYPE_INT or int(zombie_health) < 0 or int(zombie_health) > 100:
					return false
				if typeof(zombie_state.get("is_dead", null)) != TYPE_BOOL:
					return false
		var level: Variant = data.get("safehouse_level", null)
		if typeof(level) != TYPE_INT or int(level) < 0 or int(level) > 1:
			return false
		if typeof(data.get("objective_completed", null)) != TYPE_BOOL:
			return false
	return true
