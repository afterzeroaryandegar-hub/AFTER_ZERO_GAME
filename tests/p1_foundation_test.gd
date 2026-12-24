extends SceneTree
## Deterministic P1 foundation checks. Run with --script res://tests/p1_foundation_test.gd.

var failures: int = 0
var checks: int = 0
var death_events: int = 0
var barrier_events: int = 0


func _initialize() -> void:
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
	var health_source: Dictionary = HealthAuthority.snapshot()
	var health_plan: Dictionary = HealthAuthority.prepare_restore(health_source)
	health_source["applied_event_ids"]["prepare_probe"] = true
	_check(not health_plan["snapshot"]["applied_event_ids"].has("prepare_probe"), "HealthAuthority preparation deep-copies nested deduplication state")
	_check(not HealthAuthority.commit_prepared_restore({"participant": "inventory_manager", "snapshot": health_plan["snapshot"]}), "HealthAuthority rejects another participant's prepared plan")
	var survival_source: Dictionary = SurvivalState.snapshot()
	var survival_plan: Dictionary = SurvivalState.prepare_restore(survival_source)
	survival_source["general_illness"]["prepare_probe"] = true
	_check(not survival_plan["snapshot"]["general_illness"].has("prepare_probe"), "SurvivalState preparation isolates nested illness state")
	var injury_source: Array[Dictionary] = InjurySystem.snapshot()
	var injury_plan: Dictionary = InjurySystem.prepare_restore(injury_source)
	_check(injury_plan is Dictionary and not injury_plan.is_empty(), "InjurySystem produces a validated prepared plan")
	var infection_source: Dictionary = ZombieInfectionSystem.snapshot()
	var infection_plan: Dictionary = ZombieInfectionSystem.prepare_restore(infection_source)
	infection_source["seen_bite_event_ids"]["prepare_probe"] = true
	_check(not infection_plan["snapshot"]["seen_bite_event_ids"].has("prepare_probe"), "ZombieInfectionSystem preparation isolates event receipts")
	var inventory_source: Dictionary = InventoryManager.snapshot()
	var inventory_plan: Dictionary = InventoryManager.prepare_restore(inventory_source)
	inventory_source["prepare_probe"] = 1
	_check(not inventory_plan["snapshot"].has("prepare_probe"), "InventoryManager preparation deep-copies item state")
	var clock_source: Dictionary = SimulationClock.snapshot()
	var clock_plan: Dictionary = SimulationClock.prepare_restore(clock_source)
	clock_source["simulation_time_usec"] = 1
	_check(int(clock_plan["snapshot"]["simulation_time_usec"]) != 1, "SimulationClock preparation isolates timing state")
	var medical_plan: Dictionary = TreatmentSystem.prepare_medical_restore({"facility_level": TreatmentSystem.facility_level, "doctor_present": TreatmentSystem.doctor_present})
	var treatments_plan: Dictionary = TreatmentSystem.prepare_treatments_restore(TreatmentSystem.treatments)
	_check(not medical_plan.is_empty() and not treatments_plan.is_empty(), "TreatmentSystem prepares medical and treatment participants independently")

	# Coordinator notification barrier: candidate events stay private until activation.
	HealthAuthority.health_changed.connect(_on_barrier_health_changed)
	var barrier_generation: int = WorldSessionCoordinator.begin_restore()
	_check(barrier_generation > 0, "Coordinator begins a generation-scoped restore")
	_check(WorldSessionCoordinator.advance_restore(barrier_generation, WorldSessionCoordinator.Lifecycle.NORMALIZING), "Coordinator advances to normalization")
	_check(WorldSessionCoordinator.advance_restore(barrier_generation, WorldSessionCoordinator.Lifecycle.VALIDATING), "Coordinator advances to validation")
	_check(WorldSessionCoordinator.advance_restore(barrier_generation, WorldSessionCoordinator.Lifecycle.PREPARING), "Coordinator advances to preparation")
	_check(WorldSessionCoordinator.advance_restore(barrier_generation, WorldSessionCoordinator.Lifecycle.COMMITTING), "Coordinator advances to commit")
	HealthAuthority.set_health(90.0)
	_check(barrier_events == 0, "Domain notifications remain buffered during restore commit")
	_check(WorldSessionCoordinator.complete_restore(barrier_generation), "Coordinator activates a committed restore")
	_check(barrier_events == 1, "Buffered candidate notification flushes after activation")
	_check(not WorldSessionCoordinator.advance_restore(barrier_generation, WorldSessionCoordinator.Lifecycle.NORMALIZING), "Completed generation cannot advance again")

	# A rollback publishes only the restored state, never the abandoned candidate state.
	var rollback_generation: int = WorldSessionCoordinator.begin_restore()
	WorldSessionCoordinator.advance_restore(rollback_generation, WorldSessionCoordinator.Lifecycle.NORMALIZING)
	WorldSessionCoordinator.advance_restore(rollback_generation, WorldSessionCoordinator.Lifecycle.VALIDATING)
	WorldSessionCoordinator.advance_restore(rollback_generation, WorldSessionCoordinator.Lifecycle.PREPARING)
	WorldSessionCoordinator.advance_restore(rollback_generation, WorldSessionCoordinator.Lifecycle.COMMITTING)
	HealthAuthority.set_health(80.0)
	WorldSessionCoordinator.discard_pending_notifications()
	HealthAuthority.set_health(100.0)
	_check(WorldSessionCoordinator.complete_rollback(rollback_generation, true, true), "Coordinator completes a successful rollback")
	_check(barrier_events == 2, "Successful rollback publishes restored-state notification only")

	var failed_rollback_generation: int = WorldSessionCoordinator.begin_restore()
	WorldSessionCoordinator.advance_restore(failed_rollback_generation, WorldSessionCoordinator.Lifecycle.NORMALIZING)
	WorldSessionCoordinator.advance_restore(failed_rollback_generation, WorldSessionCoordinator.Lifecycle.VALIDATING)
	WorldSessionCoordinator.advance_restore(failed_rollback_generation, WorldSessionCoordinator.Lifecycle.PREPARING)
	WorldSessionCoordinator.advance_restore(failed_rollback_generation, WorldSessionCoordinator.Lifecycle.COMMITTING)
	HealthAuthority.set_health(70.0)
	_check(not WorldSessionCoordinator.complete_rollback(failed_rollback_generation, false, true), "Coordinator rejects a failed rollback")
	_check(WorldSessionCoordinator.lifecycle == WorldSessionCoordinator.Lifecycle.NO_ACTIVE_WORLD and not SimulationClock.simulation_enabled, "Failed rollback leaves world inactive and clock disabled")
	_check(barrier_events == 2, "Failed rollback discards all untrusted candidate notifications")
	WorldSessionCoordinator.invalidate_pending_restore()
	HealthAuthority.health_changed.disconnect(_on_barrier_health_changed)
	HealthAuthority.reset()

	_check(WorldSessionCoordinator.begin_snapshot(), "Coordinator opens a quiescent save snapshot boundary")
	_check(not SimulationClock.simulation_enabled and not WorldSessionCoordinator.is_active(), "Snapshot boundary pauses simulation and closes world activation")
	_check(WorldSessionCoordinator.begin_restore() < 0, "Restore cannot overlap a save snapshot boundary")
	WorldSessionCoordinator.end_snapshot()
	_check(WorldSessionCoordinator.is_active(), "Snapshot boundary returns coordinator to active state")
	if root.get_node_or_null("SimulationClock") == null or root.get_node_or_null("HealthAuthority") == null:
		_finish()
		return

	root.get_tree().paused = false
	SimulationClock.reset_clock()
	SimulationClock._process(0.1)
	_check(SimulationClock.simulation_time_usec == 1_000_000, "12x active clock advances one fixed in-game second per 0.1 real seconds")
	_check(SimulationClock.simulation_step_remainder_usec == 200_000, "Clock preserves fractional fixed-step remainder")
	SimulationClock._process(0.1)
	_check(SimulationClock.simulation_time_usec == 2_000_000, "Clock advances deterministically across frames")
	_check(SimulationClock.simulation_step_remainder_usec == 400_000, "Clock remainder accumulates without rounding loss")

	root.get_tree().paused = true
	var paused_time: int = SimulationClock.simulation_time_usec
	SimulationClock._process(0.25)
	_check(SimulationClock.simulation_time_usec == paused_time, "Paused clock does not advance")
	root.get_tree().paused = false

	SimulationClock.reset_clock()
	SimulationClock._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not SimulationClock.simulation_enabled and root.get_tree().paused, "Application focus loss immediately pauses the authoritative clock")
	SimulationClock._notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	_check(not SimulationClock.simulation_enabled and root.get_tree().paused, "Regaining application focus never auto-resumes gameplay")
	root.get_tree().paused = false
	SimulationClock.set_simulation_enabled(true)
	SimulationClock.reset_clock()
	SimulationClock._notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	_check(not SimulationClock.simulation_enabled and root.get_tree().paused, "OS application suspension pauses gameplay")
	SimulationClock._notification(Node.NOTIFICATION_APPLICATION_RESUMED)
	_check(not SimulationClock.simulation_enabled and root.get_tree().paused, "OS application resume requires explicit player resumption")
	root.get_tree().paused = false
	SimulationClock.set_simulation_enabled(true)
	SimulationClock.reset_clock()

	SimulationClock.reset_clock()
	SimulationClock.set_sleep_rest_mode(true)
	SimulationClock._process(0.1)
	_check(SimulationClock.simulation_time_usec == 6_000_000, "60x sleep/rest clock advances six in-game seconds per 0.1 real seconds")
	SimulationClock.set_sleep_rest_mode(false)
	SimulationClock.reset_clock()
	SimulationClock.set_sleep_rest_mode(true)
	SimulationClock._process(0.5)
	_check(SimulationClock.simulation_time_usec == 6_000_000, "Fixed-step catch-up is capped at six steps per frame even at 60x")
	_check(SimulationClock.simulation_step_remainder_usec < 1_000_000, "Clock keeps persisted fractional remainder within the v6 range")
	SimulationClock.reset_clock()
	var aligned_clock_time: int = SimulationClock.simulation_time_usec
	_check(not SimulationClock.restore_clock(1, 0) and SimulationClock.simulation_time_usec == aligned_clock_time, "Clock rejects off-quantum restore without mutating live time")
	_check(SimulationClock.restore_clock(2_000_000, 999_999), "Clock restores aligned time with a valid fractional remainder")
	SimulationClock.reset_clock()

	SurvivalState.reset()
	SurvivalState.set_hunger(60.0)
	SurvivalState.set_thirst(40.0)
	SurvivalState.set_hunger(NAN)
	SurvivalState.set_thirst(INF)
	_check(is_equal_approx(SurvivalState.hunger, 60.0) and is_equal_approx(SurvivalState.thirst, 40.0), "Non-finite hunger/thirst inputs are rejected without mutating canonical needs")
	SurvivalState.reset()
	SurvivalState.fatigue = 50.0
	_check(SurvivalState.start_rest(), "Rest can begin without imposing the sleep safety restriction")
	SurvivalState._on_simulation_step(2 * 3_600_000_000)
	_check(is_equal_approx(SurvivalState.fatigue, 70.0), "Two-hour rest restores twenty fatigue points")
	_check(not SurvivalState.is_resting and not SimulationClock.sleep_rest_mode, "Rest automatically ends after two in-game hours")

	SurvivalState.reset()
	SurvivalState.fatigue = 50.0
	_check(not SurvivalState.start_sleep(false), "Sleep is rejected in an unsafe location")
	_check(SurvivalState.start_sleep(true), "Sleep starts in a safe location")
	SurvivalState._on_simulation_step(8 * 3_600_000_000)
	_check(is_equal_approx(SurvivalState.fatigue, 100.0), "Eight-hour sleep restores the fatigue deficit proportionally")
	_check(not SurvivalState.is_resting and not SimulationClock.sleep_rest_mode, "Sleep automatically ends after eight in-game hours")

	SurvivalState.reset()
	EncounterCoordinator.reset()
	EncounterCoordinator.report_zombie_state("p1_rest_interrupt_zombie", &"pursue")
	_check(not SurvivalState.start_sleep(true) and not SurvivalState.start_rest(), "Sleep and rest are rejected while a direct threat is active")
	EncounterCoordinator.report_zombie_state("p1_rest_interrupt_zombie", &"idle")
	_check(SurvivalState.start_rest(), "Rest can begin once direct pursuit ends during the encounter safe-exit window")
	EncounterCoordinator.report_zombie_state("p1_rest_interrupt_zombie", &"pursue")
	_check(not SurvivalState.is_resting and not SimulationClock.sleep_rest_mode, "Renewed pursuit interrupts rest before encounter closure")
	EncounterCoordinator.report_zombie_state("p1_rest_interrupt_zombie", &"idle")
	EncounterCoordinator.reset()
	SurvivalState.reset()

	SurvivalState.set_environment_snapshot(2.0, false, false, false, false, false, false, false, false)
	SurvivalState._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(SurvivalState.environmental_exposure_index, 1.0), "Cold exposure accumulates at the provisional integration rate")
	SurvivalState.reset()
	SurvivalState.set_environment_snapshot(4.5, false, false, false, false, false, false, false, false)
	SurvivalState._advance_environment(3_600_000_000)
	_check(SurvivalState.environmental_exposure_index > 0.0, "Every ambient temperature below the approved 5°C cold threshold triggers exposure")
	SurvivalState.reset()
	SurvivalState.set_environment_snapshot(0.5, false, false, false, false, false, false, false, false)
	SurvivalState._advance_environment(3_600_000_000)
	_check(SurvivalState.environmental_exposure_index > 0.0, "Fractional temperatures above zero but below 1°C remain inside the cold danger band")
	SurvivalState.reset()
	SurvivalState.set_environment_snapshot(30.5, false, false, false, false, false, false, false, false)
	SurvivalState._advance_environment(3_600_000_000)
	_check(SurvivalState.environmental_exposure_index > 0.0, "Every ambient temperature above the approved 30°C heat threshold triggers exposure")
	SurvivalState.reset()
	SurvivalState.set_environment_snapshot(5.0, false, false, false, false, false, false, false, false)
	SurvivalState._advance_environment(3_600_000_000)
	SurvivalState.set_environment_snapshot(30.0, false, false, false, false, false, false, false, false)
	SurvivalState._advance_environment(3_600_000_000)
	_check(is_equal_approx(SurvivalState.environmental_exposure_index, 0.0), "Exact approved 5°C and 30°C boundaries remain outside the danger bands")
	SurvivalState.set_environment_snapshot(2.0, true, true, true, false, false, false, false, false)
	SurvivalState._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(SurvivalState.environmental_exposure_index, 1.0875), "Provisional clothing, shelter and heat-source coefficients compose multiplicatively")
	SurvivalState.reset()
	SurvivalState.set_environment_snapshot(2.0, false, false, false, true, true, true, false, false)
	SurvivalState._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(SurvivalState.environmental_exposure_index, 1.953125), "Provisional wind, rain and wetness coefficients compose multiplicatively")
	SurvivalState.reset()
	SurvivalState.environmental_exposure_index = 10.0
	SurvivalState.set_environment_snapshot(20.0, false, true, false, false, false, false, true, true)
	SurvivalState._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(SurvivalState.environmental_exposure_index, 7.0), "Suitable shelter and conditions recover three exposure points per hour")
	HealthAuthority.reset()
	SurvivalState.reset()
	SurvivalState.environmental_exposure_index = 75.0
	SurvivalState._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(HealthAuthority.current_health, 99.0), "Provisional exposure-index 75 damage rate is routed through HealthAuthority")
	HealthAuthority.reset()
	SurvivalState.environmental_exposure_index = 90.0
	SurvivalState._on_simulation_step(3_600_000_000)
	_check(is_equal_approx(HealthAuthority.current_health, 98.0), "Provisional exposure-index 90 damage rate is routed through HealthAuthority")
	HealthAuthority.reset()
	SurvivalState.reset()

	SimulationClock.reset_clock()
	_check(SurvivalState.expose_to_contaminated_water("p1_illness_exposure_1"), "Contaminated water creates one general illness case")
	_check(SurvivalState.has_contaminated_water_event("p1_illness_exposure_1"), "Contaminated-water event identity is queryable for persistent source consumption")
	_check(not SurvivalState.expose_to_contaminated_water("p1_illness_exposure_1"), "A persisted contaminated-water source event cannot be consumed twice")
	SurvivalState.end_contaminated_water_exposure()
	_check(not bool(SurvivalState.general_illness["contamination_active"]), "One-shot drinking exposure ends immediately so later recovery is possible")
	SurvivalState.end_contaminated_water_exposure()
	_check(str(SurvivalState.general_illness["severity"]) == "mild", "General illness begins at mild stage")
	SimulationClock.simulation_time_usec = 12 * 3_600_000_000
	SurvivalState._on_simulation_step(1_000_000)
	_check(str(SurvivalState.general_illness["severity"]) == "serious", "Untreated mild illness advances after twelve in-game hours")
	SimulationClock.simulation_time_usec = 36 * 3_600_000_000
	SurvivalState._on_simulation_step(1_000_000)
	_check(str(SurvivalState.general_illness["severity"]) == "critical", "Untreated serious illness advances after twenty-four additional in-game hours")
	SimulationClock.simulation_time_usec = 84 * 3_600_000_000
	var health_before_critical_damage: float = HealthAuthority.current_health
	SurvivalState._on_simulation_step(3_600_000_000)
	_check(HealthAuthority.current_health < health_before_critical_damage, "Critical illness begins ongoing Health damage after its forty-eight-hour response window")

	SurvivalState.reset()
	SimulationClock.reset_clock()
	SurvivalState.expose_to_contaminated_water("p1_illness_recovery_1")
	SurvivalState.end_contaminated_water_exposure()
	SurvivalState.activate_general_medicine()
	SurvivalState.start_rest()
	_check(SurvivalState.begin_general_illness_recovery(true, true), "Clean water and rest can begin gradual general-illness recovery")
	SurvivalState._on_simulation_step(6 * 3_600_000_000)
	_check(str(SurvivalState.general_illness["severity"]) == "recovered", "General medicine doubles mild recovery to six in-game hours")
	SurvivalState.reset()
	SimulationClock.reset_clock()
	SurvivalState.expose_to_contaminated_water("p1_illness_reexposure_1")
	SurvivalState.end_contaminated_water_exposure()
	SurvivalState.activate_general_medicine()
	SurvivalState.start_rest()
	SurvivalState.begin_general_illness_recovery(true, true)
	SurvivalState._on_simulation_step(2 * 3_600_000_000)
	var illness_remaining_before_reexposure: int = int(SurvivalState.general_illness["recovery_remaining_usec"])
	SurvivalState.expose_to_contaminated_water("p1_illness_reexposure_2")
	_check(str(SurvivalState.general_illness["severity"]) == "serious", "Renewed contamination worsens the same unresolved illness case")
	_check(bool(SurvivalState.general_illness["medicine_active"]), "Renewed contamination preserves the active general-medicine effect")
	var illness_remaining_during_reexposure: int = int(SurvivalState.general_illness["recovery_remaining_usec"])
	SurvivalState._on_simulation_step(2 * 3_600_000_000)
	_check(int(SurvivalState.general_illness["recovery_remaining_usec"]) == illness_remaining_during_reexposure, "Renewed contamination pauses recovery without wasting medicine")
	_check(illness_remaining_during_reexposure >= illness_remaining_before_reexposure, "Worsened illness preserves or increases remaining recovery time")
	SurvivalState.end_contaminated_water_exposure()
	SurvivalState._on_simulation_step(12 * 3_600_000_000)
	_check(str(SurvivalState.general_illness["severity"]) == "recovered", "Recovery resumes from remaining time after contamination stops")
	_check(SurvivalState.is_valid_snapshot(SurvivalState.snapshot()), "SurvivalState snapshot passes v6 structural validation")
	SurvivalState.reset()

	SimulationClock.reset_clock()
	SimulationClock._process(0.51)
	_check(root.get_tree().paused, "Frame stall over 500ms triggers emergency pause")
	_check(not SimulationClock.simulation_enabled, "Emergency pause disables simulation advancement")
	root.get_tree().paused = false
	SimulationClock.reset_clock()

	HealthAuthority.reset()
	var first_damage: float = HealthAuthority.apply_damage("p1_test_damage", 0.25, &"test")
	var duplicate_damage: float = HealthAuthority.apply_damage("p1_test_damage", 0.25, &"test")
	_check(is_equal_approx(first_damage, 0.25), "Health authority preserves fractional damage")
	_check(is_equal_approx(duplicate_damage, 0.0), "Health authority applies each event ID only once")
	_check(is_equal_approx(HealthAuthority.current_health, 99.75), "Fractional damage updates canonical Health")
	var healing: float = HealthAuthority.apply_healing("p1_test_heal", 0.5, &"test")
	_check(is_equal_approx(healing, 0.25), "Healing clamps to maximum Health")
	_check(is_equal_approx(HealthAuthority.current_health, 100.0), "Health remains bounded at 100")
	HealthAuthority.reset()
	HealthAuthority.player_died.connect(_on_test_player_died)
	HealthAuthority.apply_damage("p1_test_lethal", 100.0, &"test")
	HealthAuthority.set_health(0.0)
	_check(death_events == 1, "Central Health emits death exactly once at zero")
	HealthAuthority.player_died.disconnect(_on_test_player_died)
	HealthAuthority.reset()
	var periodic_first: float = HealthAuthority.apply_periodic_damage("p1_periodic", 1, 0.25, &"test")
	var periodic_duplicate: float = HealthAuthority.apply_periodic_damage("p1_periodic", 1, 0.25, &"test")
	var periodic_next: float = HealthAuthority.apply_periodic_damage("p1_periodic", 2, 0.25, &"test")
	_check(is_equal_approx(periodic_first, 0.25), "Periodic Health damage preserves fractional values")
	_check(is_equal_approx(periodic_duplicate, 0.0), "Periodic Health damage rejects duplicate simulation timestamps")
	_check(is_equal_approx(periodic_next, 0.25), "Periodic Health damage accepts the next simulation timestamp")
	HealthAuthority.reset()

	var injury_id: String = InjurySystem.add_injury("p1_leg_test", "impact", "serious", "leg")
	_check(not injury_id.is_empty(), "InjurySystem creates a validated independent injury case")
	_check(InjurySystem.has_source_event("p1_leg_test"), "InjurySystem exposes persistent source-event identity for one-shot hazards")
	_check(InjurySystem.add_injury("p1_leg_test", "impact", "serious", "leg").is_empty(), "InjurySystem rejects duplicate source events")
	_check(is_equal_approx(InjurySystem.get_movement_multiplier(), 0.9), "Serious leg injury applies its provisional movement penalty")
	var injury_snapshot: Array[Dictionary] = InjurySystem.snapshot()
	_check(InjurySystem.is_valid_snapshot(injury_snapshot), "InjurySystem snapshot passes structural validation")
	_check(InjurySystem.complete_injury(injury_id), "InjurySystem can complete an injury case")
	_check(is_equal_approx(InjurySystem.get_movement_multiplier(), 1.0), "Recovered injury no longer applies its functional penalty")
	HealthAuthority.reset()
	SurvivalState.reset()
	SurvivalState.set_hunger(0.0)
	SurvivalState.set_thirst(0.0)
	SurvivalState.environmental_exposure_index = 75.0
	var critical_rate_injury: String = InjurySystem.add_injury("p1_damage_rate_test", "impact", "serious", "torso")
	_check(not critical_rate_injury.is_empty(), "Combined damage-rate fixture creates a serious torso injury")
	_check(is_equal_approx(HealthAuthority.get_total_periodic_damage_rate_per_hour(), 4.25), "Health authority aggregates independent provisional active damage rates")
	_check(is_equal_approx(HealthAuthority.get_estimated_time_to_zero_hours(), 100.0 / 4.25), "Critical rescue estimate uses current Health divided by combined damage rate")
	SurvivalState.reset()
	InjurySystem.reset()
	HealthAuthority.reset()

	InjurySystem.reset()

	EncounterCoordinator.reset()
	EncounterCoordinator.report_zombie_state("zombie_a", &"pursue")
	_check(EncounterCoordinator.encounter_active, "Pursuing zombie starts a tracked encounter")
	EncounterCoordinator.report_zombie_state("zombie_a", &"idle")
	EncounterCoordinator._on_simulation_step(9_000_000)
	_check(EncounterCoordinator.encounter_active, "Encounter remains active before ten safe in-game seconds")
	EncounterCoordinator.report_zombie_state("zombie_b", &"attack")
	EncounterCoordinator._on_simulation_step(10_000_000)
	_check(EncounterCoordinator.encounter_active, "A contributing attacking zombie resets the safe-exit timer")
	EncounterCoordinator.report_zombie_state("zombie_b", &"idle")
	EncounterCoordinator._on_simulation_step(10_000_000)
	_check(not EncounterCoordinator.encounter_active, "Encounter closes after ten continuous safe in-game seconds")
	EncounterCoordinator.reset()

	ZombieInfectionSystem.reset()
	_check(not ZombieInfectionSystem.register_bite("p1_bite_negative_encounter", -1), "Negative encounter identity is rejected before mutating infection state")
	_check(ZombieInfectionSystem.infection_case.is_empty(), "Rejected encounter identity leaves infection state unchanged")
	_check(ZombieInfectionSystem.register_bite("p1_bite_1"), "First bite creates an unresolved infection case")
	_check(ZombieInfectionSystem.get_stage() == &"suspicious", "One bite remains in suspicious infection stage")
	_check(ZombieInfectionSystem.register_bite("p1_bite_2"), "Second distinct bite is recorded")
	_check(ZombieInfectionSystem.get_stage() == &"active", "Two unresolved bites enter active infection stage")
	_check(ZombieInfectionSystem.get_active_deadline_usec() == SimulationClock.simulation_time_usec + 24 * 3_600_000_000, "Active infection receives the approved 24-hour treatment window")
	var valid_active_infection_snapshot: Dictionary = ZombieInfectionSystem.snapshot()
	_check(ZombieInfectionSystem.is_valid_snapshot(valid_active_infection_snapshot), "Active infection snapshot passes lifecycle and deadline validation")
	var invalid_infection_deadline_snapshot: Dictionary = valid_active_infection_snapshot.duplicate(true)
	invalid_infection_deadline_snapshot["infection_case"]["active_deadline_usec"] += 1
	_check(not ZombieInfectionSystem.is_valid_snapshot(invalid_infection_deadline_snapshot), "Infection snapshot rejects a deadline inconsistent with the approved 24-hour window")
	var invalid_infection_bite_count_snapshot: Dictionary = valid_active_infection_snapshot.duplicate(true)
	invalid_infection_bite_count_snapshot["infection_case"]["bite_count"] = 1
	_check(not ZombieInfectionSystem.is_valid_snapshot(invalid_infection_bite_count_snapshot), "Infection snapshot rejects an active stage with fewer than two bites")
	var invalid_false_bite_ledger: Dictionary = valid_active_infection_snapshot.duplicate(true)
	invalid_false_bite_ledger["seen_bite_event_ids"]["p1_bite_1"] = false
	_check(not ZombieInfectionSystem.is_valid_snapshot(invalid_false_bite_ledger), "Infection snapshot rejects false entries in the persistent bite-event ledger")
	var invalid_missing_bite_ledger: Dictionary = valid_active_infection_snapshot.duplicate(true)
	invalid_missing_bite_ledger["seen_bite_event_ids"].erase("p1_bite_1")
	_check(not ZombieInfectionSystem.is_valid_snapshot(invalid_missing_bite_ledger), "Infection snapshot rejects a bite count unsupported by distinct recorded bite events")
	var expired_active_save: Dictionary = migrated_v4.duplicate(true)
	expired_active_save["p1_zombie_infection"] = valid_active_infection_snapshot.duplicate(true)
	expired_active_save["simulation_time_usec"] = int(valid_active_infection_snapshot["infection_case"]["active_deadline_usec"])
	_check(not bool(save_manager.call("_validate_p1_cross_references", expired_active_save)), "Save validation rejects an active infection snapshot whose treatment deadline has already elapsed")
	ZombieInfectionSystem.register_bite("p1_bite_3")
	ZombieInfectionSystem.register_bite("p1_bite_4")
	ZombieInfectionSystem.register_bite("p1_bite_5")
	_check(ZombieInfectionSystem.get_stage() == &"critical", "Five unresolved bites enter critical infection stage")
	_check(ZombieInfectionSystem.apply_special_medicine("p1_special_medicine"), "Special anti-infection medicine clears active/critical infection")
	_check(ZombieInfectionSystem.get_stage() == &"clear", "Successful infection treatment clears the case and deadlines")
	_check(ZombieInfectionSystem.is_valid_snapshot(ZombieInfectionSystem.snapshot()), "Zombie infection snapshot passes structural validation")
	ZombieInfectionSystem.reset()

	InjurySystem.reset()
	TreatmentSystem.reset()
	var minor_injury: String = InjurySystem.add_injury("p1_treatment_minor", "impact", "minor", "leg")
	var bite_injury: String = InjurySystem.add_injury("p1_treatment_bite", "wound_bite", "serious", "other")
	TreatmentSystem.configure_medical_support(0, false)
	_check(TreatmentSystem.start_all_eligible_injury_treatments(true) == 1, "Treatment station starts eligible injuries and excludes bite wounds without a doctor")
	TreatmentSystem.configure_medical_support(1, true)
	_check(TreatmentSystem.start_all_eligible_injury_treatments(true) == 1, "Doctor enables separate bite-wound treatment")
	var bite_treatment: Dictionary = {}
	for treatment in TreatmentSystem.treatments:
		if str(treatment["target_id"]) == bite_injury:
			bite_treatment = treatment
	_check(not bite_treatment.is_empty(), "Bite-wound treatment has its own persistent treatment record")
	_check(int(bite_treatment.get("duration_usec", 0)) == roundi(6.0 * 3_600_000_000.0 * 0.75 * 0.75), "Provisional facility and doctor treatment-time modifiers compose multiplicatively")
	_check(TreatmentSystem.get_active_treatment_count() == 2, "Independent injury treatments run concurrently")
	var active_records: Array[Dictionary] = InjurySystem.get_active_injuries()
	var bite_record: Dictionary = {}
	for injury in active_records:
		if str(injury["id"]) == bite_injury:
			bite_record = injury
	_check(not bite_record.is_empty() and InjurySystem.get_health_damage_rate(bite_record) == 0.0, "Valid bite-wound treatment stops that wound's bleeding")
	var minor_treatment: Dictionary = {}
	for treatment in TreatmentSystem.treatments:
		if str(treatment["target_id"]) == minor_injury:
			minor_treatment = treatment
	var minor_due: int = int(minor_treatment.get("due_at_usec", 0))
	var bite_due: int = int(bite_treatment.get("due_at_usec", 0))
	SimulationClock.simulation_time_usec = minor_due
	TreatmentSystem._on_simulation_step(1_000_000)
	_check(InjurySystem.get_active_injuries().size() == 1, "Completing the first treatment leaves the independent bite-wound case active")
	SimulationClock.simulation_time_usec = bite_due
	TreatmentSystem._on_simulation_step(1_000_000)
	_check(InjurySystem.get_active_injuries().is_empty(), "Each independent injury completes on its own due time")
	_check(TreatmentSystem.is_valid_snapshot(TreatmentSystem.snapshot()), "Treatment snapshot passes structural validation")

	ZombieInfectionSystem.reset()
	ZombieInfectionSystem.register_bite("p1_doctor_bite_1")
	ZombieInfectionSystem.register_bite("p1_doctor_bite_2")
	TreatmentSystem.configure_medical_support(2, true)
	_check(TreatmentSystem.start_doctor_infection_treatment(true), "Doctor can start the active-infection treatment at the shelter")
	var infection_treatment: Dictionary = TreatmentSystem.treatments.back()
	_check(int(infection_treatment["duration_usec"]) == roundi(12.0 * 3_600_000_000.0 * 0.5 * 0.75), "Doctor infection treatment uses provisional facility and doctor time modifiers")
	SimulationClock.simulation_time_usec = int(infection_treatment["due_at_usec"])
	TreatmentSystem._on_simulation_step(1_000_000)
	_check(ZombieInfectionSystem.get_stage() == &"clear", "Doctor treatment clears active infection when completed before its deadline")

	ZombieInfectionSystem.reset()
	TreatmentSystem.reset()
	ZombieInfectionSystem.register_bite("p1_deadline_bite_1")
	ZombieInfectionSystem.register_bite("p1_deadline_bite_2")
	TreatmentSystem.configure_medical_support(0, true)
	_check(TreatmentSystem.start_doctor_infection_treatment(true), "Doctor treatment can begin before the active-infection deadline")
	var deadline_treatment_id: String = str(TreatmentSystem.treatments.back()["id"])
	SimulationClock.simulation_time_usec = ZombieInfectionSystem.get_active_deadline_usec()
	ZombieInfectionSystem._on_simulation_step(1_000_000)
	_check(ZombieInfectionSystem.get_stage() == &"critical", "Missing the active-infection deadline enters critical stage")
	var deadline_treatment_failed: bool = false
	for treatment in TreatmentSystem.treatments:
		if str(treatment["id"]) == deadline_treatment_id:
			deadline_treatment_failed = str(treatment["status"]) == "failed"
	_check(deadline_treatment_failed, "Doctor treatment is cancelled when infection becomes critical")

	ZombieInfectionSystem.reset()
	HealthAuthority.reset()
	ZombieInfectionSystem.register_bite("p1_fatal_bite_1")
	ZombieInfectionSystem.register_bite("p1_fatal_bite_2")
	ZombieInfectionSystem.register_bite("p1_fatal_bite_3")
	ZombieInfectionSystem.register_bite("p1_fatal_bite_4")
	ZombieInfectionSystem.register_bite("p1_fatal_bite_5")
	var critical_infection_deadline: int = ZombieInfectionSystem.get_critical_deadline_usec()
	SimulationClock.simulation_time_usec = critical_infection_deadline
	ZombieInfectionSystem._on_simulation_step(1_000_000)
	_check(HealthAuthority.current_health == 0.0, "Expired untreated critical zombie infection kills only through central Health")
	_check(bool(ZombieInfectionSystem.infection_case["expired"]), "Critical infection records its one-time expired state")
	ZombieInfectionSystem.reset()
	HealthAuthority.reset()

	ZombieInfectionSystem.reset()
	TreatmentSystem.reset()
	ZombieInfectionSystem.register_bite("p1_medicine_bite_1")
	ZombieInfectionSystem.register_bite("p1_medicine_bite_2")
	InventoryManager.add_item(&"zombie_antibiotic", 1)
	_check(TreatmentSystem.use_special_anti_infection_medicine(), "Special anti-infection medicine is usable outside the shelter")
	_check(ZombieInfectionSystem.get_stage() == &"clear", "Special anti-infection medicine clears active infection immediately")
	_check(InventoryManager.get_count(&"zombie_antibiotic") == 0, "Successful special medicine use consumes one dose")

	InjurySystem.reset()
	TreatmentSystem.reset()
	ZombieInfectionSystem.reset()
	InventoryManager.clear()

	var safehouse_scene: PackedScene = load("res://scenes/safehouse.tscn") as PackedScene
	_check(safehouse_scene != null, "Safehouse scene with doctor and medical facility loads")
	if safehouse_scene != null:
		var safehouse_instance: Node3D = safehouse_scene.instantiate() as Node3D
		root.add_child(safehouse_instance)
		safehouse_instance.call("restore_progress", 2)
		_check(TreatmentSystem.facility_level == 2, "Safehouse level two configures the highest treatment-facility tier")
		_check(TreatmentSystem.doctor_present, "Shelter doctor NPC is discovered as live medical support")
		safehouse_instance.queue_free()
	TreatmentSystem.reset()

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
