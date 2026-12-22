extends Node
## Versioned local save system with a temporary write and backup fallback.

const SAVE_VERSION: int = 1
const SAVE_PATH: String = "user://after_zero_save.json"
const TEMP_PATH: String = "user://after_zero_save.tmp"
const BACKUP_PATH: String = "user://after_zero_save.bak"


func save_game(player: Node3D) -> bool:
	if not is_instance_valid(player) or int(player.get("health")) <= 0:
		return false

	var payload := {
		"version": SAVE_VERSION,
		"health": int(player.get("health")),
		"hunger": float(player.get("hunger")),
		"thirst": float(player.get("thirst")),
		"player_position": [
			player.global_position.x,
			player.global_position.y,
			player.global_position.z
		]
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

	player.set("health", clampi(int(data.get("health", 100)), 0, 100))
	player.set("hunger", clampf(float(data.get("hunger", 100.0)), 0.0, 100.0))
	player.set("thirst", clampf(float(data.get("thirst", 100.0)), 0.0, 100.0))
	player.global_position = Vector3(
		float(position_data[0]),
		float(position_data[1]),
		float(position_data[2])
	)
	return true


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
	if int(data.get("version", -1)) != SAVE_VERSION:
		return false
	for key in ["health", "hunger", "thirst"]:
		var value: Variant = data.get(key)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
			return false

	var position_data: Variant = data.get("player_position", [])
	if not (position_data is Array) or position_data.size() != 3:
		return false
	for coordinate in position_data:
		if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT]:
			return false
	return true
