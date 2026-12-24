extends Node
## Deterministic world-climate producer. Scene exports are the authoritative local weather sample.
## [PLACEHOLDER] PROVISIONAL INTEGRATION SAMPLE: neutral 20°C, 1s sample cadence and 5-unit safehouse proximity are placeholders, not final weather, shelter or world-scale decisions.

@export_range(-50.0, 60.0, 0.5) var ambient_temperature_c: float = 20.0
@export var clothing_protection: bool = false
@export var heating_or_cooling_source: bool = false
@export var wind_exposure: bool = false
@export var rain_exposure: bool = false
@export var wetness_exposure: bool = false
@export var player_path: NodePath = NodePath("../Player")
@export_range(0.5, 5.0, 0.5) var sample_interval_seconds: float = 1.0

var _sample_elapsed: float = 0.0


func _process(delta: float) -> void:
	_sample_elapsed += delta
	if _sample_elapsed < sample_interval_seconds:
		return
	_sample_elapsed = 0.0
	_publish_player_environment()


func _publish_player_environment() -> void:
	var player := get_node_or_null(player_path) as Node3D
	if not is_instance_valid(player):
		return
	var sheltered: bool = false
	for candidate in get_tree().get_nodes_in_group("safehouses"):
		if not (candidate is Node3D):
			continue
		if player.global_position.distance_to((candidate as Node3D).global_position) <= 5.0:
			sheltered = true
			break
	SurvivalState.set_environment_snapshot(
		ambient_temperature_c,
		clothing_protection,
		sheltered,
		heating_or_cooling_source,
		wind_exposure,
		rain_exposure,
		wetness_exposure,
		sheltered,
		sheltered
	)
