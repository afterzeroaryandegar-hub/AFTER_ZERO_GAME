extends Node3D
## Lightweight safehouse interaction point.

@export var persistent_id: String = "safehouse_main"
@export_range(0, 2, 1) var progress_level: int = 0
const MAX_PROGRESS_LEVEL: int = 2
const SCRAP_UPGRADE_COST: int = 3

@onready var upgrade_visual: MeshInstance3D = $UpgradeVisual
@onready var medical_facility_visual: MeshInstance3D = get_node_or_null("MedicalFacilityVisual") as MeshInstance3D


func _ready() -> void:
	add_to_group("safehouses")
	_refresh_progress_visual()
	_refresh_medical_support()

func interact(player: Node3D) -> void:
	if not is_instance_valid(player):
		return
	SessionController.complete_at_safehouse()
	if SaveManager.save_game(player):
		player.set("interaction_message", "SAFEHOUSE  •  GAME SAVED")
		if SessionController.objective_completed:
			player.set("interaction_message", "SUPPLY RUN COMPLETE  •  GAME SAVED")
	else:
		player.set("interaction_message", "SAVE FAILED  •  CHECK STORAGE")


func upgrade(player: Node3D) -> bool:
	if not is_instance_valid(player):
		return false
	if progress_level >= MAX_PROGRESS_LEVEL:
		player.set("interaction_message", "SAFEHOUSE ALREADY SECURED")
		return false
	if not InventoryManager.remove_item(&"scrap", SCRAP_UPGRADE_COST):
		player.set("interaction_message", "NEED 3 SCRAP TO UPGRADE")
		return false
	progress_level += 1
	_refresh_progress_visual()
	_refresh_medical_support()
	if SaveManager.save_game(player):
		player.set("interaction_message", "SAFEHOUSE UPGRADED  •  SAVED")
	else:
		player.set("interaction_message", "SAFEHOUSE UPGRADED  •  SAVE FAILED")
	return true


func restore_progress(value: int) -> void:
	progress_level = clampi(value, 0, MAX_PROGRESS_LEVEL)
	_refresh_progress_visual()
	_refresh_medical_support()


func _refresh_progress_visual() -> void:
	if is_instance_valid(upgrade_visual):
		upgrade_visual.visible = progress_level > 0
	if is_instance_valid(medical_facility_visual):
		medical_facility_visual.visible = progress_level >= 2



func _refresh_medical_support() -> void:
	var has_doctor: bool = false
	for candidate in get_tree().get_nodes_in_group("doctors"):
		if candidate is Node3D and (candidate as Node3D).global_position.distance_to(global_position) <= 5.0:
			has_doctor = true
			break
	TreatmentSystem.configure_medical_support(progress_level, has_doctor)


func start_rest(player: Node3D) -> bool:
	if not is_instance_valid(player) or not SurvivalState.start_rest():
		return false
	player.set("interaction_message", "REST STARTED  •  TWO IN-GAME HOURS")
	return true


func start_sleep(player: Node3D) -> bool:
	if not is_instance_valid(player) or not SurvivalState.start_sleep(true):
		return false
	player.set("interaction_message", "SAFE SLEEP STARTED  •  EIGHT IN-GAME HOURS")
	return true


func start_medical_treatment(player: Node3D) -> int:
	if not is_instance_valid(player):
		return 0
	_refresh_medical_support()
	var started: int = TreatmentSystem.start_all_eligible_injury_treatments(true)
	if TreatmentSystem.start_doctor_infection_treatment(true):
		started += 1
	if TreatmentSystem.begin_general_illness_recovery(InventoryManager.get_count(&"water") > 0, SurvivalState.is_resting):
		started += 1
	if started > 0:
		player.set("interaction_message", "MEDICAL CARE STARTED  •  %d NEW TREATMENTS" % started)
	elif TreatmentSystem.get_active_treatment_count() > 0:
		player.set("interaction_message", "MEDICAL CARE ALREADY IN PROGRESS")
	else:
		player.set("interaction_message", "NO ELIGIBLE TREATMENT  •  DOCTOR OR REST MAY BE REQUIRED")
	return started
