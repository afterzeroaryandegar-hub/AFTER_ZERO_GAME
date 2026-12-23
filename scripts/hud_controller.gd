extends CanvasLayer
## Minimal HUD for survival status, combat threat feedback and contextual interaction feedback.

@export var player_path: NodePath = NodePath("../Player")

@onready var status_label: Label = $StatusLabel
var player: Node


func _ready() -> void:
	player = get_node_or_null(player_path)
	_refresh_status()


func _process(_delta: float) -> void:
	_refresh_status()


func _refresh_status() -> void:
	if not is_instance_valid(player):
		return
	var current_health: int = roundi(float(player.get("health")))
	var current_hunger: int = roundi(float(player.get("hunger")))
	var current_thirst: int = roundi(float(player.get("thirst")))
	var message: String = str(player.get("interaction_message"))
	if bool(player.get("is_blocking")):
		message = "GUARDING" if message.is_empty() else "GUARDING  •  " + message
	status_label.text = "HEALTH  %d / 100     HUNGER  %d     THIRST  %d\n%s\n%s\n%s\n%s\n%s\n%s" % [
		current_health,
		current_hunger,
		current_thirst,
		message,
		_threat_status_line(),
		_survival_status_line(),
		_medical_status_line(),
		_inventory_status_line(),
		SessionController.get_objective_text()
	]


func _inventory_status_line() -> String:
	return "INVENTORY  FOOD %d  WATER %d  SCRAP %d  MED %d  ANTI %d" % [
		InventoryManager.get_count(&"food"),
		InventoryManager.get_count(&"water"),
		InventoryManager.get_count(&"scrap"),
		InventoryManager.get_count(&"general_medicine"),
		InventoryManager.get_count(&"zombie_antibiotic")
	]


func _survival_status_line() -> String:
	var hunger_value: float = float(player.get("hunger"))
	var thirst_value: float = float(player.get("thirst"))
	var warnings: PackedStringArray = []
	if hunger_value <= 0.0:
		warnings.append("STARVING")
	elif hunger_value < 20.0:
		warnings.append("VERY HUNGRY")
	elif hunger_value < 40.0:
		warnings.append("HUNGRY")
	elif hunger_value < 60.0:
		warnings.append("HUNGER LOW")
	if thirst_value <= 0.0:
		warnings.append("DEHYDRATED")
	elif thirst_value < 20.0:
		warnings.append("VERY THIRSTY")
	elif thirst_value < 40.0:
		warnings.append("THIRSTY")
	elif thirst_value < 60.0:
		warnings.append("THIRST LOW")

	if SurvivalState.fatigue < 10.0:
		warnings.append("EXHAUSTED")
	elif SurvivalState.fatigue < 30.0:
		warnings.append("VERY TIRED")
	elif SurvivalState.fatigue < 60.0:
		warnings.append("TIRED")

	if SurvivalState.environmental_exposure_index >= 75.0:
		warnings.append("EXPOSURE CRITICAL")
	elif SurvivalState.environmental_exposure_index >= 50.0:
		warnings.append("EXPOSURE HIGH")
	elif SurvivalState.environmental_exposure_index >= 25.0:
		warnings.append("EXPOSURE RISK")

	var illness_stage: String = str(SurvivalState.general_illness.get("severity", "none"))
	if illness_stage in ["mild", "serious", "critical"]:
		warnings.append("ILLNESS " + illness_stage.to_upper())
	var infection_stage: String = str(ZombieInfectionSystem.get_stage())
	if infection_stage in ["suspicious", "active", "critical"]:
		warnings.append("INFECTION " + infection_stage.to_upper())
	var critical_injuries: int = 0
	var active_injuries: int = 0
	for injury in InjurySystem.get_active_injuries():
		active_injuries += 1
		if str(injury["severity"]) == "critical":
			critical_injuries += 1
	if critical_injuries > 0:
		warnings.append("CRITICAL INJURY")
		var rescue_eta: float = HealthAuthority.get_estimated_time_to_zero_hours()
		if rescue_eta >= 0.0:
			warnings.append("RESCUE ETA %.1fh" % rescue_eta)
	elif active_injuries > 0:
		warnings.append("INJURED x%d" % active_injuries)
	if SurvivalState.is_sleeping:
		warnings.append("SLEEPING")
	elif SurvivalState.is_resting:
		warnings.append("RESTING")
	return "SURVIVAL  STABLE" if warnings.is_empty() else "SURVIVAL  " + "  •  ".join(warnings)


func _medical_status_line() -> String:
	var active_count: int = TreatmentSystem.get_active_treatment_count()
	var treatment_text: String = "MEDICAL  CLEAR"
	if active_count > 0:
		var remaining_usec: int = TreatmentSystem.get_nearest_completion_remaining_usec()
		var remaining_hours: int = ceili(float(maxi(0, remaining_usec)) / 3_600_000_000.0)
		treatment_text = "MEDICAL  %d ACTIVE  •  NEXT %dh" % [active_count, remaining_hours]
	var infection_stage: String = str(ZombieInfectionSystem.get_stage())
	if infection_stage == "active":
		var infection_hours: int = ceili(float(maxi(0, ZombieInfectionSystem.get_active_deadline_usec() - SimulationClock.simulation_time_usec)) / 3_600_000_000.0)
		return treatment_text + "  •  INFECTION DEADLINE %dh" % infection_hours
	if infection_stage == "critical":
		var rescue_hours: int = ceili(float(maxi(0, ZombieInfectionSystem.get_critical_deadline_usec() - SimulationClock.simulation_time_usec)) / 3_600_000_000.0)
		return treatment_text + "  •  CRITICAL RESCUE %dh" % rescue_hours
	return treatment_text


func _threat_status_line() -> String:
	var zombies: Array[Node] = get_tree().get_nodes_in_group("zombies")
	if zombies.is_empty():
		return "THREAT  NONE"

	var player_node: Node3D = player as Node3D
	if player_node == null:
		return "THREAT  UNKNOWN"
	var nearest_zombie: Node3D
	var nearest_distance: float = INF
	var living_zombie_count: int = 0
	for candidate in zombies:
		if not is_instance_valid(candidate):
			continue
		if bool(candidate.get("is_dead")):
			continue
		living_zombie_count += 1
		if not (candidate is Node3D):
			continue
		var distance: float = player_node.global_position.distance_to(candidate.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_zombie = candidate as Node3D

	if living_zombie_count == 0:
		return "THREAT  CLEARED"
	if not is_instance_valid(nearest_zombie):
		return "THREAT  ACTIVE"
	return "ZOMBIE  %d / %d" % [
		int(nearest_zombie.get("health")),
		int(nearest_zombie.get("max_health"))
	]
