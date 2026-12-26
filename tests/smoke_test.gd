extends SceneTree
class_name P2SmokeTestLoop
## Headless integration checks for the first survival gameplay slice.

var failures: int = 0
var save_manager: Node
var original_save_existed: bool = false
var original_backup_existed: bool = false
var original_temp_existed: bool = false
var original_save_moved: bool = false
var original_backup_moved: bool = false
var original_temp_moved: bool = false
const SAVE_PATH: String = "user://after_zero_save.json"
const TEMP_PATH: String = "user://after_zero_save.tmp"
const BACKUP_PATH: String = "user://after_zero_save.bak"


var health_authority: Variant
var simulation_clock: Variant
var survival_state: Variant
var injury_system: Variant
var zombie_infection_system: Variant
var treatment_system: Variant
var world_session_coordinator: Variant

var inventory_manager: Variant
var encounter_coordinator: Variant
var session_controller: Variant

func _initialize() -> void:
	inventory_manager = root.get_node("InventoryManager")
	encounter_coordinator = root.get_node("EncounterCoordinator")
	session_controller = root.get_node("SessionController")
	health_authority = root.get_node("HealthAuthority")
	simulation_clock = root.get_node("SimulationClock")
	survival_state = root.get_node("SurvivalState")
	injury_system = root.get_node("InjurySystem")
	zombie_infection_system = root.get_node("ZombieInfectionSystem")
	treatment_system = root.get_node("TreatmentSystem")
	world_session_coordinator = root.get_node("WorldSessionCoordinator")
	call_deferred("_run_tests")


