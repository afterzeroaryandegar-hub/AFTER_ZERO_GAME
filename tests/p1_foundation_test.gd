extends SceneTree
## Deterministic P1 foundation checks. Run with --script res://tests/p1_foundation_test.gd.

var failures: int = 0
var checks: int = 0
var death_events: int = 0


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(root.get_node_or_null("SimulationClock") != null, "SimulationClock autoload exists")
	_check(root.get_node_or_null("HealthAuthority") != null, "HealthAuthority autoload exists")
	_check(root.get_node_or_null("InjurySystem") != null, "InjurySystem autoload exists")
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
	SimulationClock.set_sleep_rest_mode(true)
	SimulationClock._process(0.1)
	_check(SimulationClock.simulation_time_usec == 6_000_000, "60x sleep/rest clock advances six in-game seconds per 0.1 real seconds")
	SimulationClock.set_sleep_rest_mode(false)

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
	_check(InjurySystem.add_injury("p1_leg_test", "impact", "serious", "leg").is_empty(), "InjurySystem rejects duplicate source events")
	_check(is_equal_approx(InjurySystem.get_movement_multiplier(), 0.9), "Serious leg injury applies only its approved movement penalty")
	var injury_snapshot: Dictionary = InjurySystem.snapshot()
	_check(InjurySystem.is_valid_snapshot(injury_snapshot), "InjurySystem snapshot passes structural validation")
	_check(InjurySystem.complete_injury(injury_id), "InjurySystem can complete an injury case")
	_check(is_equal_approx(InjurySystem.get_movement_multiplier(), 1.0), "Recovered injury no longer applies its functional penalty")
	InjurySystem.reset()

	_finish()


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
