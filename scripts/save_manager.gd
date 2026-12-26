extends Node
## Versioned offline save with ordered v1-v8 migration, canonical integrity envelope and atomic replacement.

const SAVE_VERSION: int = 8
const SAVE_PATH: String = "user://after_zero_save.json"
const TEMP_PATH: String = "user://after_zero_save.tmp"
const BACKUP_PATH: String = "user://after_zero_save.bak"

var _test_failure_after_participant: StringName = &""
var _test_force_rollback_failure: bool = false


func save_game(player: Node3D) -> bool:
	if not WorldSessionCoordinator.begin_snapshot():
		return false
	var saved: bool = _save_game_quiesced(player)
	WorldSessionCoordinator.end_snapshot()
	return saved


func _save_game_quiesced(player: Node3D) -> bool:
	if not is_instance_valid(player) or float(player.get("health")) <= 0.0:
		return false
	var world_snapshot: Dictionary = WorldSessionCoordinator.capture_world_persistence_snapshot()
	if not world_snapshot.get("ok", false):
		push_error("SaveManager: active P2 world is not snapshot-ready.")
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
		safehouse_level = clampi(int(safehouses[0].get("progress_level")), 0, 2)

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
		"p2_world_snapshot": str(world_snapshot.get("snapshot", "")),
		"health": clampf(float(player.get("health")), 1.0, 100.0),
		"p1_health_authority": HealthAuthority.snapshot(),
		"hunger": clampf(float(player.get("hunger")), 0.0, 100.0),
		"thirst": clampf(float(player.get("thirst")), 0.0, 100.0),
		"player_position": [player.global_position.x, player.global_position.y, player.global_position.z],
		"inventory": InventoryManager.snapshot(),
		"searched_containers": searched_containers,
		"collected_pickups": collected_pickups,
		"zombies": zombie_states,
		"safehouse_level": safehouse_level,
		"objective_completed": SessionController.objective_completed,
		"simulation_time_usec": SimulationClock.simulation_time_usec,
		"pending_simulation_usec": SimulationClock.pending_simulation_usec,
		"simulation_step_remainder_usec": SimulationClock.simulation_step_remainder_usec,
		"p1_survival": SurvivalState.snapshot(),
		"p1_injuries": InjurySystem.snapshot(),
		"p1_zombie_infection": ZombieInfectionSystem.snapshot(),
		"p1_treatments": TreatmentSystem.treatments.duplicate(true),
		"p1_medical": {
			"facility_level": TreatmentSystem.facility_level,
			"doctor_present": TreatmentSystem.doctor_present
		}
	}

	if not _is_compatible_payload(payload):
		push_error("SaveManager: generated save payload failed v8 validation.")
		return false

	var file := FileAccess.open(TEMP_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: unable to open temporary save file.")
		return false
	var save_artifact: Dictionary = _build_integrity_envelope(payload)
	if save_artifact.is_empty():
		file.close()
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))
		push_error("SaveManager: unable to build canonical integrity envelope.")
		return false
	var serialized_payload: String = str(save_artifact["serialized"])
	file.store_string(serialized_payload)
	file.flush()
	file.close()

	# Reopen the temporary artifact and verify exact bytes plus parse/schema validity
	# before rotating the last-known-good save.
	var verify_file := FileAccess.open(TEMP_PATH, FileAccess.READ)
	if verify_file == null:
		push_error("SaveManager: unable to reopen temporary save for verification.")
		return false
	var verified_text: String = verify_file.get_as_text()
	verify_file.close()
	if verified_text != serialized_payload:
		push_error("SaveManager: temporary save read-back differs from serialized snapshot.")
		return false
	var verified_payload: Variant = _decode_save_artifact(verified_text)
	if not _is_compatible_payload(verified_payload):
		push_error("SaveManager: reopened temporary save failed schema validation.")
		return false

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
	var data: Variant = _read_normalized_payload(SAVE_PATH)
	if data == null:
		data = _read_normalized_payload(BACKUP_PATH)
	if data == null:
		push_warning("SaveManager: no compatible primary or backup save was found.")
		return false

	# Validate the complete candidate before entering the live-state barrier.
	if not _is_compatible_payload(data):
		return false
	var generation: int = WorldSessionCoordinator.begin_restore()
	if generation < 0:
		return false
	if not WorldSessionCoordinator.advance_restore(generation, WorldSessionCoordinator.Lifecycle.NORMALIZING):
		WorldSessionCoordinator.abort_restore(generation)
		return false
	if not WorldSessionCoordinator.advance_restore(generation, WorldSessionCoordinator.Lifecycle.VALIDATING):
		WorldSessionCoordinator.abort_restore(generation)
		return false
	if not WorldSessionCoordinator.advance_restore(generation, WorldSessionCoordinator.Lifecycle.PREPARING):
		WorldSessionCoordinator.abort_restore(generation)
		return false

	# Prepare every participant and resolve all world-node adapters before COMMITTING.
	# This phase is pure: it copies candidate data and validates the complete target set.
	var prepared: Dictionary = _prepare_restore_plan(data)
	if prepared.is_empty():
		WorldSessionCoordinator.abort_restore(generation)
		return false

	# Capture the prior state while still in PREPARING. A checkpoint failure must not
	# be misclassified as a partial commit or force the session into NO_ACTIVE_WORLD.
	var prior: Dictionary = _capture_live_restore_state(player)
	if prior.is_empty():
		WorldSessionCoordinator.abort_restore(generation)
		return false
	if not WorldSessionCoordinator.advance_restore(generation, WorldSessionCoordinator.Lifecycle.COMMITTING):
		WorldSessionCoordinator.abort_restore(generation)
		return false

	data = prepared["payload"]
	# The world store is the first P2 participant in the dependency order; publish it
	# only after every participant has prepared and the prior-state checkpoint exists.
	if not WorldSessionCoordinator.commit_world_persistence_restore(prepared["world_persistence"]):
		_rollback_restore(generation, prior, player)
		return false
	if _should_inject_commit_failure(&"world_persistence"):
		return _rollback_and_fail(generation, prior, player)
	# Candidate validators have passed. Commit synchronously while gameplay is gated.
	if not SimulationClock.commit_prepared_restore(prepared["participants"]["simulation_clock"]):
		_rollback_restore(generation, prior, player)
		return false
	SimulationClock.set_simulation_enabled(false)
	if _should_inject_commit_failure(&"simulation_clock"):
		return _rollback_and_fail(generation, prior, player)
	if not HealthAuthority.commit_prepared_restore(prepared["participants"]["health_authority"]):
		_rollback_restore(generation, prior, player)
		return false
	if _should_inject_commit_failure(&"health_authority"):
		return _rollback_and_fail(generation, prior, player)
	if not SurvivalState.commit_prepared_restore(prepared["participants"]["survival_state"]):
		_rollback_restore(generation, prior, player)
		return false
	if _should_inject_commit_failure(&"survival_state"):
		return _rollback_and_fail(generation, prior, player)
	if not InjurySystem.commit_prepared_restore(prepared["participants"]["injury_system"]):
		_rollback_restore(generation, prior, player)
		return false
	if _should_inject_commit_failure(&"injury_system"):
		return _rollback_and_fail(generation, prior, player)
	if not ZombieInfectionSystem.commit_prepared_restore(prepared["participants"]["zombie_infection_system"]):
		_rollback_restore(generation, prior, player)
		return false
	if _should_inject_commit_failure(&"zombie_infection_system"):
		return _rollback_and_fail(generation, prior, player)
	if not TreatmentSystem.commit_prepared_medical_restore(prepared["participants"]["treatment_medical"]):
		_rollback_restore(generation, prior, player)
		return false
	if _should_inject_commit_failure(&"treatment_medical"):
		return _rollback_and_fail(generation, prior, player)
	if not TreatmentSystem.commit_prepared_treatments_restore(prepared["participants"]["treatments"]):
		_rollback_restore(generation, prior, player)
		return false
	if _should_inject_commit_failure(&"treatments"):
		return _rollback_and_fail(generation, prior, player)
	if not InventoryManager.commit_prepared_restore(prepared["participants"]["inventory_manager"]):
		_rollback_restore(generation, prior, player)
		return false
	if _should_inject_commit_failure(&"inventory"):
		return _rollback_and_fail(generation, prior, player)
	if not _commit_prepared_world_state(prepared["world_nodes"], data):
		_rollback_restore(generation, prior, player)
		return false
	# Safehouse progress restoration refreshes derived medical support. The saved
	# medical participant is authoritative for this load, so reapply it after the
	# world-node adapters have finished restoring their derived state.
	if not TreatmentSystem.commit_prepared_medical_restore(prepared["participants"]["treatment_medical"]):
		_rollback_restore(generation, prior, player)
		return false
	if _should_inject_commit_failure(&"world_state"):
		return _rollback_and_fail(generation, prior, player)

	player.set("hunger", float(data["hunger"]))
	player.set("thirst", float(data["thirst"]))
	var position_data: Array = data["player_position"]
	player.global_position = Vector3(float(position_data[0]), float(position_data[1]), float(position_data[2]))
	if _should_inject_commit_failure(&"player_state"):
		return _rollback_and_fail(generation, prior, player)
	if not WorldSessionCoordinator.complete_restore(generation):
		_rollback_restore(generation, prior, player)
		return false
	return true