func _run_tests() -> void:
	save_manager = root.get_node_or_null("SaveManager")
	_check(save_manager != null, "SaveManager autoload exists")
	if save_manager == null:
		quit(1)
		return

	if not _preserve_existing_save_files():
		push_error("Unable to safely preserve existing save files; aborting tests.")
		if not _restore_existing_save_files():
			push_error("Unable to restore all original save artifacts after preservation failed.")
		quit(1)
		return

	var packed_scene: PackedScene = load("res://scenes/main.tscn")
	_check(packed_scene != null, "Main scene resource loads")
	if packed_scene == null:
		if not _restore_existing_save_files():
			push_error("Unable to restore all original save artifacts after scene load failed.")
		quit(1)
		return

	var main_scene: Node = packed_scene.instantiate()
	root.add_child(main_scene)
	await process_frame

	var player: Node3D = main_scene.get_node_or_null("Player") as Node3D
	var zombie: CharacterBody3D = main_scene.get_node_or_null("Zombie") as CharacterBody3D
	var safehouse: Node3D = main_scene.get_node_or_null("Safehouse") as Node3D
	var food_pickup: Node = main_scene.get_node_or_null("FoodPickup")
	var water_pickup: Node = main_scene.get_node_or_null("WaterPickup")
	var hud: Node = main_scene.get_node_or_null("HUD")
	var status_label: Label = main_scene.get_node_or_null("HUD/StatusLabel") as Label
	var food_cache: Node = main_scene.get_node_or_null("FoodCache")
	var water_cache: Node = main_scene.get_node_or_null("WaterCache")
	var scrap_cache: Node = main_scene.get_node_or_null("ScrapCache")
	var pause_menu: Node = main_scene.get_node_or_null("PauseMenu")
	_check(player != null, "Player instance exists")
	_check(zombie != null, "Zombie instance exists")
	_check(safehouse != null, "Safehouse instance exists")
	_check(food_pickup != null, "Food pickup instance exists")
	_check(water_pickup != null, "Water pickup instance exists")
	_check(hud != null and status_label != null, "HUD and status label exist")
	_check(food_cache != null and water_cache != null and scrap_cache != null, "Three searchable loot containers exist")
	_check(pause_menu != null, "Pause menu exists")
	_check(root.get_node_or_null("InventoryManager") != null, "InventoryManager autoload exists")
	_check(root.get_node_or_null("SessionController") != null, "SessionController autoload exists")

	if player != null:
		_check(get_nodes_in_group("safehouses").size() == 1, "Safehouse registers its interaction group")
		_check(get_nodes_in_group("scavenge_pickups").size() == 2, "Both pickups register their interaction group")
		_check(_has_physical_key_binding(&"block", KEY_SHIFT), "Guard action is bound to the physical Shift key")
		_check(_has_physical_key_binding(&"attack", KEY_SPACE), "Attack action is bound to the physical Space key")
		_check(_has_physical_key_binding(&"interact", KEY_E), "Interaction action is bound to the physical E key")
		var guard_binding_count: int = InputMap.action_get_events(&"block").size()
		var attack_binding_count: int = InputMap.action_get_events(&"attack").size()
		var interact_binding_count: int = InputMap.action_get_events(&"interact").size()
		player.call("_configure_input")
		_check(InputMap.action_get_events(&"block").size() == guard_binding_count, "Repeated controller setup does not duplicate Guard bindings")
		_check(InputMap.action_get_events(&"attack").size() == attack_binding_count, "Repeated controller setup does not duplicate attack bindings")
		_check(InputMap.action_get_events(&"interact").size() == interact_binding_count, "Repeated controller setup does not duplicate interaction bindings")

		if zombie != null:
			if hud != null and status_label != null:
				hud.call("_refresh_status")
				_check(status_label.text.contains("ZOMBIE  70 / 70"), "HUD displays living zombie health")
			await physics_frame
			_check(str(zombie.get("state")) == "pursue", "Zombie detects and pursues the player in range")
			player.set("health", 100)
			zombie.global_position = player.global_position + Vector3(0.0, 0.0, 0.5)
			await physics_frame
			_check(str(zombie.get("state")) == "attack", "Zombie enters attack range")
			_check(int(player.get("health")) == 90, "Zombie attack applies configured player damage")
			print("DAMAGE_DIAG: health=%s interaction_message=%s zombie_state=%s" % [str(player.get("health")), str(player.get("interaction_message")), str(zombie.get("state"))])
			_check(str(player.get("interaction_message")) == "ZOMBIE BITE  •  INFECTION RISK", "Zombie bite displays contextual infection-risk feedback after applying damage")
			player.set("health", 100)
			player.set("is_blocking", true)
			if hud != null and status_label != null:
				hud.call("_refresh_status")
				_check(status_label.text.contains("GUARDING"), "HUD visibly indicates active guard")
			player.call("take_damage", 10)
			_check(int(player.get("health")) == 95, "Holding block reduces incoming damage by half")
			_check(str(player.get("interaction_message")) == "BLOCKED: 5", "Successful block reports the reduced damage")
			player.set("interaction_message", "UNCHANGED")
			player.call("take_damage", 0)
			_check(int(player.get("health")) == 95, "Zero incoming damage does not change player health")
			_check(str(player.get("interaction_message")) == "UNCHANGED", "Zero damage does not produce false blocked feedback")
			player.call("take_damage", -5)
			_check(int(player.get("health")) == 95, "Negative incoming damage cannot heal the player")
			_check(str(player.get("interaction_message")) == "UNCHANGED", "Negative damage does not produce false blocked feedback")
			player.set("health", 100)
			player.call("take_damage", 1)
			_check(int(player.get("health")) == 99, "Guard preserves a minimum one-point loss for positive damage")
			_check(str(player.get("interaction_message")) == "BLOCKED: 1", "Minimum guard chip damage is reported accurately")
			player.set("is_blocking", false)
			player.set("health", 100)

			zombie.global_position = player.global_position + Vector3(0.0, 0.0, 1.0)
			zombie.set("health", 70)
			zombie.set("is_dead", false)
			zombie.show()
			zombie.set_physics_process(true)
			player.set("attack_cooldown", 0.0)
			player.call("_try_attack")
			_check(int(zombie.get("health")) == 35, "Player attack damages a zombie in front and in range")
			if hud != null and status_label != null:
				hud.call("_refresh_status")
				_check(status_label.text.contains("ZOMBIE  35 / 70"), "HUD updates after zombie takes damage")
			_check(not bool(zombie.get("is_dead")), "A damaged zombie remains active above zero health")
			_check(float(zombie.get("hit_stagger_remaining")) > 0.0, "A non-lethal melee hit briefly staggers the zombie")
			var stagger_before_invalid_damage: float = float(zombie.get("hit_stagger_remaining"))
			zombie.call("take_damage", 0)
			_check(int(zombie.get("health")) == 35, "Zero damage does not reduce zombie health")
			_check(is_equal_approx(float(zombie.get("hit_stagger_remaining")), stagger_before_invalid_damage), "Zero damage does not trigger or extend hit reaction")
			zombie.call("take_damage", -5)
			_check(int(zombie.get("health")) == 35, "Negative damage cannot heal a zombie")
			_check(is_equal_approx(float(zombie.get("hit_stagger_remaining")), stagger_before_invalid_damage), "Negative damage does not trigger or extend hit reaction")
			player.call("_try_attack")
			_check(int(zombie.get("health")) == 35, "Player attack cooldown prevents immediate repeat hits")
			player.set("attack_cooldown", 0.0)
			player.call("_try_attack")
			_check(bool(zombie.get("is_dead")), "Player can defeat the baseline zombie")
			_check(int(zombie.get("health")) == 0, "Defeated zombie health clamps to zero")
			_check(str(zombie.get("state")) == "dead", "Defeated zombie enters terminal dead state")
			_check(not zombie.visible, "Defeated zombie is hidden from the scene")
			if hud != null and status_label != null:
				hud.call("_refresh_status")
				_check(status_label.text.contains("THREAT  CLEARED"), "HUD reports when all zombies are defeated")

			zombie.set("is_dead", false)
			zombie.set("health", 70)
			zombie.show()
			zombie.set_physics_process(true)
			zombie.global_position = player.global_position + Vector3(0.0, 0.0, -1.0)
			player.set("attack_cooldown", 0.0)
			player.call("_try_attack")
			_check(int(zombie.get("health")) == 70, "Player attack does not hit targets behind the player")
			zombie.global_position = player.global_position + Vector3(0.0, 0.0, 2.1)
			player.set("attack_cooldown", 0.0)
			player.call("_try_attack")
			_check(int(zombie.get("health")) == 70, "Player attack does not hit targets beyond maximum reach")
			zombie.global_position = player.global_position + Vector3(1.88, 0.0, 0.68)
			player.set("attack_cooldown", 0.0)
			player.call("_try_attack")
			_check(int(zombie.get("health")) == 70, "Player attack rejects targets outside the forward attack arc")

		if safehouse != null:
			safehouse.call("interact", player)
			_diagnose_save_artifact("after_safehouse_interaction")
			_check(str(player.get("interaction_message")).contains("GAME SAVED"), "Safehouse interaction saves player state")

		player.set("health", 73.25)
		player.set("hunger", 44.5)
		player.set("thirst", 61.25)
		survival_state.fatigue = 43.5
		survival_state.environmental_exposure_index = 12.25
		simulation_clock.simulation_time_usec = 987_000_000
		simulation_clock.simulation_step_remainder_usec = 123_456
		# Isolate this persistence fixture from the earlier combat bite in this smoke run.
		injury_system.reset()
		injury_system.add_injury("smoke_save_injury", "impact", "minor", "leg")
		zombie_infection_system.reset()
		zombie_infection_system.register_bite("smoke_save_bite_1")
		zombie_infection_system.register_bite("smoke_save_bite_2")
		var saved_infection_deadline_usec: int = zombie_infection_system.get_active_deadline_usec()
		treatment_system.configure_medical_support(1, true)
		_check(treatment_system.start_all_eligible_injury_treatments(true) == 1, "Save fixture starts one persistent background injury treatment")
		var diagnostic_save_ok: bool = bool(save_manager.call("save_game", player))
		_diagnose_save_artifact("after_p1_save_attempt")
		_check(diagnostic_save_ok, "SaveManager writes a v8 save with P1 state")
		player.set("health", 10)
		player.set("hunger", 1.0)
		player.set("thirst", 2.0)
		survival_state.fatigue = 100.0
		survival_state.environmental_exposure_index = 0.0
		simulation_clock.simulation_time_usec = 0
		simulation_clock.simulation_step_remainder_usec = 0
		injury_system.reset()
		treatment_system.reset()
		zombie_infection_system.reset()
		# Inject a deterministic failure after the first committed participant; the
		# candidate notification must not escape and the prior live state must return.
		health_authority.set_health(55.0)
		player.set("health", 55.0)
		save_manager.set("_test_failure_after_participant", &"health_authority")
		_check(save_manager.call("load_game", player) == false, "Injected participant failure aborts restore")
		_check(is_equal_approx(health_authority.current_health, 55.0) and is_equal_approx(float(player.get("health")), 55.0), "Successful rollback restores canonical and player Health")
		_check(world_session_coordinator.is_active(), "Successful injected rollback returns coordinator to ACTIVE")

		# A forced rollback failure must fail closed and never reactivate a partial world.
		health_authority.set_health(45.0)
		player.set("health", 45.0)
		save_manager.set("_test_failure_after_participant", &"health_authority")
		save_manager.set("_test_force_rollback_failure", true)
		_check(save_manager.call("load_game", player) == false, "Forced rollback failure aborts restore")
		_check(world_session_coordinator.lifecycle == world_session_coordinator.Lifecycle.NO_ACTIVE_WORLD and not simulation_clock.simulation_enabled, "Failed rollback leaves world inactive and clock disabled")
		world_session_coordinator.invalidate_pending_restore()
		_check(world_session_coordinator.is_active(), "Test harness explicitly resets fail-closed coordinator after assertion")
		health_authority.reset()
		player.set("health", 100.0)
		_check(save_manager.call("load_game", player) == true, "SaveManager loads a compatible v8 save after rollback tests")

		var rollback_health_before: float = health_authority.current_health
		var rollback_position_before: Vector3 = player.global_position
		for failure_point in [&"simulation_clock", &"health_authority", &"survival_state", &"injury_system", &"zombie_infection_system", &"treatment_medical", &"treatments", &"inventory", &"world_state", &"player_state"]:
			save_manager.set("_test_failure_after_participant", failure_point)
			_check(save_manager.call("load_game", player) == false, "Failure injection aborts after participant: " + str(failure_point))
			_check(world_session_coordinator.is_active(), "Rollback restores ACTIVE after participant: " + str(failure_point))
			_check(is_equal_approx(health_authority.current_health, rollback_health_before) and player.global_position.is_equal_approx(rollback_position_before), "Rollback restores canonical Health and transform after: " + str(failure_point))
		_check(is_equal_approx(float(player.get("health")), 73.25), "Fractional Health value round-trips")
		_check(is_equal_approx(float(player.get("hunger")), 44.5), "Hunger value round-trips")
		_check(is_equal_approx(float(player.get("thirst")), 61.25), "Thirst value round-trips")
		_check(is_equal_approx(survival_state.fatigue, 43.5), "P1 fatigue state round-trips")
		_check(is_equal_approx(survival_state.environmental_exposure_index, 12.25), "P1 exposure index round-trips")
		_check(simulation_clock.simulation_time_usec == 987_000_000, "Authoritative simulation time round-trips")
		_check(simulation_clock.simulation_step_remainder_usec == 123_456, "Fixed-step fractional remainder round-trips")
		_check(injury_system.get_active_injuries().size() == 1, "P1 injury cases round-trip")
		_check(treatment_system.get_active_treatment_count() == 1, "P1 background treatments round-trip")
		_check(int(safehouse.get("progress_level")) == 0, "P1 medical restore keeps independent safehouse progression")
		_check(treatment_system.facility_level == 1 and treatment_system.doctor_present, "P1 medical facility state round-trips after safehouse restoration")
		_check(zombie_infection_system.get_stage() == &"active", "P1 active zombie-infection case round-trips")
		_check(zombie_infection_system.get_active_deadline_usec() == saved_infection_deadline_usec, "P1 infection treatment deadline round-trips exactly")

		if food_pickup != null and water_pickup != null:
			var food_node := food_pickup as Node3D
			var water_node := water_pickup as Node3D
			var safehouse_node := safehouse as Node3D
			var original_safehouse_position: Vector3 = safehouse_node.global_position
			var original_water_position: Vector3 = water_node.global_position
			var food_cache_node := food_cache as Node3D
			var water_cache_node := water_cache as Node3D
			var original_food_cache_position: Vector3 = food_cache_node.global_position
			var original_water_cache_position: Vector3 = water_cache_node.global_position

			player.global_position = food_node.global_position + Vector3(10.0, 0.0, 0.0)
			player.set("hunger", 44.5)
			player.call("_try_interact")
			_check(is_equal_approx(float(player.get("hunger")), 44.5), "Out-of-range food cannot be collected")
			_check(is_instance_valid(food_pickup), "Out-of-range interaction preserves the food pickup")
			_check(str(player.get("interaction_message")) == "NOTHING IN REACH", "Out-of-range interaction reports no resource in reach")

			# Keep the nearby food cache out of range so this fixture exercises the pickup only.
			food_cache_node.global_position = food_node.global_position + Vector3(10.0, 0.0, 0.0)
			player.global_position = food_node.global_position
			player.set("is_dead", true)
			player.set("hunger", 44.5)
			player.call("_try_interact")
			_check(is_equal_approx(float(player.get("hunger")), 44.5), "Dead player cannot consume a resource pickup")
			_check(is_instance_valid(food_pickup), "Dead-player interaction preserves the resource pickup")
			_check(str(player.get("interaction_message")) == "CANNOT COLLECT RESOURCE", "Rejected dead-player collection reports failure")
			player.set("is_dead", false)

			food_pickup.set("stat_to_restore", &"invalid_resource")
			player.call("_try_interact")
			_check(is_instance_valid(food_pickup), "Unsupported resource type cannot consume its pickup")
			_check(str(player.get("interaction_message")) == "CANNOT COLLECT RESOURCE", "Unsupported resource type reports collection failure")
			food_pickup.set("stat_to_restore", &"hunger")

			safehouse_node.global_position = food_node.global_position
			player.set("hunger", 44.5)
			player.call("_try_interact")
			_check(is_equal_approx(float(player.get("hunger")), 44.5), "Safehouse interaction takes priority over a nearby resource")
			_check(is_instance_valid(food_pickup), "Resource remains available after priority safehouse interaction")
			_check(str(player.get("interaction_message")).contains("GAME SAVED"), "Priority safehouse interaction performs the save action")
			safehouse_node.global_position = original_safehouse_position

			player.global_position = food_node.global_position
			player.set("hunger", 100.0)
			player.call("_try_interact")
			_check(is_equal_approx(float(player.get("hunger")), 100.0), "Full hunger does not change when collecting food")
			_check(is_instance_valid(food_pickup), "Food pickup is preserved when hunger is already full")
			_check(str(player.get("interaction_message")) == "CANNOT COLLECT RESOURCE", "No-op food collection reports that no resource was consumed")
			player.set("hunger", 44.5)
			water_node.global_position = food_node.global_position + Vector3(1.0, 0.0, 0.0)
			player.global_position = food_node.global_position
			player.set("hunger", 44.5)
			player.call("_try_interact")
			_check(is_equal_approx(float(player.get("hunger")), 79.5), "Interaction selects the nearest pickup when multiple resources are in range")
			_check(str(player.get("interaction_message")) == "RESOURCE COLLECTED", "Food collection provides contextual interaction feedback")
			await process_frame
			_check(is_instance_valid(food_pickup) and bool(food_pickup.get("collected")) and not food_pickup.get_node("Visual").visible, "Collected food pickup remains persisted but hidden")
			_check(is_instance_valid(water_pickup), "Non-selected water pickup remains available")

			water_node.global_position = original_water_position
			# Keep the nearby water cache out of range so this fixture exercises the loose pickup only.
			water_cache_node.global_position = water_node.global_position + Vector3(10.0, 0.0, 0.0)
			player.global_position = water_node.global_position
			player.set("thirst", 50.0)
			player.call("_try_interact")
			_check(is_equal_approx(float(player.get("thirst")), 90.0), "E-key interaction collects nearby water and restores the approved 40 thirst")
			_check(str(player.get("interaction_message")) == "RESOURCE COLLECTED", "Water collection provides contextual interaction feedback")
			await process_frame
			_check(is_instance_valid(water_pickup) and bool(water_pickup.get("collected")) and not water_pickup.get_node("Visual").visible, "Collected water pickup remains persisted but hidden")
			water_cache_node.global_position = original_water_cache_position
			food_cache_node.global_position = original_food_cache_position

		player.set("health", 66)
		player.set("hunger", 22.0)
		player.set("thirst", 33.0)
		_check(save_manager.call("save_game", player) == true, "Second save rotates the previous save to backup")
		var pickup_save_payload: Variant = save_manager.call("_read_normalized_payload", SAVE_PATH)
		var pickup_save_states: Dictionary = pickup_save_payload.get("collected_pickups", {}) if pickup_save_payload is Dictionary else {}
		print("PICKUP_SAVE_DIAG: ids=%s states=%s" % [str([str(food_pickup.get("persistent_id")), str(water_pickup.get("persistent_id"))]), str(pickup_save_states)])
		var corrupt_file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
		_check(corrupt_file != null, "Primary save can be opened for corruption-recovery test")
		if corrupt_file != null:
			corrupt_file.store_string("{ invalid json")
			corrupt_file.close()
		_check(save_manager.call("load_game", player) == true, "Corrupt primary save falls back to backup")
		_check(is_equal_approx(float(player.get("health")), 73.25), "Backup restores previous fractional Health value")

		player.set("health", 0)
		_check(save_manager.call("save_game", player) == false, "Dead player state cannot be saved")
		player.set("health", 100)
		player.set("is_dead", false)
		player.set("hunger", 50.0)
		player.set("thirst", 50.0)
		survival_state.fatigue = 100.0
		survival_state._on_simulation_step(3_600_000_000)
		_check(is_equal_approx(float(player.get("hunger")), 49.0), "Hunger drains by one point per in-game hour")
		_check(is_equal_approx(float(player.get("thirst")), 48.0), "Thirst drains by two points per in-game hour")
		_check(is_equal_approx(survival_state.fatigue, 100.0 - (100.0 / 24.0)), "Fatigue drains across the authoritative simulation clock")
		_check(bool(player.call("restore_stat", &"hunger", 100.0)), "Valid food restoration reports success")
		_check(is_equal_approx(float(player.get("hunger")), 100.0), "Food restoration clamps hunger at its maximum")
		_check(not bool(player.call("restore_stat", &"hunger", 0.0)), "Zero restoration amount is rejected")
		_check(not bool(player.call("restore_stat", &"thirst", -10.0)), "Negative restoration amount is rejected")
		_check(not bool(player.call("restore_stat", &"invalid", 10.0)), "Unsupported survival stat restoration is rejected")
		_check(is_equal_approx(float(player.get("thirst")), 48.0), "Rejected restoration leaves thirst unchanged")
		health_authority.reset()
		player.set("hunger", 0.0)
		player.set("thirst", 100.0)
		survival_state.hunger_damage_remainder = 0.0
		simulation_clock.simulation_time_usec += 3_600_000_000
		survival_state._on_simulation_step(3_600_000_000)
		_check(is_equal_approx(float(player.get("health")), 99.0), "Depleted hunger applies one Health damage per in-game hour")
		health_authority.reset()
		player.set("hunger", 0.0)
		player.set("thirst", 0.0)
		survival_state.hunger_damage_remainder = 0.0
		survival_state.thirst_damage_remainder = 0.0
		simulation_clock.simulation_time_usec += 3_600_000_000
		survival_state._on_simulation_step(3_600_000_000)
		_check(is_equal_approx(float(player.get("health")), 97.0), "Hunger and thirst damage stack independently at one and two per hour")
		health_authority.reset()
		player.set("hunger", 0.0)
		player.set("thirst", 100.0)
		survival_state.hunger_damage_remainder = 0.0
		_check(bool(player.call("restore_stat", &"hunger", 25.0)), "Food can recover a depleted hunger stat")
		simulation_clock.simulation_time_usec += 3_600_000_000
		survival_state._on_simulation_step(3_600_000_000)
		_check(is_equal_approx(float(player.get("health")), 100.0), "Recovering hunger stops its periodic Health damage")
		if hud != null and status_label != null:
			player.set("hunger", 0.0)
			player.set("thirst", 10.0)
			hud.call("_refresh_status")
			_check(status_label.text.contains("STARVING") and status_label.text.contains("THIRSTY"), "HUD warns about critical hunger and low thirst")
			player.set("hunger", 100.0)
			player.set("thirst", 100.0)
			# Isolate the stable-needs HUD assertion from earlier combat and fatigue fixtures.
			survival_state.fatigue = 100.0
			survival_state.environmental_exposure_index = 0.0
			survival_state.general_illness.clear()
			survival_state.is_resting = false
			survival_state.is_sleeping = false
			injury_system.reset()
			zombie_infection_system.reset()
			hud.call("_refresh_status")
			_check(status_label.text.contains("SURVIVAL  STABLE"), "HUD reports stable survival needs after recovery")
		health_authority.reset()
		player.set("hunger", 0.0)
		player.set("thirst", 100.0)
		survival_state.hunger_damage_remainder = 0.0
		player.set("is_blocking", true)
		simulation_clock.simulation_time_usec += 3_600_000_000
		survival_state._on_simulation_step(3_600_000_000)
		_check(is_equal_approx(float(player.get("health")), 99.0), "Guard does not mitigate centralized hunger damage")
		player.set("is_blocking", false)

	if player != null and food_cache != null and water_cache != null and scrap_cache != null and safehouse != null and hud != null and status_label != null and pause_menu != null and food_pickup != null and water_pickup != null and zombie != null:
		zombie.set_physics_process(false)
		zombie.set("health", 23)
		zombie.set("is_dead", false)
		zombie.show()
		player.set("health", 100)
		player.set("hunger", 100.0)
		player.set("thirst", 100.0)
		inventory_manager.clear()
		session_controller.reset_run()
		_check(not session_controller.complete_at_safehouse(), "Supply objective cannot complete without food and water")
		_check(not inventory_manager.is_valid_snapshot({"food": 100}), "Inventory rejects save snapshots above the stack limit")
		var legacy_v1 := {"version": 1, "health": 80, "hunger": 55.0, "thirst": 60.0, "player_position": [1.0, 0.0, 2.0]}
		_check(bool(save_manager.call("_is_compatible_payload", legacy_v1)), "Save schema version 1 remains readable")
		var legacy_v2 := {"version": 2, "health": 80, "hunger": 55.0, "thirst": 60.0, "player_position": [1.0, 0.0, 2.0], "inventory": {"food": 1}, "searched_containers": {}, "safehouse_level": 0, "objective_completed": false}
		_check(bool(save_manager.call("_is_compatible_payload", legacy_v2)), "Save schema version 2 migrates without collected-pickup fields")
		var legacy_v3 := {"version": 3, "health": 80, "hunger": 55.0, "thirst": 60.0, "player_position": [1.0, 0.0, 2.0], "inventory": {"food": 1}, "searched_containers": {}, "collected_pickups": {}, "safehouse_level": 0, "objective_completed": false}
		_check(bool(save_manager.call("_is_compatible_payload", legacy_v3)), "Save schema version 3 migrates without zombie-state fields")
		var invalid_v3 := {"version": 3, "health": 80, "hunger": 55.0, "thirst": 60.0, "player_position": [1.0, 0.0, 2.0], "inventory": {"food": 100}, "searched_containers": {}, "collected_pickups": {}, "safehouse_level": 0, "objective_completed": false}
		_check(not bool(save_manager.call("_is_compatible_payload", invalid_v3)), "Save schema version 3 rejects out-of-range inventory snapshots")
		var valid_v4 := {"version": 4, "health": 80, "hunger": 55.0, "thirst": 60.0, "player_position": [1.0, 0.0, 2.0], "inventory": {"food": 1}, "searched_containers": {}, "collected_pickups": {}, "zombies": {"zombie_01": {"health": 70, "is_dead": false}}, "safehouse_level": 0, "objective_completed": false}
		_check(bool(save_manager.call("_is_compatible_payload", valid_v4)), "Save schema version 4 remains readable before v6 migration")
		var migrated_v1: Dictionary = save_manager.call("_migrate_to_v6", legacy_v1)
		_check(int(migrated_v1["version"]) == 6 and bool(save_manager.call("_is_compatible_payload", migrated_v1)), "v1 migration reaches the valid intermediate v6 payload before v7 normalization")
		_check(int(migrated_v1["simulation_time_usec"]) == 0 and int(migrated_v1["simulation_step_remainder_usec"]) == 0, "Legacy migration resets simulation time and remainder")
		_check(migrated_v1["inventory"].is_empty() and int(migrated_v1["safehouse_level"]) == 0, "v1 migration adds deterministic defaults without losing legacy fields")
		var migrated_v2: Dictionary = save_manager.call("_migrate_to_v6", legacy_v2)
		_check(bool(save_manager.call("_is_compatible_payload", migrated_v2)), "v2 migration produces a valid v6 payload")
		_check(int(migrated_v2["inventory"]["food"]) == 1 and migrated_v2["searched_containers"].is_empty(), "v2 migration preserves inventory and searched-container state")
		var migrated_v3: Dictionary = save_manager.call("_migrate_to_v6", legacy_v3)
		_check(bool(save_manager.call("_is_compatible_payload", migrated_v3)), "v3 migration produces a valid v6 payload")
		_check(migrated_v3["collected_pickups"].is_empty(), "v3 migration adds collected-pickup defaults without losing earlier data")
		var migrated_v4: Dictionary = save_manager.call("_migrate_to_v6", valid_v4)
		_check(bool(save_manager.call("_is_compatible_payload", migrated_v4)), "v4 migration produces a fully valid v6 payload")
		_check(int(migrated_v4["zombies"]["zombie_01"]["health"]) == 70, "v4 migration preserves existing zombie state")
		_check(migrated_v4["p1_injuries"].is_empty() and migrated_v4["p1_treatments"].is_empty(), "v4 migration initializes empty P1 cases without fabricating data")

		var legacy_v5: Dictionary = migrated_v4.duplicate(true)
		legacy_v5["version"] = 5
		legacy_v5.erase("p1_health_authority")
		for key in ["hunger", "thirst", "ambient_temperature_c", "has_environment_sample", "clothing_protection", "shelter_protection", "heat_cooling_source", "wind_exposure", "rain_exposure", "wetness_exposure", "safe_environment", "suitable_shelter_conditions", "last_warning_stage"]:
			legacy_v5["p1_survival"].erase(key)
		var migrated_v5: Dictionary = save_manager.call("_migrate_to_v6", legacy_v5)
		_check(int(migrated_v5["version"]) == 6 and bool(save_manager.call("_is_compatible_payload", migrated_v5)), "v5 migration produces a valid v6 payload")
		_check(is_equal_approx(float(migrated_v5["p1_health_authority"]["current_health"]), 80.0), "v5 migration initializes HealthAuthority from canonical saved Health")
		_check(is_equal_approx(float(migrated_v5["p1_survival"]["fatigue"]), float(legacy_v5["p1_survival"]["fatigue"])), "v5 migration preserves existing Survival fatigue")
		var invalid_v6: Dictionary = migrated_v4.duplicate(true)
		invalid_v6["simulation_step_remainder_usec"] = 1_000_000
		_check(not bool(save_manager.call("_is_compatible_payload", invalid_v6)), "Save schema v6 rejects out-of-range fixed-step remainder")
		var invalid_p1_v6: Dictionary = migrated_v4.duplicate(true)
		invalid_p1_v6["p1_survival"]["fatigue"] = 101.0
		_check(not bool(save_manager.call("_is_compatible_payload", invalid_p1_v6)), "Save schema v6 rejects invalid P1 survival state")
		for remainder_key in ["hunger_damage_remainder", "thirst_damage_remainder", "exposure_damage_remainder", "illness_damage_remainder"]:
			var invalid_remainder_v6: Dictionary = migrated_v4.duplicate(true)
			invalid_remainder_v6["p1_survival"][remainder_key] = 1.0
			_check(not bool(save_manager.call("_is_compatible_payload", invalid_remainder_v6)), "Save schema v6 rejects out-of-range fractional remainder: " + remainder_key)
		var invalid_recovery_v6: Dictionary = migrated_v4.duplicate(true)
		invalid_recovery_v6["p1_survival"]["general_illness"] = {"case_id": "illness_fixture", "severity": "mild", "stage_started_at_usec": 0, "critical_started_at_usec": 0, "recovery_remaining_usec": 12 * 3_600_000_000 + 1, "recovery_started": true, "medicine_active": false, "contamination_active": false}
		_check(not bool(save_manager.call("_is_compatible_payload", invalid_recovery_v6)), "Save schema v6 rejects illness recovery duration beyond its severity maximum")
		var future_illness_timestamp_v6: Dictionary = migrated_v4.duplicate(true)
		future_illness_timestamp_v6["p1_survival"]["general_illness"] = {"case_id": "illness_future", "severity": "mild", "stage_started_at_usec": 1, "critical_started_at_usec": 0, "recovery_remaining_usec": 0, "recovery_started": false, "medicine_active": false, "contamination_active": true}
		_check(not bool(save_manager.call("_validate_p1_cross_references", future_illness_timestamp_v6)), "Save cross-reference validation rejects illness timestamps later than simulation time")
		var orphan_treatment_v6: Dictionary = migrated_v4.duplicate(true)
		orphan_treatment_v6["p1_treatments"] = [{"id": "orphan", "target_type": "injury", "target_id": "missing", "method": "facility", "started_at_usec": 0, "due_at_usec": 1, "duration_usec": 1, "status": "active"}]
		_check(not bool(save_manager.call("_is_compatible_payload", orphan_treatment_v6)), "Save schema v6 rejects active treatments without a matching injury case")
		var orphan_injury_treatment_v6: Dictionary = migrated_v4.duplicate(true)
		orphan_injury_treatment_v6["p1_injuries"] = [{"id": "injury_orphan_case", "family": "impact", "severity": "minor", "location": "leg", "source_event_id": "orphan_case", "created_at_usec": 0, "status": "under_treatment"}]
		_check(not bool(save_manager.call("_is_compatible_payload", orphan_injury_treatment_v6)), "Save schema v6 rejects injuries marked under treatment without an active treatment record")
		var duplicate_target_treatments_v6: Dictionary = migrated_v4.duplicate(true)
		duplicate_target_treatments_v6["p1_injuries"] = [{"id": "injury_duplicate_case", "family": "impact", "severity": "minor", "location": "leg", "source_event_id": "duplicate_case", "created_at_usec": 0, "status": "under_treatment"}]
		var duplicate_target_treatment: Dictionary = {"id": "treatment_duplicate_a", "target_type": "injury", "target_id": "injury_duplicate_case", "method": "facility", "started_at_usec": 0, "due_at_usec": 1, "duration_usec": 1, "status": "active"}
		var second_duplicate_target_treatment: Dictionary = duplicate_target_treatment.duplicate(true)
		second_duplicate_target_treatment["id"] = "treatment_duplicate_b"
		duplicate_target_treatments_v6["p1_treatments"] = [duplicate_target_treatment, second_duplicate_target_treatment]
		_check(not bool(save_manager.call("_is_compatible_payload", duplicate_target_treatments_v6)), "Save schema v6 rejects duplicate active treatments for one injury target")
		var invalid_v4 := valid_v4.duplicate(true)
		invalid_v4["zombies"]["zombie_01"]["health"] = 200
		_check(not bool(save_manager.call("_is_compatible_payload", invalid_v4)), "Save schema version 4 rejects invalid zombie health")
		_check(inventory_manager.add_item(&"invalid_item", 1) == 0, "Inventory rejects unsupported item identifiers")
		_check(inventory_manager.add_item(&"food", 120) == inventory_manager.MAX_STACK, "Inventory clamps item stacks to the configured maximum")
		_check(inventory_manager.get_count(&"food") == 99, "Inventory reports the clamped food stack")
		inventory_manager.clear()
		inventory_manager.add_item(&"food", 98)
		player.global_position = (food_cache as Node3D).global_position
		player.call("_try_interact")
		_check(inventory_manager.get_count(&"food") == 98, "Container search does not partially add loot when the full stack cannot fit")
		_check(not bool(food_cache.get("searched")), "Container remains searchable when inventory capacity is insufficient")
		inventory_manager.clear()

		player.global_position = (food_cache as Node3D).global_position
		player.call("_try_interact")
		_check(inventory_manager.get_count(&"food") == 2, "Player interaction searches a food container and adds its loot")
		_check(bool(food_cache.get("searched")), "Successful container search marks the container searched")
		_check(str(player.get("interaction_message")) == "FOUND 2 FOOD", "Container search reports the found item and quantity")
		# The loose food pickup is only sqrt(5) units from this cache, inside the 2.25 interaction radius.
		# Move it temporarily so this assertion exercises the searched-container response, not pickup priority.
		var food_pickup_node := food_pickup as Node3D
		var original_food_pickup_position: Vector3 = food_pickup_node.global_position
		food_pickup_node.global_position = (food_cache as Node3D).global_position + Vector3(10.0, 0.0, 0.0)
		player.call("_try_interact")
		_check(inventory_manager.get_count(&"food") == 2, "A searched container cannot duplicate its loot")
		_check(str(player.get("interaction_message")) == "ALREADY SEARCHED", "Repeated search reports the searched state")
		food_pickup_node.global_position = original_food_pickup_position

		player.global_position = (water_cache as Node3D).global_position
		player.call("_try_interact")
		_check(inventory_manager.get_count(&"water") == 2, "Water container adds water to inventory")
		player.global_position = (scrap_cache as Node3D).global_position
		player.call("_try_interact")
		_check(inventory_manager.get_count(&"scrap") == 3, "Scrap container supplies the shelter upgrade resource")

		player.set("hunger", 10.0)
		player.call("_consume_inventory_item", &"food", &"hunger", 35.0)
		_check(is_equal_approx(float(player.get("hunger")), 45.0), "Food item consumption restores hunger")
		_check(inventory_manager.get_count(&"food") == 1, "Successful food consumption removes one inventory item")
		player.set("thirst", 20.0)
		player.call("_consume_inventory_item", &"water", &"thirst", 40.0)
		_check(is_equal_approx(float(player.get("thirst")), 60.0), "Water item consumption restores the approved 40 thirst")
		_check(inventory_manager.get_count(&"water") == 1, "Successful water consumption removes one inventory item")
		player.set("hunger", 100.0)
		player.call("_consume_inventory_item", &"food", &"hunger", 35.0)
		_check(inventory_manager.get_count(&"food") == 1, "Full survival stat does not consume inventory food")

		player.global_position = (safehouse as Node3D).global_position
		_check(bool(safehouse.call("upgrade", player)), "Safehouse upgrades when the required scrap is available")
		_check(int(safehouse.get("progress_level")) == 1, "Safehouse progression reaches its single MVP upgrade level")
		_check(safehouse.get_node("UpgradeVisual").visible, "Safehouse upgrade displays its visible barricade outcome")
		_check(inventory_manager.get_count(&"scrap") == 0, "Safehouse upgrade consumes the required scrap")
		_check(not bool(safehouse.call("upgrade", player)), "Safehouse cannot exceed its MVP progression cap")
		_check(session_controller.complete_at_safehouse(), "Supply objective completes with food and water at the safehouse")
		_check(session_controller.objective_completed, "Session records the completed supply-run objective")
		hud.call("_refresh_status")
		_check(status_label.text.contains("OBJECTIVE COMPLETE"), "HUD displays the completed supply-run objective")
		safehouse.call("interact", player)
		_check(str(player.get("interaction_message")).contains("SUPPLY RUN COMPLETE"), "Safehouse return reports the completed supply run")
		var final_pickup_payload: Variant = save_manager.call("_read_normalized_payload", SAVE_PATH)
		print("PICKUP_FINAL_SAVE_DIAG: payload=%s live_food=%s live_water=%s" % [str(final_pickup_payload.get("collected_pickups", {}) if final_pickup_payload is Dictionary else {}), str(food_pickup.get("collected")), str(water_pickup.get("collected"))])
		zombie.call("take_damage", 100)
		_check(bool(zombie.get("is_dead")), "Zombie can enter its defeated state before persistence restore")

		var pause_overlay: Control = pause_menu.get_node_or_null("PauseOverlay") as Control
		_check(pause_overlay != null, "Pause menu creates its overlay")
		if pause_overlay != null:
			pause_menu.call("_set_paused", true)
			_check(paused and pause_overlay.visible, "Pause menu pauses the game and shows its overlay")
			pause_menu.call("_set_paused", false)
			_check(not paused and not pause_overlay.visible, "Resume clears pause state and hides the overlay")

		inventory_manager.clear()
		session_controller.objective_completed = false
		safehouse.call("restore_progress", 0)
		food_cache.call("restore_searched", false)
		water_cache.call("restore_searched", false)
		scrap_cache.call("restore_searched", false)
		food_pickup.call("restore_collected", false)
		water_pickup.call("restore_collected", false)
		print("PICKUP_PRELOAD_DIAG: food_id=%s food=%s food_visual=%s water_id=%s water=%s water_visual=%s" % [str(food_pickup.get("persistent_id")), str(food_pickup.get("collected")), str(food_pickup.get_node("Visual").visible), str(water_pickup.get("persistent_id")), str(water_pickup.get("collected")), str(water_pickup.get_node("Visual").visible)])
		_check(save_manager.call("load_game", player), "Versioned save restores the MVP world-state snapshot")
		print("PICKUP_POSTLOAD_DIAG: food_id=%s food=%s food_visual=%s water_id=%s water=%s water_visual=%s" % [str(food_pickup.get("persistent_id")), str(food_pickup.get("collected")), str(food_pickup.get_node("Visual").visible), str(water_pickup.get("persistent_id")), str(water_pickup.get("collected")), str(water_pickup.get_node("Visual").visible)])
		await process_frame
		_check(inventory_manager.get_count(&"food") == 1 and inventory_manager.get_count(&"water") == 1, "Save/load restores remaining inventory quantities")
		_check(inventory_manager.get_count(&"scrap") == 0, "Save/load preserves consumed shelter upgrade materials")
		_check(bool(food_cache.get("searched")) and bool(water_cache.get("searched")) and bool(scrap_cache.get("searched")), "Save/load restores each searchable container state")
		_check(bool(food_pickup.get("collected")) and bool(water_pickup.get("collected")), "Save/load restores consumed loose pickup states")
		_check(not food_pickup.get_node("Visual").visible and not water_pickup.get_node("Visual").visible, "Restored collected pickups remain hidden and cannot be reused")
		_check(int(safehouse.get("progress_level")) == 1, "Save/load restores safehouse progression")
		_check(session_controller.objective_completed, "Save/load restores completed objective state")
		_check(int(zombie.get("health")) == 23 and not bool(zombie.get("is_dead")) and zombie.visible, "Save/load restores living zombie health and visibility")

		zombie.global_position = player.global_position + Vector3(0.0, 0.0, 1.0)
		zombie.set("attack_cooldown", 0.0)
		zombie.call("_physics_process", 0.1)
		simulation_clock.simulation_time_usec += 1_000_000
		zombie.set("attack_cooldown", 0.0)
		zombie.call("_physics_process", 0.1)
		_check(encounter_coordinator.get_current_encounter_id() > 0, "Zombie attack starts a tracked encounter before bite registration")
		_check(zombie_infection_system.get_stage() == &"active", "Two successful bite events create an active unresolved infection case")
		_check(injury_system.get_active_injuries().size() == 2, "Each bite creates its own independent persistent physical wound")
		var bite_defaults_valid: bool = true
		var bite_default_count: int = 0
		for injury in injury_system.get_active_injuries():
			if str(injury["family"]) == "wound_bite":
				bite_default_count += 1
				if str(injury["severity"]) != "minor" or str(injury["location"]) != "other":
					bite_defaults_valid = false
		_check(bite_default_count == 2 and bite_defaults_valid, "Basic zombie bites create the approved minor/other physical injury default")
		_check(int(safehouse.call("start_medical_treatment", player)) == 3, "Shelter starts independent bite-wound and doctor infection treatments")
		var treated_bites: int = 0
		for injury in injury_system.get_active_injuries():
			if str(injury["family"]) == "wound_bite" and str(injury["status"]) == "under_treatment":
				treated_bites += 1
		_check(treated_bites == 2, "Physical bite-wound treatment is separate from infection treatment")
		inventory_manager.add_item(&"zombie_antibiotic", 1)
		_check(treatment_system.use_special_anti_infection_medicine(), "Special anti-infection medicine can clear active infection")
		_check(zombie_infection_system.get_stage() == &"clear", "Anti-infection medicine clears infection without erasing physical bite wounds")
		_check(injury_system.get_active_injuries().size() == 2, "Clearing infection leaves independent physical injury cases intact")
		_check(treatment_system.get_active_treatment_count() == 2, "Clearing infection cancels only its doctor treatment, not wound treatments")
		_check(_has_physical_key_binding(&"start_rest", KEY_J), "Rest action is bound to J")
		_check(_has_physical_key_binding(&"start_sleep", KEY_K), "Safe sleep action is bound to K")
		_check(_has_physical_key_binding(&"start_treatment", KEY_T), "Medical treatment action is bound to T")
		_check(_has_physical_key_binding(&"use_general_medicine", KEY_M), "General medicine is bound to M")
		_check(_has_physical_key_binding(&"use_zombie_antibiotic", KEY_N), "Zombie anti-infection medicine is bound to N")
		_check(_has_physical_key_binding(&"pause", KEY_ESCAPE), "Pause action is bound to Escape")
		_check(_has_physical_key_binding(&"consume_food", KEY_F), "Food consumption is bound to F")
		_check(_has_physical_key_binding(&"consume_water", KEY_G), "Water consumption is bound to G")
		_check(_has_physical_key_binding(&"upgrade_shelter", KEY_B), "Shelter upgrade is bound to B")

	if not _restore_existing_save_files():
		failures += 1
		push_error("Unable to restore all original save artifacts after smoke test.")
	if failures == 0:
		print("AFTER ZERO SMOKE TEST: ALL CHECKS PASSED")
		quit(0)
	else:
		push_error("AFTER ZERO SMOKE TEST: %d CHECK(S) FAILED" % failures)
		quit(1)


