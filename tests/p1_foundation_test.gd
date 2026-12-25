extends SceneTree
class_name P1FoundationTestLoop
## Deterministic P1 foundation checks. Run with --main-loop P1FoundationTestLoop.

var failures: int = 0
var checks: int = 0
var death_events: int = 0
var barrier_events: int = 0


var health_authority: Variant
var simulation_clock: Variant
var survival_state: Variant
var injury_system: Variant
var zombie_infection_system: Variant
var treatment_system: Variant
var world_session_coordinator: Variant

var inventory_manager: Variant
var encounter_coordinator: Variant

func _initialize() -> void:
	inventory_manager = root.get_node("InventoryManager")
	encounter_coordinator = root.get_node("EncounterCoordinator")
	health_authority = root.get_node("HealthAuthority")
	simulation_clock = root.get_node("SimulationClock")
	survival_state = root.get_node("SurvivalState")
	injury_system = root.get_node("InjurySystem")
	zombie_infection_system = root.get_node("ZombieInfectionSystem")
	treatment_system = root.get_node("TreatmentSystem")
	world_session_coordinator = root.get_node("WorldSessionCoordinator")
	call_deferred("_run")


func _run() -> void:
	_check(root.get_node_or_null("SimulationClock") != null, "SimulationClock autoload exists")
	_check(root.get_node_or_null("WorldSessionCoordinator") != null, "WorldSessionCoordinator autoload exists")
	_check(root.get_node_or_null("HealthAuthority") != null, "HealthAuthority autoload exists")
	_check(root.get_node_or_null("InjurySystem") != null, "InjurySystem autoload exists")
	_check(root.get_node_or_null("EncounterCoordinator") != null, "EncounterCoordinator autoload exists")
	_check(root.get_node_or_null("ZombieInfectionSystem") != null, "ZombieInfectionSystem autoload exists")
	_check(root.get_node_or_null("TreatmentSystem") != null, "TreatmentSystem autoload exists")
	_check(load("res://scenes/main.tscn") is PackedScene, "Main world scene and its P1 producers load as a PackedScene")
	_check(load("res://scenes/doctor.tscn") is PackedScene, "Shelter doctor scene loads")
	_check(load("res://scenes/contaminated_water_source.tscn") is PackedScene, "Contaminated water source scene loads")
	_check(load("res://scenes/injury_hazard.tscn") is PackedScene, "Impact/burn hazard scene loads")

	# Prepared restore plans are isolated deep copies and cannot be cross-committed.
	var health_source: Dictionary = health_authority.snapshot()
	var health_plan: Dictionary = health_authority.prepare_restore(health_source)
	health_source["applied_event_ids"]["prepare_probe"] = true
	_check(not health_plan["snapshot"]["applied_event_ids"].has("prepare_probe"), "HealthAuthority preparation deep-copies nested deduplication state")
	_check(not health_authority.commit_prepared_restore({"participant": "inventory_manager", "snapshot": health_plan["snapshot"]}), "HealthAuthority rejects another participant's prepared plan")
	var survival_source: Dictionary = survival_state.snapshot()
	var survival_plan: Dictionary = survival_state.prepare_restore(survival_source)
	survival_source["general_illness"]["prepare_probe"] = true
	_check(not survival_plan["snapshot"]["general_illness"].has("prepare_probe"), "SurvivalState preparation isolates nested illness state")
	var injury_source: Array[Dictionary] = injury_system.snapshot()
	var injury_plan: Dictionary = injury_system.prepare_restore(injury_source)
	_check(injury_plan is Dictionary and not injury_plan.is_empty(), "InjurySystem produces a validated prepared plan")
	var infection_source: Dictionary = zombie_infection_system.snapshot()
	var infection_plan: Dictionary = zombie_infection_system.prepare_restore(infection_source)
	infection_source["seen_bite_event_ids"]["prepare_probe"] = true
	_check(not infection_plan["snapshot"]["seen_bite_event_ids"].has("prepare_probe"), "ZombieInfectionSystem preparation isolates event receipts")
	var inventory_source: Dictionary = inventory_manager.snapshot()
	var inventory_plan: Dictionary = inventory_manager.prepare_restore(inventory_source)
	inventory_source["prepare_probe"] = 1
	_check(not inventory_plan["snapshot"].has("prepare_probe"), "InventoryManager preparation deep-copies item state")
	var clock_source: Dictionary = simulation_clock.snapshot()
	var clock_plan: Dictionary = simulation_clock.prepare_restore(clock_source)
	clock_source["simulation_time_usec"] = 1
	clock_source["pending_simulation_usec"] = 1_000_000
	_check(int(clock_plan["snapshot"]["simulation_time_usec"]) != 1, "SimulationClock preparation isolates committed timing state")
	_check(int(clock_plan["snapshot"]["pending_simulation_usec"]) != 1_000_000, "SimulationClock preparation isolates pending backlog state")
	var medical_plan: Dictionary = treatment_system.prepare_medical_restore({"facility_level": treatment_system.facility_level, "doctor_present": treatment_system.doctor_present})
	var treatments_plan: Dictionary = treatment_system.prepare_treatments_restore(treatment_system.treatments)
	_check(not medical_plan.is_empty() and not treatments_plan.is_empty(), "TreatmentSystem prepares medical and treatment participants independently")

	# Coordinator notification barrier: candidate events stay private until activation.
	health_authority.health_changed.connect(_on_barrier_health_changed)
	var barrier_generation: int = world_session_coordinator.begin_restore()
	_check(barrier_generation > 0, "Coordinator begins a generation-scoped restore")
	_check(world_session_coordinator.advance_restore(barrier_generation, world_session_coordinator.Lifecycle.NORMALIZING), "Coordinator advances to normalization")
	_check(world_session_coordinator.advance_restore(barrier_generation, world_session_coordinator.Lifecycle.VALIDATING), "Coordinator advances to validation")
	_check(world_session_coordinator.advance_restore(barrier_generation, world_session_coordinator.Lifecycle.PREPARING), "Coordinator advances to preparation")
	_check(world_session_coordinator.advance_restore(barrier_generation, world_session_coordinator.Lifecycle.COMMITTING), "Coordinator advances to commit")
	health_authority.set_health(90.0)
	_check(barrier_events == 0, "Domain notifications remain buffered during restore commit")
	_check(world_session_coordinator.complete_restore(barrier_generation), "Coordinator activates a committed restore")
	_check(barrier_events == 1, "Buffered candidate notification flushes after activation")
	_check(not world_session_coordinator.advance_restore(barrier_generation, world_session_coordinator.Lifecycle.NORMALIZING), "Completed generation cannot advance again")

	# A rollback publishes only the restored state, never the abandoned candidate state.
	var rollback_generation: int = world_session_coordinator.begin_restore()
	world_session_coordinator.advance_restore(rollback_generation, world_session_coordinator.Lifecycle.NORMALIZING)
	world_session_coordinator.advance_restore(rollback_generation, world_session_coordinator.Lifecycle.VALIDATING)
	world_session_coordinator.advance_restore(rollback_generation, world_session_coordinator.Lifecycle.PREPARING)
	world_session_coordinator.advance_restore(rollback_generation, world_session_coordinator.Lifecycle.COMMITTING)
	health_authority.set_health(80.0)
	world_session_coordinator.discard_pending_notifications()
	health_authority.set_health(100.0)
	_check(world_session_coordinator.complete_rollback(rollback_generation, true, true), "Coordinator completes a successful rollback")
	_check(barrier_events == 2, "Successful rollback publishes restored-state notification only")

	var failed_rollback_generation: int = world_session_coordinator.begin_restore()
	world_session_coordinator.advance_restore(failed_rollback_generation, world_session_coordinator.Lifecycle.NORMALIZING)
	world_session_coordinator.advance_restore(failed_rollback_generation, world_session_coordinator.Lifecycle.VALIDATING)
	world_session_coordinator.advance_restore(failed_rollback_generation, world_session_coordinator.Lifecycle.PREPARING)
	world_session_coordinator.advance_restore(failed_rollback_generation, world_session_coordinator.Lifecycle.COMMITTING)
	health_authority.set_health(70.0)
	_check(not world_session_coordinator.complete_rollback(failed_rollback_generation, false, true), "Coordinator rejects a failed rollback")
	_check(world_session_coordinator.lifecycle == world_session_coordinator.Lifecycle.NO_ACTIVE_WORLD and not simulation_clock.simulation_enabled, "Failed rollback leaves world inactive and clock disabled")
	_check(barrier_events == 2, "Failed rollback discards all untrusted candidate notifications")
	world_session_coordinator.invalidate_pending_restore()
	health_authority.health_changed.disconnect(_on_barrier_health_changed)
	health_authority.reset()

	_check(world_session_coordinator.begin_snapshot(), "Coordinator opens a quiescent save snapshot boundary")
	_check(not simulation_clock.simulation_enabled and not world_session_coordinator.is_active(), "Snapshot boundary pauses simulation and closes world activation")
	_check(world_session_coordinator.begin_restore() < 0, "Restore cannot overlap a save snapshot boundary")
	world_session_coordinator.end_snapshot()
	_check(world_session_coordinator.is_active(), "Snapshot boundary returns coordinator to active state")
	if root.get_node_or_null("SimulationClock") == null or root.get_node_or_null("HealthAuthority") == null:
		_finish()
		return

	root.get_tree().paused = false
	simulation_clock.reset_clock()
	simulation_clock._process(0.1)
	_check(simulation_clock.simulation_time_usec == 1_000_000, "12x active clock advances one fixed in-game second per 0.1 real seconds")
	_check(simulation_clock.simulation_step_remainder_usec == 200_000, "Clock preserves fractional fixed-step remainder")
	simulation_clock._process(0.1)
	_check(simulation_clock.simulation_time_usec == 2_000_000, "Clock advances deterministically across frames")
	_check(simulation_clock.simulation_step_remainder_usec == 400_000, "Clock remainder accumulates without rounding loss")

	root.get_tree().paused = true
	var paused_time: int = simulation_clock.simulation_time_usec
	simulation_clock._process(0.25)
	_check(simulation_clock.simulation_time_usec == paused_time, "Paused clock does not advance")
	root.get_tree().paused = false

	simulation_clock.reset_clock()
	simulation_clock._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not simulation_clock.simulation_enabled and root.get_tree().paused, "Application focus loss immediately pauses the authoritative clock")
	simulation_clock._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(not simulation_clock.simulation_enabled and root.get_tree().paused, "Regaining application focus never auto-resumes gameplay")
	root.get_tree().paused = false
	simulation_clock.set_simulation_enabled(true)
	simulation_clock.reset_clock()
	simulation_clock._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(not simulation_clock.simulation_enabled and root.get_tree().paused, "OS application suspension pauses gameplay")
	simulation_clock._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check(not simulation_clock.simulation_enabled and root.get_tree().paused, "OS application resume requires explicit player resumption")
	root.get_tree().paused = false
	simulation_clock.set_simulation_enabled(true)
	simulation_clock.reset_clock()

	simulation_clock.reset_clock()
	simulation_clock.set_sleep_rest_mode(true)
	simulation_clock._process(0.1)
	_check(simulation_clock.simulation_time_usec == 6_000_000, "60x sleep/rest clock advances six in-game seconds per 0.1 real seconds")
	simulation_clock.set_sleep_rest_mode(false)
	simulation_clock.reset_clock()
	simulation_clock.set_sleep_rest_mode(true)
	simulation_clock._process(0.5)
	_check(simulation_clock.simulation_time_usec == 6_000_000, "60x frame processes no more than six fixed steps")
	_check(simulation_clock.pending_simulation_usec == 24_000_000, "60x half-second hitch preserves all 24 unprocessed whole seconds")
	_check(simulation_clock.simulation_step_remainder_usec == 0, "Whole-step backlog remains separate from the sub-second remainder")
	var backlog_snapshot: Dictionary = simulation_clock.snapshot()
	simulation_clock.reset_clock()
	_check(simulation_clock.restore_snapshot(backlog_snapshot), "Clock snapshot restores a valid pending backlog")
	_check(simulation_clock.pending_simulation_usec == 24_000_000, "Clock snapshot preserves pending simulation time")
	simulation_clock._process(0.1)
	_check(simulation_clock.simulation_time_usec == 12_000_000 and simulation_clock.pending_simulation_usec == 24_000_000, "Subsequent frame drains backlog at the six-step cap without dropping new elapsed time")
	simulation_clock.reset_clock()
	var aligned_clock_time: int = simulation_clock.simulation_time_usec
	_check(not simulation_clock.restore_clock(1, 0) and simulation_clock.simulation_time_usec == aligned_clock_time, "Clock rejects off-quantum restore without mutating live time")
	_check(not simulation_clock.restore_clock(2_000_000, 999_999, 1), "Clock rejects a pending backlog that is not a whole-step multiple")
	_check(simulation_clock.restore_clock(2_000_000, 999_999, 3_000_000), "Clock restores aligned time, pending whole steps and fractional remainder")
	var overflowing_clock_snapshot: Dictionary = simulation_clock.snapshot()
	overflowing_clock_snapshot["simulation_time_usec"] = 854_000_000
	overflowing_clock_snapshot["pending_simulation_usec"] = 9_223_372_036_000_000_000
	overflowing_clock_snapshot["simulation_step_remainder_usec"] = 999_999
	_check(not simulation_clock.is_valid_snapshot(overflowing_clock_snapshot), "Clock rejects a snapshot whose effective accepted time exceeds signed 64-bit capacity")
	simulation_clock.pending_simulation_usec = 3_000_000
	simulation_clock.simulation_step_remainder_usec = 250_000
	var time_before_long_stall: int = simulation_clock.simulation_time_usec
	simulation_clock._process(0.500001)
	_check(simulation_clock.simulation_time_usec == time_before_long_stall, "Long-stall frame does not advance committed simulation time")
	_check(simulation_clock.pending_simulation_usec == 3_000_000 and simulation_clock.simulation_step_remainder_usec == 250_000, "Long-stall rejection preserves previously accepted backlog and remainder")
	root.get_tree().paused = false
	simulation_clock.set_simulation_enabled(true)
	simulation_clock.reset_clock()

	survival_state.reset()
	survival_state.set_hunger(60.0)
	survival_state.set_thirst(40.0)
	survival_state.set_hunger(NAN)
	survival_state.set_thirst(INF)
	_check(is_equal_approx(survival_state.hunger, 60.0) and is_equal_approx(survival_state.thirst, 40.0), "Non-finite hunger/thirst inputs are rejected without mutating canonical needs")
	survival_state.reset()
	survival_state.fatigue = 50.0
	_check(survival_state.start_rest(), "Rest can begin without imposing the sleep safety restriction")
	survival_state._on_simulation_step(2 * 3_600_000_000)
	_check(is_equal_approx(survival_state.fatigue, 70.0), "Two-hour rest restores twenty fatigue points")
	_check(not survival_state.is_resting and not simulation_clock.sleep_rest_mode, "Rest automatically ends after two in-game hours")

	survival_state.reset()
	survival_state.fatigue = 50.0
	_check(not survival_state.start_sleep(false), "Sleep is rejected in an unsafe location")
	_check(survival_state.start_sleep(true), "Sleep starts in a safe location")
	survival_state._on_simulation_step(8 * 3_600_000_000)
	_check(is_equal_approx(survival_state.fatigue, 100.0), "Eight-hour sleep restores the fatigue deficit proportionally")
	_check(not survival_state.is_resting and not simulation_clock.sleep_rest_mode, "Sleep automatically ends after eight in-game hours")

	survival_state.reset()
	encounter_coordinator.reset()
	encounter_coordinator.report_zombie_state("p1_rest_interrupt_zombie", &"pursue")
	_check(not survival_state.start_sleep(true) and not survival_state.start_rest(), "Sleep and rest are rejected while a direct threat is active")
	encounter_coordinator.report_zombie_state("p1_rest_interrupt_zombie", &"idle")
	_check(survival_state.start_rest(), "Rest can begin once direct pursuit ends during the encounter safe-exit window")
	encounter_coordinator.report_zombie_state("p1_rest_interrupt_zombie", &"pursue")
	_check(not survival_state.is_resting and not simulation_clock.sleep_rest_mode, "Renewed pursuit interrupts rest before encounter closure")
	encounter_coordinator.report_zombie_state("p1_rest_interrupt_zombie", &"idle")
	encounter_coordinator.reset()
	survival_state.reset()

	survival_state.set_environment_snapshot(2.0, false, false, false, false, false, false, false, false)
	survival_state._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(survival_state.environmental_exposure_index, 1.0), "Cold exposure accumulates at the provisional integration rate")
	survival_state.reset()
	survival_state.set_environment_snapshot(4.5, false, false, false, false, false, false, false, false)
	survival_state._advance_environment(3_600_000_000)
	_check(survival_state.environmental_exposure_index > 0.0, "Every ambient temperature below the approved 5°C cold threshold triggers exposure")
	survival_state.reset()
	survival_state.set_environment_snapshot(0.5, false, false, false, false, false, false, false, false)
	survival_state._advance_environment(3_600_000_000)
	_check(survival_state.environmental_exposure_index > 0.0, "Fractional temperatures above zero but below 1°C remain inside the cold danger band")
	survival_state.reset()
	survival_state.set_environment_snapshot(30.5, false, false, false, false, false, false, false, false)
	survival_state._advance_environment(3_600_000_000)
	_check(survival_state.environmental_exposure_index > 0.0, "Every ambient temperature above the approved 30°C heat threshold triggers exposure")
	survival_state.reset()
	survival_state.set_environment_snapshot(5.0, false, false, false, false, false, false, false, false)
	survival_state._advance_environment(3_600_000_000)
	survival_state.set_environment_snapshot(30.0, false, false, false, false, false, false, false, false)
	survival_state._advance_environment(3_600_000_000)
	_check(is_equal_approx(survival_state.environmental_exposure_index, 0.0), "Exact approved 5°C and 30°C boundaries remain outside the danger bands")
	survival_state.set_environment_snapshot(2.0, true, true, true, false, false, false, false, false)
	survival_state._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(survival_state.environmental_exposure_index, 0.0875), "Provisional clothing, shelter and heat-source coefficients compose multiplicatively")
	survival_state.reset()
	survival_state.set_environment_snapshot(2.0, false, false, false, true, true, true, false, false)
	survival_state._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(survival_state.environmental_exposure_index, 1.953125), "Provisional wind, rain and wetness coefficients compose multiplicatively")
	survival_state.reset()
	survival_state.environmental_exposure_index = 10.0
	survival_state.set_environment_snapshot(20.0, false, true, false, false, false, false, true, true)
	survival_state._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(survival_state.environmental_exposure_index, 7.0), "Suitable shelter and conditions recover three exposure points per hour")
	health_authority.reset()
	survival_state.reset()
	survival_state.environmental_exposure_index = 75.0
	survival_state._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(health_authority.current_health, 99.0), "Provisional exposure-index 75 damage rate is routed through HealthAuthority")
	health_authority.reset()
	survival_state.environmental_exposure_index = 90.0
	survival_state._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(health_authority.current_health, 98.0), "Provisional exposure-index 90 damage rate is routed through HealthAuthority")
	health_authority.reset()
	survival_state.reset()

	simulation_clock.reset_clock()
	_check(survival_state.expose_to_contaminated_water("p1_illness_exposure_1"), "Contaminated water creates one general illness case")
	_check(survival_state.has_contaminated_water_event("p1_illness_exposure_1"), "Contaminated-water event identity is queryable for persistent source consumption")
	_check(not survival_state.expose_to_contaminated_water("p1_illness_exposure_1"), "A persisted contaminated-water source event cannot be consumed twice")
	survival_state.end_contaminated_water_exposure()
	_check(not bool(survival_state.general_illness["contamination_active"]), "One-shot drinking exposure ends immediately so later recovery is possible")
	survival_state.end_contaminated_water_exposure()
	_check(str(survival_state.general_illness["severity"]) == "mild", "General illness begins at mild stage")
	simulation_clock.simulation_time_usec = 12 * 3_600_000_000
	survival_state._on_simulation_step(1_000_000)
	_check(str(survival_state.general_illness["severity"]) == "serious", "Untreated mild illness advances after twelve in-game hours")
	simulation_clock.simulation_time_usec = 36 * 3_600_000_000
	survival_state._on_simulation_step(1_000_000)
	_check(str(survival_state.general_illness["severity"]) == "critical", "Untreated serious illness advances after twenty-four additional in-game hours")
	simulation_clock.simulation_time_usec = 84 * 3_600_000_000
	var health_before_critical_damage: float = health_authority.current_health
	survival_state._on_simulation_step(3_600_000_000)
	_check(health_authority.current_health < health_before_critical_damage, "Critical illness begins ongoing Health damage after its forty-eight-hour response window")

	survival_state.reset()
	simulation_clock.reset_clock()
	survival_state.expose_to_contaminated_water("p1_illness_recovery_1")
	survival_state.end_contaminated_water_exposure()
	survival_state.activate_general_medicine()
	survival_state.start_rest()
	_check(survival_state.begin_general_illness_recovery(true, true), "Clean water and rest can begin gradual general-illness recovery")
	survival_state._on_simulation_step(6 * 3_600_000_000)
	_check(str(survival_state.general_illness["severity"]) == "recovered", "General medicine doubles mild recovery to six in-game hours")
	survival_state.reset()
	simulation_clock.reset_clock()
	survival_state.expose_to_contaminated_water("p1_illness_reexposure_1")
	survival_state.end_contaminated_water_exposure()
	survival_state.activate_general_medicine()
	survival_state.start_rest()
	survival_state.begin_general_illness_recovery(true, true)
	survival_state._on_simulation_step(2 * 3_600_000_000)
	var illness_remaining_before_reexposure: int = int(survival_state.general_illness["recovery_remaining_usec"])
	survival_state.expose_to_contaminated_water("p1_illness_reexposure_2")
	_check(str(survival_state.general_illness["severity"]) == "serious", "Renewed contamination worsens the same unresolved illness case")
	_check(bool(survival_state.general_illness["medicine_active"]), "Renewed contamination preserves the active general-medicine effect")
	var illness_remaining_during_reexposure: int = int(survival_state.general_illness["recovery_remaining_usec"])
	survival_state._on_simulation_step(2 * 3_600_000_000)
	_check(int(survival_state.general_illness["recovery_remaining_usec"]) == illness_remaining_during_reexposure, "Renewed contamination pauses recovery without wasting medicine")
	_check(illness_remaining_during_reexposure >= illness_remaining_before_reexposure, "Worsened illness preserves or increases remaining recovery time")
	survival_state.end_contaminated_water_exposure()
	survival_state._on_simulation_step(12 * 3_600_000_000)
	_check(str(survival_state.general_illness["severity"]) == "recovered", "Recovery resumes from remaining time after contamination stops")
	_check(survival_state.is_valid_snapshot(survival_state.snapshot()), "SurvivalState snapshot passes v6 structural validation")
	survival_state.reset()

	simulation_clock.reset_clock()
	simulation_clock._process(0.51)
	_check(root.get_tree().paused, "Frame stall over 500ms triggers emergency pause")
	_check(not simulation_clock.simulation_enabled, "Emergency pause disables simulation advancement")
	root.get_tree().paused = false
	simulation_clock.reset_clock()

	health_authority.reset()
	var first_damage: float = health_authority.apply_damage("p1_test_damage", 0.25, &"test")
	var duplicate_damage: float = health_authority.apply_damage("p1_test_damage", 0.25, &"test")
	_check(is_equal_approx(first_damage, 0.25), "Health authority preserves fractional damage")
	_check(is_equal_approx(duplicate_damage, 0.0), "Health authority applies each event ID only once")
	_check(is_equal_approx(health_authority.current_health, 99.75), "Fractional damage updates canonical Health")
	var healing: float = health_authority.apply_healing("p1_test_heal", 0.5, &"test")
	_check(is_equal_approx(healing, 0.25), "Healing clamps to maximum Health")
	_check(is_equal_approx(health_authority.current_health, 100.0), "Health remains bounded at 100")
	health_authority.reset()
	health_authority.player_died.connect(_on_test_player_died)
	health_authority.apply_damage("p1_test_lethal", 100.0, &"test")
	health_authority.set_health(0.0)
	_check(death_events == 1, "Central Health emits death exactly once at zero")
	health_authority.player_died.disconnect(_on_test_player_died)
	health_authority.reset()
	var periodic_first: float = health_authority.apply_periodic_damage("p1_periodic", 1, 0.25, &"test")
	var periodic_duplicate: float = health_authority.apply_periodic_damage("p1_periodic", 1, 0.25, &"test")
	var periodic_next: float = health_authority.apply_periodic_damage("p1_periodic", 2, 0.25, &"test")
	_check(is_equal_approx(periodic_first, 0.25), "Periodic Health damage preserves fractional values")
	_check(is_equal_approx(periodic_duplicate, 0.0), "Periodic Health damage rejects duplicate simulation timestamps")
	_check(is_equal_approx(periodic_next, 0.25), "Periodic Health damage accepts the next simulation timestamp")
	health_authority.reset()

	var injury_id: String = injury_system.add_injury("p1_leg_test", "impact", "serious", "leg")
	_check(not injury_id.is_empty(), "InjurySystem creates a validated independent injury case")
	_check(injury_system.has_source_event("p1_leg_test"), "InjurySystem exposes persistent source-event identity for one-shot hazards")
	_check(injury_system.add_injury("p1_leg_test", "impact", "serious", "leg").is_empty(), "InjurySystem rejects duplicate source events")
	_check(is_equal_approx(injury_system.get_movement_multiplier(), 0.9), "Serious leg injury applies its provisional movement penalty")
	var injury_snapshot: Array[Dictionary] = injury_system.snapshot()
	_check(injury_system.is_valid_snapshot(injury_snapshot), "InjurySystem snapshot passes structural validation")
	_check(injury_system.complete_injury(injury_id), "InjurySystem can complete an injury case")
	_check(is_equal_approx(injury_system.get_movement_multiplier(), 1.0), "Recovered injury no longer applies its functional penalty")
	health_authority.reset()
	survival_state.reset()
	survival_state.set_hunger(0.0)
	survival_state.set_thirst(0.0)
	survival_state.environmental_exposure_index = 75.0
	var critical_rate_injury: String = injury_system.add_injury("p1_damage_rate_test", "impact", "serious", "torso")
	_check(not critical_rate_injury.is_empty(), "Combined damage-rate fixture creates a serious torso injury")
	_check(is_equal_approx(health_authority.get_total_periodic_damage_rate_per_hour(), 4.25), "Health authority aggregates independent provisional active damage rates")
	_check(is_equal_approx(health_authority.get_estimated_time_to_zero_hours(), 100.0 / 4.25), "Critical rescue estimate uses current Health divided by combined damage rate")
	survival_state.reset()
	injury_system.reset()
	health_authority.reset()

	injury_system.reset()

	encounter_coordinator.reset()
	encounter_coordinator.report_zombie_state("zombie_a", &"pursue")
	_check(encounter_coordinator.encounter_active, "Pursuing zombie starts a tracked encounter")
	encounter_coordinator.report_zombie_state("zombie_a", &"idle")
	encounter_coordinator._on_simulation_step(9_000_000)
	_check(encounter_coordinator.encounter_active, "Encounter remains active before ten safe in-game seconds")
	encounter_coordinator.report_zombie_state("zombie_b", &"attack")
	encounter_coordinator._on_simulation_step(10_000_000)
	_check(encounter_coordinator.encounter_active, "A contributing attacking zombie resets the safe-exit timer")
	encounter_coordinator.report_zombie_state("zombie_b", &"idle")
	encounter_coordinator._on_simulation_step(10_000_000)
	_check(not encounter_coordinator.encounter_active, "Encounter closes after ten continuous safe in-game seconds")
	encounter_coordinator.reset()

	zombie_infection_system.reset()
	_check(not zombie_infection_system.register_bite("p1_bite_negative_encounter", -1), "Negative encounter identity is rejected before mutating infection state")
	_check(zombie_infection_system.infection_case.is_empty(), "Rejected encounter identity leaves infection state unchanged")
	_check(zombie_infection_system.register_bite("p1_bite_1"), "First bite creates an unresolved infection case")
	_check(zombie_infection_system.get_stage() == &"suspicious", "One bite remains in suspicious infection stage")
	_check(zombie_infection_system.register_bite("p1_bite_2"), "Second distinct bite is recorded")
	_check(zombie_infection_system.get_stage() == &"active", "Two unresolved bites enter active infection stage")
	_check(zombie_infection_system.get_active_deadline_usec() == simulation_clock.simulation_time_usec + 24 * 3_600_000_000, "Active infection receives the approved 24-hour treatment window")
	var valid_active_infection_snapshot: Dictionary = zombie_infection_system.snapshot()
	_check(zombie_infection_system.is_valid_snapshot(valid_active_infection_snapshot), "Active infection snapshot passes lifecycle and deadline validation")
	var invalid_infection_deadline_snapshot: Dictionary = valid_active_infection_snapshot.duplicate(true)
	invalid_infection_deadline_snapshot["infection_case"]["active_deadline_usec"] += 1
	_check(not zombie_infection_system.is_valid_snapshot(invalid_infection_deadline_snapshot), "Infection snapshot rejects a deadline inconsistent with the approved 24-hour window")
	var invalid_infection_bite_count_snapshot: Dictionary = valid_active_infection_snapshot.duplicate(true)
	invalid_infection_bite_count_snapshot["infection_case"]["bite_count"] = 1
	_check(not zombie_infection_system.is_valid_snapshot(invalid_infection_bite_count_snapshot), "Infection snapshot rejects an active stage with fewer than two bites")
	var invalid_false_bite_ledger: Dictionary = valid_active_infection_snapshot.duplicate(true)
	invalid_false_bite_ledger["seen_bite_event_ids"]["p1_bite_1"] = false
	_check(not zombie_infection_system.is_valid_snapshot(invalid_false_bite_ledger), "Infection snapshot rejects false entries in the persistent bite-event ledger")
	var invalid_missing_bite_ledger: Dictionary = valid_active_infection_snapshot.duplicate(true)
	invalid_missing_bite_ledger["seen_bite_event_ids"].erase("p1_bite_1")
	_check(not zombie_infection_system.is_valid_snapshot(invalid_missing_bite_ledger), "Infection snapshot rejects a bite count unsupported by distinct recorded bite events")
	zombie_infection_system.register_bite("p1_bite_3")
	zombie_infection_system.register_bite("p1_bite_4")
	zombie_infection_system.register_bite("p1_bite_5")
	_check(zombie_infection_system.get_stage() == &"critical", "Five unresolved bites enter critical infection stage")
	_check(zombie_infection_system.apply_special_medicine("p1_special_medicine"), "Special anti-infection medicine clears active/critical infection")
	_check(zombie_infection_system.get_stage() == &"clear", "Successful infection treatment clears the case and deadlines")
	_check(zombie_infection_system.is_valid_snapshot(zombie_infection_system.snapshot()), "Zombie infection snapshot passes structural validation")
	zombie_infection_system.reset()

	injury_system.reset()
	treatment_system.reset()
	var minor_injury: String = injury_system.add_injury("p1_treatment_minor", "impact", "minor", "leg")
	var bite_injury: String = injury_system.add_injury("p1_treatment_bite", "wound_bite", "serious", "other")
	treatment_system.configure_medical_support(0, false)
	_check(treatment_system.start_all_eligible_injury_treatments(true) == 1, "Treatment station starts eligible injuries and excludes bite wounds without a doctor")
	treatment_system.configure_medical_support(1, true)
	_check(treatment_system.start_all_eligible_injury_treatments(true) == 1, "Doctor enables separate bite-wound treatment")
	var bite_treatment: Dictionary = {}
	for treatment in treatment_system.treatments:
		if str(treatment["target_id"]) == bite_injury:
			bite_treatment = treatment
	_check(not bite_treatment.is_empty(), "Bite-wound treatment has its own persistent treatment record")
	_check(int(bite_treatment.get("duration_usec", 0)) == roundi(6.0 * 3_600_000_000.0 * 0.75 * 0.75), "Provisional facility and doctor treatment-time modifiers compose multiplicatively")
	_check(treatment_system.get_active_treatment_count() == 2, "Independent injury treatments run concurrently")
	var active_records: Array[Dictionary] = injury_system.get_active_injuries()
	var bite_record: Dictionary = {}
	for injury in active_records:
		if str(injury["id"]) == bite_injury:
			bite_record = injury
	_check(not bite_record.is_empty() and injury_system.get_health_damage_rate(bite_record) == 0.0, "Valid bite-wound treatment stops that wound's bleeding")
	var minor_treatment: Dictionary = {}
	for treatment in treatment_system.treatments:
		if str(treatment["target_id"]) == minor_injury:
			minor_treatment = treatment
	var minor_due: int = int(minor_treatment.get("due_at_usec", 0))
	var bite_due: int = int(bite_treatment.get("due_at_usec", 0))
	_check(bite_due < minor_due, "Doctor-assisted bite treatment finishes before the untreated-facility minor injury")
	simulation_clock.simulation_time_usec = bite_due
	treatment_system._on_simulation_step(1_000_000)
	_check(injury_system.get_active_injuries().size() == 1, "Completing the first treatment leaves the independent minor injury active")
	simulation_clock.simulation_time_usec = minor_due
	treatment_system._on_simulation_step(1_000_000)
	_check(injury_system.get_active_injuries().is_empty(), "Each independent injury completes on its own due time")
	_check(treatment_system.is_valid_snapshot(treatment_system.snapshot()), "Treatment snapshot passes structural validation")

	zombie_infection_system.reset()
	zombie_infection_system.register_bite("p1_doctor_bite_1")
	zombie_infection_system.register_bite("p1_doctor_bite_2")
	treatment_system.configure_medical_support(2, true)
	_check(treatment_system.start_doctor_infection_treatment(true), "Doctor can start the active-infection treatment at the shelter")
	var infection_treatment: Dictionary = treatment_system.treatments.back()
	_check(int(infection_treatment["duration_usec"]) == roundi(12.0 * 3_600_000_000.0 * 0.5 * 0.75), "Doctor infection treatment uses provisional facility and doctor time modifiers")
	simulation_clock.simulation_time_usec = int(infection_treatment["due_at_usec"])
	treatment_system._on_simulation_step(1_000_000)
	_check(zombie_infection_system.get_stage() == &"clear", "Doctor treatment clears active infection when completed before its deadline")

	zombie_infection_system.reset()
	treatment_system.reset()
	zombie_infection_system.register_bite("p1_deadline_bite_1")
	zombie_infection_system.register_bite("p1_deadline_bite_2")
	treatment_system.configure_medical_support(0, true)
	_check(treatment_system.start_doctor_infection_treatment(true), "Doctor treatment can begin before the active-infection deadline")
	var deadline_treatment_id: String = str(treatment_system.treatments.back()["id"])
	simulation_clock.simulation_time_usec = zombie_infection_system.get_active_deadline_usec()
	zombie_infection_system._on_simulation_step(1_000_000)
	_check(zombie_infection_system.get_stage() == &"critical", "Missing the active-infection deadline enters critical stage")
	var deadline_treatment_failed: bool = false
	for treatment in treatment_system.treatments:
		if str(treatment["id"]) == deadline_treatment_id:
			deadline_treatment_failed = str(treatment["status"]) == "failed"
	_check(deadline_treatment_failed, "Doctor treatment is cancelled when infection becomes critical")

	zombie_infection_system.reset()
	health_authority.reset()
	zombie_infection_system.register_bite("p1_fatal_bite_1")
	zombie_infection_system.register_bite("p1_fatal_bite_2")
	zombie_infection_system.register_bite("p1_fatal_bite_3")
	zombie_infection_system.register_bite("p1_fatal_bite_4")
	zombie_infection_system.register_bite("p1_fatal_bite_5")
	var critical_infection_deadline: int = zombie_infection_system.get_critical_deadline_usec()
	simulation_clock.simulation_time_usec = critical_infection_deadline
	zombie_infection_system._on_simulation_step(1_000_000)
	_check(health_authority.current_health == 0.0, "Expired untreated critical zombie infection kills only through central Health")
	_check(bool(zombie_infection_system.infection_case["expired"]), "Critical infection records its one-time expired state")
	zombie_infection_system.reset()
	health_authority.reset()

	zombie_infection_system.reset()
	treatment_system.reset()
	zombie_infection_system.register_bite("p1_medicine_bite_1")
	zombie_infection_system.register_bite("p1_medicine_bite_2")
	inventory_manager.add_item(&"zombie_antibiotic", 1)
	_check(treatment_system.use_special_anti_infection_medicine(), "Special anti-infection medicine is usable outside the shelter")
	_check(zombie_infection_system.get_stage() == &"clear", "Special anti-infection medicine clears active infection immediately")
	_check(inventory_manager.get_count(&"zombie_antibiotic") == 0, "Successful special medicine use consumes one dose")

	injury_system.reset()
	treatment_system.reset()
	zombie_infection_system.reset()
	inventory_manager.clear()

	var safehouse_scene: PackedScene = load("res://scenes/safehouse.tscn") as PackedScene
	_check(safehouse_scene != null, "Safehouse scene with doctor and medical facility loads")
	if safehouse_scene != null:
		var safehouse_instance: Node3D = safehouse_scene.instantiate() as Node3D
		root.add_child(safehouse_instance)
		safehouse_instance.call("restore_progress", 2)
		_check(treatment_system.facility_level == 2, "Safehouse level two configures the highest treatment-facility tier")
		_check(treatment_system.doctor_present, "Shelter doctor NPC is discovered as live medical support")
		safehouse_instance.queue_free()
	treatment_system.reset()

	_finish()



func _on_barrier_health_changed(_current: float, _delta: float, _source: StringName) -> void:
	barrier_events += 1


func _on_test_player_died() -> void:
	death_events += 1


func _check(condition: bool, description: String) -> void:
	checks += 1
	if condition:
		print("PASS: " + description)
	else:
		failures += 1
		push_error("FAIL: " + description)


func _finish() -> void:
	print("P1 FOUNDATION: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