func _should_inject_commit_failure(participant: StringName) -> bool:
	if not OS.is_debug_build() or _test_failure_after_participant != participant:
		return false
	_test_failure_after_participant = &""
	return true


func _rollback_and_fail(generation: int, prior: Dictionary, player: Node3D) -> bool:
	_rollback_restore(generation, prior, player)
	return false


func _capture_live_restore_state(player: Node3D) -> Dictionary:
	if not is_instance_valid(player):
		return {}
	var searched: Dictionary = {}
	for node in get_tree().get_nodes_in_group("searchable_containers"):
		if is_instance_valid(node):
			var identity: String = str(node.get("persistent_id"))
			if not identity.is_empty(): searched[identity] = bool(node.get("searched"))
	var pickups: Dictionary = {}
	for node in get_tree().get_nodes_in_group("scavenge_pickups"):
		if is_instance_valid(node):
			var identity: String = str(node.get("persistent_id"))
			if not identity.is_empty(): pickups[identity] = bool(node.get("collected"))
	var zombies: Dictionary = {}
	for node in get_tree().get_nodes_in_group("zombies"):
		if is_instance_valid(node):
			var identity: String = str(node.get("persistent_id"))
			if not identity.is_empty(): zombies[identity] = {"health": int(node.get("health")), "is_dead": bool(node.get("is_dead"))}
	var safehouse_level: int = 0
	var safehouses: Array[Node] = get_tree().get_nodes_in_group("safehouses")
	if not safehouses.is_empty(): safehouse_level = int(safehouses[0].get("progress_level"))
	var clock: Dictionary = SimulationClock.snapshot()
	return {
		"version": SAVE_VERSION, "health": HealthAuthority.current_health,
		"hunger": float(player.get("hunger")), "thirst": float(player.get("thirst")),
		"player_position": [player.global_position.x, player.global_position.y, player.global_position.z],
		"simulation_time_usec": clock["simulation_time_usec"],
		"pending_simulation_usec": clock["pending_simulation_usec"],
		"simulation_step_remainder_usec": clock["simulation_step_remainder_usec"],
		"clock_snapshot": clock,
		"p1_health_authority": HealthAuthority.snapshot(), "p1_survival": SurvivalState.snapshot(),
		"p1_injuries": InjurySystem.snapshot(), "p1_zombie_infection": ZombieInfectionSystem.snapshot(),
		"p1_treatments": TreatmentSystem.treatments.duplicate(true),
		"p1_medical": {"facility_level": TreatmentSystem.facility_level, "doctor_present": TreatmentSystem.doctor_present},
		"inventory": InventoryManager.snapshot(), "objective_completed": SessionController.objective_completed,
		"searched_containers": searched, "collected_pickups": pickups, "zombies": zombies,
		"safehouse_level": safehouse_level,
		"world_persistence_checkpoint": WorldSessionCoordinator.capture_world_persistence_checkpoint()
	}