func _diagnose_save_artifact(label: String) -> void:
	print("SAVE_DIAG_BEGIN: " + label)
	print("SAVE_DIAG_CLOCK: " + str(simulation_clock.snapshot()))
	print("SAVE_DIAG_LIFECYCLE: " + str(world_session_coordinator.lifecycle))
	if not FileAccess.file_exists(TEMP_PATH):
		print("SAVE_DIAG_TEMP: missing")
		return
	var diagnostic_file := FileAccess.open(TEMP_PATH, FileAccess.READ)
	if diagnostic_file == null:
		print("SAVE_DIAG_TEMP: open_failed")
		return
	var raw: String = diagnostic_file.get_as_text()
	diagnostic_file.close()
	var envelope: Variant = JSON.parse_string(raw)
	print("SAVE_DIAG_TEMP: bytes=%d json_valid=%s decoded_type=%s" % [raw.to_utf8_buffer().size(), str(envelope != null), type_string(typeof(save_manager.call("_decode_save_artifact", raw)))])
	if envelope is Dictionary:
		var record_text: String = str(envelope.get("record_bytes", ""))
		var record_variant: Variant = JSON.parse_string(record_text)
		var preserved_variant: Variant = save_manager.call("_parse_json_preserving_integers", record_text)
		print("SAVE_DIAG_ENVELOPE: keys=%s schema=%s length=%s record_bytes=%d record_json_valid=%s preserved_type=%s" % [str(envelope.keys()), str(envelope.get("record_schema_version", null)), str(envelope.get("record_length", null)), record_text.to_utf8_buffer().size(), str(record_variant != null), type_string(typeof(preserved_variant))])
		if record_variant is Dictionary:
			print("SAVE_DIAG_PAYLOAD: version=%s sim_time=%s pending=%s remainder=%s" % [str(record_variant.get("version", null)), str(record_variant.get("simulation_time_usec", null)), str(record_variant.get("pending_simulation_usec", null)), str(record_variant.get("simulation_step_remainder_usec", null))])
	print("SAVE_DIAG_END: " + label)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)


