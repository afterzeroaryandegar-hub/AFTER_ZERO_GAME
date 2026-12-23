extends CanvasLayer
## Lightweight offline pause, save, audio and session controls.

@export var player_path: NodePath = NodePath("../Player")

var overlay: ColorRect
var status_label: Label
var player: Node3D


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	player = get_node_or_null(player_path) as Node3D
	_build_menu()
	SimulationClock.emergency_paused.connect(_on_emergency_pause)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		if overlay != null:
			_set_paused(not get_tree().paused)
			get_viewport().set_input_as_handled()


func _build_menu() -> void:
	overlay = ColorRect.new()
	overlay.name = "PauseOverlay"
	overlay.color = Color(0.015, 0.02, 0.025, 0.88)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.offset_left = -190.0
	panel.offset_top = -220.0
	panel.offset_right = 190.0
	panel.offset_bottom = 220.0
	overlay.add_child(panel)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	panel.add_child(column)

	var heading := Label.new()
	heading.text = "PAUSED"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 28)
	column.add_child(heading)

	status_label = Label.new()
	status_label.text = "Game paused"
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(status_label)

	_add_button(column, "Resume", _resume)
	_add_button(column, "Save Game", _save_game)

	var volume_caption := Label.new()
	volume_caption.text = "MASTER VOLUME"
	column.add_child(volume_caption)
	var volume := HSlider.new()
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.05
	volume.value = AudioServer.get_bus_volume_linear(0)
	volume.value_changed.connect(_set_master_volume)
	column.add_child(volume)

	_add_button(column, "Restart Run", _restart)
	_add_button(column, "Quit to Desktop", _quit)


func _add_button(parent: VBoxContainer, caption: String, callback: Callable) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(0, 38)
	button.pressed.connect(callback)
	parent.add_child(button)


func _on_emergency_pause(reason: String) -> void:
	overlay.visible = true
	status_label.text = "PAUSED  •  " + reason
	get_tree().paused = true


func _set_paused(value: bool) -> void:
	overlay.visible = value
	get_tree().paused = value
	if not value:
		SimulationClock.set_simulation_enabled(true)


func _resume() -> void:
	_set_paused(false)


func _save_game() -> void:
	if is_instance_valid(player) and SaveManager.save_game(player):
		status_label.text = "GAME SAVED"
	else:
		status_label.text = "SAVE FAILED"


func _restart() -> void:
	_set_paused(false)
	HealthAuthority.reset()
	SimulationClock.reset_clock()
	SaveManager.clear_save_data()
	SessionController.reset_run()
	get_tree().reload_current_scene()


func _quit() -> void:
	get_tree().quit()


func _set_master_volume(value: float) -> void:
	AudioServer.set_bus_volume_linear(0, value)