func _rollback_restore(generation: int, prior: Dictionary, player: Node3D) -> void:
	var clock_was_enabled: bool = bool(prior["clock_snapshot"]["simulation_enabled"])
	# Candidate-state notifications must not escape after rollback; only restored-state
	# notifications are retained for publication when rollback reactivates the world.
	WorldSessionCoordinator.discard_pending_notifications()
	var ok: bool = true
	# Roll back in reverse commit order; restore the clock last.
	ok = _restore_world_state(prior) and ok
	ok = InventoryManager.restore_snapshot(prior["inventory"]) and ok
	ok = TreatmentSystem.restore_treatments(prior["p1_treatments"]) and ok
	ok = TreatmentSystem.restore_medical_state(prior["p1_medical"]) and ok
	ok = ZombieInfectionSystem.restore_snapshot(prior["p1_zombie_infection"]) and ok
	ok = InjurySystem.restore_snapshot(prior["p1_injuries"]) and ok
	ok = SurvivalState.restore_snapshot(prior["p1_survival"]) and ok
	ok = HealthAuthority.restore_snapshot(prior["p1_health_authority"]) and ok
	if is_instance_valid(player):
		player.set("hunger", float(prior["hunger"]))
		player.set("thirst", float(prior["thirst"]))
		var p: Array = prior["player_position"]
		player.global_position = Vector3(float(p[0]), float(p[1]), float(p[2]))
	ok = WorldSessionCoordinator.restore_world_persistence_checkpoint(prior["world_persistence_checkpoint"]) and ok
	ok = SimulationClock.restore_snapshot(prior["clock_snapshot"]) and ok
	if _test_force_rollback_failure and OS.is_debug_build():
		_test_force_rollback_failure = false
		ok = false
	ok = WorldSessionCoordinator.complete_rollback(generation, ok, clock_was_enabled) and ok
	if not ok:
		push_error("SaveManager: restore rollback failed; world remains inactive and clock stays disabled.")


func _prepare_restore_plan(data: Dictionary) -> Dictionary:
	if not _is_compatible_payload(data):
		return {}
	var payload: Dictionary = data.duplicate(true)
	var world_persistence_plan: Dictionary = WorldSessionCoordinator.prepare_world_persistence_restore(
		str(payload.get("p2_world_snapshot", "")),
		"",
		[]
	)
	if not world_persistence_plan.get("ok", false):
		return {}
	var clock_candidate: Dictionary = SimulationClock.snapshot()
	clock_candidate["simulation_time_usec"] = int(payload["simulation_time_usec"])
	clock_candidate["pending_simulation_usec"] = int(payload["pending_simulation_usec"])
	clock_candidate["simulation_step_remainder_usec"] = int(payload["simulation_step_remainder_usec"])
	clock_candidate["sleep_rest_mode"] = false
	clock_candidate["simulation_enabled"] = false
	clock_candidate["emergency_pause_active"] = false
	var participants := {
		"simulation_clock": SimulationClock.prepare_restore(clock_candidate),
		"health_authority": HealthAuthority.prepare_restore(payload["p1_health_authority"]),
		"survival_state": SurvivalState.prepare_restore(payload["p1_survival"]),
		"injury_system": InjurySystem.prepare_restore(payload["p1_injuries"]),
		"zombie_infection_system": ZombieInfectionSystem.prepare_restore(payload["p1_zombie_infection"]),
		"treatment_medical": TreatmentSystem.prepare_medical_restore(payload["p1_medical"]),
		"treatments": TreatmentSystem.prepare_treatments_restore(payload["p1_treatments"]),
		"inventory_manager": InventoryManager.prepare_restore(payload["inventory"])
	}
	for participant in participants.values():
		if not (participant is Dictionary) or participant.is_empty():
			return {}
	var world_nodes := {
		"searchable_containers": [],
		"scavenge_pickups": [],
		"contaminated_water_sources": [],
		"zombies": [],
		"safehouses": []
	}
	var requirements := {
		"searchable_containers": &"restore_searched",
		"scavenge_pickups": &"restore_collected",
		"contaminated_water_sources": &"restore_consumed",
		"zombies": &"restore_state",
		"safehouses": &"restore_progress"
	}
	for group_name in requirements.keys():
		var seen_ids: Dictionary = {}
		for node in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(node) or not node.has_method(requirements[group_name]):
				return {}
			var identity: String = str(node.get("persistent_id"))
			if identity.is_empty() or seen_ids.has(identity):
				return {}
			seen_ids[identity] = true
			world_nodes[group_name].append({"node": node, "id": identity})
	if world_nodes["safehouses"].size() > 1:
		return {}
	return {"payload": payload, "participants": participants, "world_nodes": world_nodes, "world_persistence": world_persistence_plan}