func _has_physical_key_binding(action_name: StringName, keycode: Key) -> bool:
	if not InputMap.has_action(action_name):
		return false
	for event in InputMap.action_get_events(action_name):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.physical_keycode == keycode:
				return true
	return false


func _preserve_existing_save_files() -> bool:
	var save_path: String = SAVE_PATH
	var temp_path: String = TEMP_PATH
	var backup_path: String = BACKUP_PATH
	original_save_existed = FileAccess.file_exists(save_path)
	original_temp_existed = FileAccess.file_exists(temp_path)
	original_backup_existed = FileAccess.file_exists(backup_path)
	if original_save_existed:
		original_save_moved = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(save_path),
			ProjectSettings.globalize_path(save_path + ".test-preserved")
		) == OK
		if not original_save_moved:
			return false
	if original_temp_existed:
		original_temp_moved = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(temp_path),
			ProjectSettings.globalize_path(temp_path + ".test-preserved")
		) == OK
		if not original_temp_moved:
			return false
	if original_backup_existed:
		original_backup_moved = DirAccess.rename_absolute(
			ProjectSettings.globalize_path(backup_path),
			ProjectSettings.globalize_path(backup_path + ".test-preserved")
		) == OK
		if not original_backup_moved:
			return false
	return true


func _restore_existing_save_files() -> bool:
	var save_path: String = SAVE_PATH
	var temp_path: String = TEMP_PATH
	var backup_path: String = BACKUP_PATH
	var restored: bool = true
	if FileAccess.file_exists(save_path) and (not original_save_existed or original_save_moved):
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(save_path)) != OK:
			push_error("Unable to remove smoke-test primary save artifact.")
			restored = false
	if FileAccess.file_exists(temp_path) and (not original_temp_existed or original_temp_moved):
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(temp_path)) != OK:
			push_error("Unable to remove smoke-test temporary save artifact.")
			restored = false
	if FileAccess.file_exists(backup_path) and (not original_backup_existed or original_backup_moved):
		if DirAccess.remove_absolute(ProjectSettings.globalize_path(backup_path)) != OK:
			push_error("Unable to remove smoke-test backup artifact.")
			restored = false
	if original_save_moved:
		if DirAccess.rename_absolute(
			ProjectSettings.globalize_path(save_path + ".test-preserved"),
			ProjectSettings.globalize_path(save_path)
		) != OK:
			push_error("Unable to restore original primary save artifact.")
			restored = false
	if original_temp_moved:
		if DirAccess.rename_absolute(
			ProjectSettings.globalize_path(temp_path + ".test-preserved"),
			ProjectSettings.globalize_path(temp_path)
		) != OK:
			push_error("Unable to restore original temporary save artifact.")
			restored = false
	if original_backup_moved:
		if DirAccess.rename_absolute(
			ProjectSettings.globalize_path(backup_path + ".test-preserved"),
			ProjectSettings.globalize_path(backup_path)
		) != OK:
			push_error("Unable to restore original backup save artifact.")
			restored = false
	if original_save_existed and not original_save_moved and not FileAccess.file_exists(save_path):
		push_error("Original primary save artifact is missing after preservation failure.")
		restored = false
	if original_temp_existed and not original_temp_moved and not FileAccess.file_exists(temp_path):
		push_error("Original temporary save artifact is missing after preservation failure.")
		restored = false
	if original_backup_existed and not original_backup_moved and not FileAccess.file_exists(backup_path):
		push_error("Original backup save artifact is missing after preservation failure.")
		restored = false
	return restored
