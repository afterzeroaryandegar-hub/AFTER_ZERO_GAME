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