func _commit_prepared_world_state(world_nodes: Dictionary, data: Dictionary) -> bool:
	SessionController.objective_completed = bool(data["objective_completed"])
	var searched: Dictionary = data["searched_containers"]
	for entry in world_nodes["searchable_containers"]:
		var node: Node = entry["node"]
		if not is_instance_valid(node):
			return false
		node.call("restore_searched", bool(searched.get(str(entry["id"]), false)))
	var collected: Dictionary = data["collected_pickups"]
	print("PICKUP_COMMIT_DIAG: payload=%s nodes=%s" % [str(collected), str(world_nodes["scavenge_pickups"].map(func(entry): return str(entry["id"])))])
	for entry in world_nodes["scavenge_pickups"]:
		var node: Node = entry["node"]
		if not is_instance_valid(node):
			return false
		node.call("restore_collected", bool(collected.get(str(entry["id"]), false)))
	var exposure_events: Dictionary = data["p1_survival"]["illness_exposure_events"]
	for entry in world_nodes["contaminated_water_sources"]:
		var node: Node = entry["node"]
		if not is_instance_valid(node):
			return false
		node.call("restore_consumed", exposure_events.has(str(entry["id"])))
	var zombie_states: Dictionary = data["zombies"]
	for entry in world_nodes["zombies"]:
		var node: Node = entry["node"]
		if not is_instance_valid(node):
			return false
		var identity: String = str(entry["id"])
		if zombie_states.has(identity):
			var state: Dictionary = zombie_states[identity]
			node.call("restore_state", int(state.get("health", 0)), bool(state.get("is_dead", false)))
	if not world_nodes["safehouses"].is_empty():
		var safehouse: Node = world_nodes["safehouses"][0]["node"]
		if not is_instance_valid(safehouse):
			return false
		safehouse.call("restore_progress", int(data["safehouse_level"]))
	return true


func _restore_world_state(data: Dictionary) -> bool:
	SessionController.objective_completed = bool(data["objective_completed"])

	var searched: Dictionary = data["searched_containers"]
	for container in get_tree().get_nodes_in_group("searchable_containers"):
		if not is_instance_valid(container) or not container.has_method("restore_searched"):
			return false
		var identity: String = str(container.get("persistent_id"))
		container.call("restore_searched", bool(searched.get(identity, false)))

	var collected_pickups: Dictionary = data["collected_pickups"]
	for pickup in get_tree().get_nodes_in_group("scavenge_pickups"):
		if not is_instance_valid(pickup) or not pickup.has_method("restore_collected"):
			return false
		var pickup_id: String = str(pickup.get("persistent_id"))
		pickup.call("restore_collected", bool(collected_pickups.get(pickup_id, false)))

	var exposure_events: Dictionary = data["p1_survival"]["illness_exposure_events"]
	for source in get_tree().get_nodes_in_group("contaminated_water_sources"):
		if not is_instance_valid(source) or not source.has_method("restore_consumed"):
			return false
		var source_id: String = str(source.get("persistent_id"))
		source.call("restore_consumed", exposure_events.has(source_id))

	var zombie_states: Dictionary = data["zombies"]
	for zombie in get_tree().get_nodes_in_group("zombies"):
		if not is_instance_valid(zombie) or not zombie.has_method("restore_state"):
			return false
		var zombie_id: String = str(zombie.get("persistent_id"))
		if zombie_states.has(zombie_id):
			var state: Dictionary = zombie_states[zombie_id]
			zombie.call("restore_state", int(state.get("health", 0)), bool(state.get("is_dead", false)))

	var safehouses: Array[Node] = get_tree().get_nodes_in_group("safehouses")
	if not safehouses.is_empty():
		if not is_instance_valid(safehouses[0]) or not safehouses[0].has_method("restore_progress"):
			return false
		safehouses[0].call("restore_progress", int(data["safehouse_level"]))
	return true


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
	var raw_text: String = file.get_as_text()
	file.close()
	return _decode_save_artifact(raw_text)


