extends Node
## Owns the short MVP supply-run objective and its terminal completion flag.

var objective_completed: bool = false


func complete_at_safehouse() -> bool:
	if objective_completed:
		return true
	if InventoryManager.get_count(&"food") < 1 or InventoryManager.get_count(&"water") < 1:
		return false
	objective_completed = true
	return true


func get_objective_text() -> String:
	if objective_completed:
		return "OBJECTIVE COMPLETE  •  SUPPLY RUN SECURED"
	if InventoryManager.get_count(&"food") >= 1 and InventoryManager.get_count(&"water") >= 1:
		return "OBJECTIVE  •  RETURN TO SAFEHOUSE"
	return "OBJECTIVE  •  FIND FOOD x1 AND WATER x1"


func reset_run() -> void:
	objective_completed = false
	InventoryManager.clear()
	HealthAuthority.reset()
	SurvivalState.reset()
	TreatmentSystem.reset()
	InjurySystem.reset()
	EncounterCoordinator.reset()
	ZombieInfectionSystem.reset()
	SimulationClock.reset_clock()