func _decode_save_artifact(raw_text: String) -> Variant:
	print("SAVE_DECODE_DIAG: begin bytes=%d" % raw_text.to_utf8_buffer().size())
	var parsed: Variant = _parse_json_preserving_integers(raw_text)
	if not (parsed is Dictionary):
		return _decode_diagnostic_fail("D01")
	if not parsed.has("format"):
		return _normalize_legacy_payload(parsed)
	if str(parsed.get("format", "")) != "AFZERO_SAVE_ENVELOPE":
		return _decode_diagnostic_fail("D02")
	# Accept both the exact-integer canonical format and older envelopes written
	# by JSON.stringify, which encoded integral values as floating-point tokens.
	var uses_legacy_envelope_encoding: bool = typeof(parsed.get("envelope_version", null)) == TYPE_FLOAT
	if parsed.size() != 10:
		return _decode_diagnostic_fail("D03")
	if uses_legacy_envelope_encoding:
		if _legacy_canonical_json(parsed) != raw_text and _canonical_json(parsed) != raw_text:
			return _decode_diagnostic_fail("D04")
	elif _canonical_json(parsed) != raw_text:
		return _decode_diagnostic_fail("D05")
	for key in ["envelope_version", "record_schema_version", "record_revision", "record_length"]:
		var numeric_value: Variant = parsed.get(key, null)
		if typeof(numeric_value) == TYPE_FLOAT:
			if not is_finite(float(numeric_value)) or float(numeric_value) != floor(float(numeric_value)) or absf(float(numeric_value)) > 9_007_199_254_740_991.0:
				return _decode_diagnostic_fail("D06")
			parsed[key] = int(numeric_value)
		elif typeof(numeric_value) != TYPE_INT:
			return _decode_diagnostic_fail("D07")
	if int(parsed["envelope_version"]) != 1:
		return _decode_diagnostic_fail("D08")
	if str(parsed.get("record_type", "")) != "session_snapshot" or str(parsed.get("record_key", "")) != "active_session":
		return _decode_diagnostic_fail("D09")
	if int(parsed.get("record_schema_version", -1)) not in [6, 7, SAVE_VERSION] or int(parsed.get("record_revision", -1)) != 0:
		return _decode_diagnostic_fail("D10")
	var record_bytes_text: Variant = parsed.get("record_bytes", null)
	if typeof(record_bytes_text) != TYPE_STRING:
		return _decode_diagnostic_fail("D11")
	var record_bytes: PackedByteArray = str(record_bytes_text).to_utf8_buffer()
	if int(parsed["record_length"]) != record_bytes.size():
		return _decode_diagnostic_fail("D12")
	var record_hash: String = _sha256_hex(record_bytes)
	if record_hash.is_empty() or str(parsed.get("record_sha256", "")) != record_hash:
		return _decode_diagnostic_fail("D13")
	var inventory_entry := {
		"record_type": "session_snapshot",
		"stable_record_key": "active_session",
		"schema_version": int(parsed["record_schema_version"]),
		"byte_length": record_bytes.size(),
		"revision": 0,
		"sha256": record_hash
	}
	var manifest_header := {
		"format": "AFZERO_SAVE_ENVELOPE",
		"envelope_version": 1,
		"records": [inventory_entry]
	}
	var expected_root: String = _sha256_hex(_canonical_json(manifest_header).to_utf8_buffer())
	var legacy_expected_root: String = _sha256_hex(_legacy_canonical_json(manifest_header).to_utf8_buffer())
	var expected_manifest_root: String = legacy_expected_root if uses_legacy_envelope_encoding else expected_root
	if str(parsed.get("manifest_root", "")) != expected_manifest_root:
		return _decode_diagnostic_fail("D14")
	var payload: Variant = _parse_json_preserving_integers(str(record_bytes_text))
	if not (payload is Dictionary):
		return _decode_diagnostic_fail("D15")
	var uses_legacy_payload_encoding: bool = typeof(payload.get("version", null)) == TYPE_FLOAT
	# The record hash and byte length above authenticate the exact stored text.
	# Re-serializing parsed floats can change their decimal spelling by one ULP,
	# so textual canonical equality would reject valid current-format save records.
	if uses_legacy_payload_encoding:
		if _legacy_canonical_json(payload) != str(record_bytes_text) and _canonical_json(payload) != str(record_bytes_text):
			return _decode_diagnostic_fail("D16")
	if uses_legacy_payload_encoding:
		payload = _normalize_legacy_payload(payload)
	if not (payload is Dictionary) or typeof(payload.get("version", null)) != TYPE_INT:
		return _decode_diagnostic_fail("D18")
	if int(payload["version"]) != int(parsed["record_schema_version"]):
		return _decode_diagnostic_fail("D19")
	print("SAVE_DECODE_DIAG: success version=%s" % str(payload.get("version", null)))
	return payload

func _decode_diagnostic_fail(stage: String) -> Variant:
	print("SAVE_DECODE_DIAG: rejected at " + stage)
	return null


func _log_canonical_mismatch(original_text: String, canonical_text: String) -> void:
	var shared_length: int = mini(original_text.length(), canonical_text.length())
	var first_difference: int = 0
	while first_difference < shared_length and original_text.substr(first_difference, 1) == canonical_text.substr(first_difference, 1):
		first_difference += 1
	var context_start: int = maxi(0, first_difference - 48)
	var original_end: int = mini(original_text.length(), first_difference + 80)
	var canonical_end: int = mini(canonical_text.length(), first_difference + 80)
	var original_context: String = original_text.substr(context_start, original_end - context_start)
	var canonical_context: String = canonical_text.substr(context_start, canonical_end - context_start)
	print("SAVE_CANONICAL_DIFF: original_length=%d canonical_length=%d first_difference=%d" % [original_text.length(), canonical_text.length(), first_difference])
	print("SAVE_CANONICAL_DIFF_ORIGINAL_CONTEXT: " + original_context)
	print("SAVE_CANONICAL_DIFF_REBUILT_CONTEXT: " + canonical_context)

func _build_integrity_envelope(payload: Dictionary) -> Dictionary:
	var record_schema_version: int = int(payload.get("version", -1))
	if record_schema_version not in [6, 7, SAVE_VERSION]:
		return {}
	var canonical_payload: String = _canonical_json(payload)
	if canonical_payload.is_empty():
		return {}
	var record_bytes: PackedByteArray = canonical_payload.to_utf8_buffer()
	var record_hash: String = _sha256_hex(record_bytes)
	if record_hash.is_empty():
		return {}
	var inventory_entry := {
		"record_type": "session_snapshot",
		"stable_record_key": "active_session",
		"schema_version": record_schema_version,
		"byte_length": record_bytes.size(),
		"revision": 0,
		"sha256": record_hash
	}
	var manifest_header := {
		"format": "AFZERO_SAVE_ENVELOPE",
		"envelope_version": 1,
		"records": [inventory_entry]
	}
	var canonical_header: String = _canonical_json(manifest_header)
	if canonical_header.is_empty():
		return {}
	var manifest_root: String = _sha256_hex(canonical_header.to_utf8_buffer())
	if manifest_root.is_empty():
		return {}
	var envelope := {
		"format": "AFZERO_SAVE_ENVELOPE",
		"envelope_version": 1,
		"record_type": "session_snapshot",
		"record_key": "active_session",
		"record_schema_version": record_schema_version,
		"record_revision": 0,
		"record_length": record_bytes.size(),
		"record_sha256": record_hash,
		"manifest_root": manifest_root,
		"record_bytes": canonical_payload
	}
	var serialized_envelope: String = _canonical_json(envelope)
	return {} if serialized_envelope.is_empty() else {"serialized": serialized_envelope}


func _canonical_json(value: Variant) -> String:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_STRING:
			return JSON.stringify(value)
		TYPE_INT:
			# JSON.stringify converts every number to float; emit integers directly
			# so signed 64-bit simulation timestamps remain exact.
			return str(value)
		TYPE_FLOAT:
			if not is_finite(float(value)):
				return ""
			return JSON.stringify(value, "", true, true)
		TYPE_ARRAY:
			var parts: PackedStringArray = PackedStringArray()
			for item in value:
				var encoded: String = _canonical_json(item)
				if encoded.is_empty():
					return ""
				parts.append(encoded)
			return "[" + ",".join(parts) + "]"
		TYPE_DICTIONARY:
			var keys: Array = value.keys()
			for key in keys:
				if typeof(key) != TYPE_STRING:
					return ""
			keys.sort()
			var members: PackedStringArray = PackedStringArray()
			for key in keys:
				var encoded_value: String = _canonical_json(value[key])
				if encoded_value.is_empty():
					return ""
				members.append(JSON.stringify(str(key)) + ":" + encoded_value)
			return "{" + ",".join(members) + "}"
		_:
			return ""


func _legacy_canonical_json(value: Variant) -> String:
	match typeof(value):
		TYPE_NIL, TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING:
			if typeof(value) == TYPE_FLOAT and not is_finite(float(value)):
				return ""
			return JSON.stringify(value)
		TYPE_ARRAY:
			var parts: PackedStringArray = PackedStringArray()
			for item in value:
				var encoded: String = _legacy_canonical_json(item)
				if encoded.is_empty():
					return ""
				parts.append(encoded)
			return "[" + ",".join(parts) + "]"
		TYPE_DICTIONARY:
			var keys: Array = value.keys()
			for key in keys:
				if typeof(key) != TYPE_STRING:
					return ""
			keys.sort()
			var members: PackedStringArray = PackedStringArray()
			for key in keys:
				var encoded_value: String = _legacy_canonical_json(value[key])
				if encoded_value.is_empty():
					return ""
				members.append(JSON.stringify(str(key)) + ":" + encoded_value)
			return "{" + ",".join(members) + "}"
		_:
			return ""


func _normalize_legacy_payload(payload: Dictionary) -> Dictionary:
	# Legacy player health was serialized as a float (for example, 100.0).
	# Normalize integral schema counters without changing this public float field.
	var player_health: Variant = payload.get("health", null)
	var normalized: Variant = _normalize_legacy_integral_floats(payload)
	if not (normalized is Dictionary):
		return {}
	if payload.has("health"):
		normalized["health"] = player_health
	return normalized


func _normalize_legacy_integral_floats(value: Variant) -> Variant:
	match typeof(value):
		TYPE_FLOAT:
			if is_finite(float(value)) and float(value) == floor(float(value)) and absf(float(value)) <= 9_007_199_254_740_991.0:
				return int(value)
			return value
		TYPE_ARRAY:
			var normalized_array: Array = []
			for item in value:
				normalized_array.append(_normalize_legacy_integral_floats(item))
			return normalized_array
		TYPE_DICTIONARY:
			var normalized_dictionary: Dictionary = {}
			for key in value.keys():
				normalized_dictionary[key] = _normalize_legacy_integral_floats(value[key])
			return normalized_dictionary
		_:
			return value

func _parse_json_preserving_integers(source: String) -> Variant:
	# Godot's JSON parser maps all JSON numbers to float. Quote integer tokens
	# outside strings first, then restore them with String -> int64 conversion.
	var marker: String = "__AFZERO_JSON_INT_TOKEN__"
	while source.find(marker) >= 0:
		marker += "_"
	var transformed: String = ""
	var in_string: bool = false
	var escaped: bool = false
	var index: int = 0
	while index < source.length():
		var character: String = source.substr(index, 1)
		if in_string:
			transformed += character
			if escaped:
				escaped = false
			elif character == "\\":
				escaped = true
			elif character == "\"":
				in_string = false
			index += 1
			continue
		if character == "\"":
			in_string = true
			transformed += character
			index += 1
			continue
		if character == "-" or (character >= "0" and character <= "9"):
			var token_end: int = index
			while token_end < source.length():
				var token_character: String = source.substr(token_end, 1)
				if token_character in [" ", "\t", "\n", "\r", ",", "]", "}"]:
					break
				token_end += 1
			var number_token: String = source.substr(index, token_end - index)
			if number_token.contains(".") or number_token.contains("e") or number_token.contains("E"):
				transformed += number_token
			else:
				if not number_token.is_valid_int() or (str(int(number_token)) != number_token and number_token != "-0"):
					return null
				transformed += JSON.stringify(marker + number_token)
			index = token_end
			continue
		transformed += character
		index += 1
	var parsed: Variant = JSON.parse_string(transformed)
	if parsed == null:
		return null
	return _restore_json_integer_tokens(parsed, marker)


func _restore_json_integer_tokens(value: Variant, marker: String) -> Variant:
	match typeof(value):
		TYPE_STRING:
			var string_value: String = str(value)
			if string_value.begins_with(marker):
				var integer_token: String = string_value.substr(marker.length())
				if not integer_token.is_valid_int():
					return null
				return int(integer_token)
			return value
		TYPE_ARRAY:
			var restored_array: Array = []
			for item in value:
				var restored_item: Variant = _restore_json_integer_tokens(item, marker)
				if restored_item == null and item != null:
					return null
				restored_array.append(restored_item)
			return restored_array
		TYPE_DICTIONARY:
			var restored_dictionary: Dictionary = {}
			for key in value.keys():
				var restored_value: Variant = _restore_json_integer_tokens(value[key], marker)
				if restored_value == null and value[key] != null:
					return null
				restored_dictionary[key] = restored_value
			return restored_dictionary
		_:
			return value

func _sha256_hex(bytes: PackedByteArray) -> String:
	var hasher := HashingContext.new()
	if hasher.start(HashingContext.HASH_SHA256) != OK:
		return ""
	if hasher.update(bytes) != OK:
		return ""
	var digest: PackedByteArray = hasher.finish()
	return digest.hex_encode() if digest.size() == 32 else ""


func _read_normalized_payload(path: String) -> Variant:
	var payload: Variant = _read_payload(path)
	if not (payload is Dictionary):
		return null
	var source_version: Variant = payload.get("version", null)
	if typeof(source_version) != TYPE_INT or int(source_version) not in [1, 2, 3, 4, 5, 6, 7, SAVE_VERSION]:
		return null
	var normalized: Dictionary = _migrate_to_v8(payload)
	return normalized if _is_compatible_payload(normalized) else null


func _migrate_to_v8(payload: Dictionary) -> Dictionary:
	var source_version: int = int(payload.get("version", -1))
	if source_version < 1 or source_version > SAVE_VERSION:
		return {}
	var data: Dictionary = payload.duplicate(true)
	if source_version < 8:
		data = _migrate_to_v7(data)
		if data.is_empty():
			return {}
		# v7 already owns the P2 world snapshot. Preserve it exactly; older
		# versions receive the explicit empty snapshot in the v6->v7 migration.
		data["pending_simulation_usec"] = 0
		data["version"] = SAVE_VERSION
	return data


func _migrate_to_v7(payload: Dictionary) -> Dictionary:
	var source_version: int = int(payload.get("version", -1))
	if source_version < 1 or source_version > 7:
		return {}
	var data: Dictionary = payload.duplicate(true)
	if source_version < 7:
		data = _migrate_to_v6(data)
		data["p2_world_snapshot"] = ""
		data["version"] = 7
	return data


func _migrate_to_v6(payload: Dictionary) -> Dictionary:
	var data: Dictionary = payload.duplicate(true)
	var version: int = int(data["version"])

	if version == 1:
		data["inventory"] = {}
		data["searched_containers"] = {}
		data["safehouse_level"] = 0
		data["objective_completed"] = false
		version = 2
	if version == 2:
		data["collected_pickups"] = {}
		version = 3
	if version == 3:
		data["zombies"] = {}
		version = 4
	if version == 4:
		data["simulation_time_usec"] = 0
		data["simulation_step_remainder_usec"] = 0
		data["p1_survival"] = _default_p1_survival()
		data["p1_injuries"] = []
		data["p1_zombie_infection"] = {
			"infection_case": {},
			"seen_bite_event_ids": {},
			"seen_treatment_event_ids": {}
		}
		data["p1_treatments"] = []
		data["p1_medical"] = {"facility_level": 0, "doctor_present": false}
		version = 5
	if version == 5:
		data["p1_health_authority"] = {
			"current_health": float(data.get("health", 100.0)),
			"applied_event_ids": {},
			"last_periodic_event_usec": {}
		}
		var survival: Dictionary = data["p1_survival"]
		survival["hunger"] = float(data.get("hunger", 100.0))
		survival["thirst"] = float(data.get("thirst", 100.0))
		survival["ambient_temperature_c"] = 20.0
		survival["has_environment_sample"] = false
		for key in ["clothing_protection", "shelter_protection", "heat_cooling_source", "wind_exposure", "rain_exposure", "wetness_exposure", "safe_environment", "suitable_shelter_conditions"]:
			survival[key] = false
		survival["last_warning_stage"] = ""
		version = 6

	data["version"] = version
	return data


func _default_p1_survival() -> Dictionary:
	return {
		"hunger": 100.0,
		"thirst": 100.0,
		"fatigue": 100.0,
		"ambient_temperature_c": 20.0,
		"has_environment_sample": false,
		"clothing_protection": false,
		"shelter_protection": false,
		"heat_cooling_source": false,
		"wind_exposure": false,
		"rain_exposure": false,
		"wetness_exposure": false,
		"safe_environment": false,
		"suitable_shelter_conditions": false,
		"last_warning_stage": "",
		"environmental_exposure_index": 0.0,
		"general_illness": {},
		"is_resting": false,
		"is_sleeping": false,
		"sleep_fatigue_at_start": 100.0,
		"sleep_elapsed_usec": 0,
		"rest_elapsed_usec": 0,
		"hunger_damage_remainder": 0.0,
		"thirst_damage_remainder": 0.0,
		"exposure_damage_remainder": 0.0,
		"illness_damage_remainder": 0.0,
		"exposure_warning_emitted": false,
		"illness_exposure_events": {}
	}


func _is_compatible_payload(payload: Variant) -> bool:
	if not (payload is Dictionary):
		return false
	var data: Dictionary = payload
	if typeof(data.get("version", null)) != TYPE_INT:
		return false
	var version: int = int(data["version"])
	if version not in [1, 2, 3, 4, 5, 6, 7, SAVE_VERSION]:
		return false

	for key in ["health", "hunger", "thirst"]:
		var value: Variant = data.get(key, null)
		if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(value)):
			return false
		if float(value) < 0.0 or float(value) > 100.0:
			return false

	var position_data: Variant = data.get("player_position", null)
	if not (position_data is Array) or position_data.size() != 3:
		return false
	for coordinate in position_data:
		if typeof(coordinate) not in [TYPE_INT, TYPE_FLOAT] or not is_finite(float(coordinate)):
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
		if typeof(level) != TYPE_INT or int(level) < 0 or int(level) > 2:
			return false
		if typeof(data.get("objective_completed", null)) != TYPE_BOOL:
			return false

	if version >= 7 and typeof(data.get("p2_world_snapshot", null)) != TYPE_STRING:
		return false

	if version >= 5:
		var simulation_time: Variant = data.get("simulation_time_usec", null)
		var remainder: Variant = data.get("simulation_step_remainder_usec", null)
		if typeof(simulation_time) != TYPE_INT or int(simulation_time) < 0 or int(simulation_time) % 1_000_000 != 0:
			return false
		if typeof(remainder) != TYPE_INT or int(remainder) < 0 or int(remainder) >= 1_000_000:
			return false
		if version >= 8:
			var pending: Variant = data.get("pending_simulation_usec", null)
			if typeof(pending) != TYPE_INT or int(pending) < 0 or int(pending) % 1_000_000 != 0:
				return false
			if int(simulation_time) > 9_223_372_036_854_775_807 - int(pending) - int(remainder):
				return false
		if not SurvivalState.is_valid_snapshot(data.get("p1_survival", null)):
			return false
		if not InjurySystem.is_valid_snapshot(data.get("p1_injuries", null)):
			return false
		if not ZombieInfectionSystem.is_valid_snapshot(data.get("p1_zombie_infection", null)):
			return false
		if not TreatmentSystem.is_valid_treatments(data.get("p1_treatments", null)):
			return false
		if not TreatmentSystem.is_valid_medical_state(data.get("p1_medical", null)):
			return false
		if version >= 6 and not HealthAuthority.is_valid_snapshot(data.get("p1_health_authority", null)):
			return false
		if not _validate_p1_cross_references(data):
			return false
	return true


func _validate_p1_cross_references(data: Dictionary) -> bool:
	var simulation_time: int = int(data["simulation_time_usec"])
	var injury_status_by_id: Dictionary = {}
	for injury in data["p1_injuries"]:
		if int(injury["created_at_usec"]) > simulation_time:
			return false
		injury_status_by_id[str(injury["id"])] = str(injury["status"])

	var illness: Dictionary = data["p1_survival"]["general_illness"]
	if not illness.is_empty():
		if int(illness["stage_started_at_usec"]) > simulation_time or int(illness["critical_started_at_usec"]) > simulation_time:
			return false

	var infection: Dictionary = data["p1_zombie_infection"]["infection_case"]
	var infection_case_id: String = str(infection.get("case_id", "")) if not infection.is_empty() else ""
	var infection_stage: String = str(infection.get("stage", "clear")) if not infection.is_empty() else "clear"
	if infection_stage == "active" and int(infection["active_deadline_usec"]) <= simulation_time:
		return false
	if infection_stage == "critical" and (
		int(infection["critical_deadline_usec"]) <= simulation_time or bool(infection["expired"])
	):
		return false
	var active_injury_treatments: Dictionary = {}
	for treatment in data["p1_treatments"]:
		if str(treatment["status"]) != "active":
			continue
		if int(treatment["started_at_usec"]) > int(data["simulation_time_usec"]):
			return false
		if str(treatment["target_type"]) == "injury":
			var injury_id: String = str(treatment["target_id"])
			if not injury_status_by_id.has(injury_id) or str(injury_status_by_id[injury_id]) != "under_treatment":
				return false
			active_injury_treatments[injury_id] = true
		if str(treatment["target_type"]) == "zombie_infection":
			if infection_case_id != str(treatment["target_id"]) or infection_stage != "active":
				return false
	for injury_id in injury_status_by_id.keys():
		if str(injury_status_by_id[injury_id]) == "under_treatment" and not active_injury_treatments.has(str(injury_id)):
			return false
	return true
