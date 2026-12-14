class_name MainUI
extends Control

const SPEED_MULTIPLIERS: Array[int] = [1, 2, 4, 8]

@onready var game_manager: GameManager = get_node("../GameManager") as GameManager

var main_menu_panel: PanelContainer
var strategic_panel: PanelContainer
var settings_panel: PanelContainer
var slot_panel: PanelContainer
var date_label: Label
var status_label: Label
var slot_title_label: Label
var slot_status_label: Label
var pause_button: Button
var speed_buttons: Dictionary[int, Button] = {}
var slot_buttons: Dictionary[int, Button] = {}
var slot_action: String = "load"


func _ready() -> void:
	_build_ui()
	_connect_signals()
	_show_panel(main_menu_panel)
	_update_status("Ready")


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var background: ColorRect = ColorRect.new()
	background.color = Color(0.06, 0.08, 0.11)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	main_menu_panel = _create_centered_panel("ChatGPT Game")
	_build_main_menu(main_menu_panel)
	add_child(main_menu_panel)

	strategic_panel = _create_centered_panel("Strategic Command")
	_build_strategic_screen(strategic_panel)
	add_child(strategic_panel)

	settings_panel = _create_centered_panel("Settings")
	_build_settings(settings_panel)
	add_child(settings_panel)

	slot_panel = _create_centered_panel("Save Slots")
	_build_slot_panel(slot_panel)
	add_child(slot_panel)

	status_label = Label.new()
	status_label.text = ""
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.position = Vector2(0, 680)
	status_label.size = Vector2(1280, 24)
	add_child(status_label)


func _connect_signals() -> void:
	game_manager.game_started.connect(_on_game_started)
	game_manager.game_loaded.connect(_on_game_loaded)
	game_manager.game_saved.connect(_on_game_saved)
	game_manager.game_error.connect(_on_game_error)
	game_manager.simulation_advanced.connect(_on_simulation_advanced)
	game_manager.speed_changed.connect(_on_speed_changed)
	game_manager.pause_changed.connect(_on_pause_changed)


func _build_main_menu(panel: PanelContainer) -> void:
	var layout: VBoxContainer = panel.get_node("Layout") as VBoxContainer
	var new_game_button: Button = _create_button("New Game")
	new_game_button.pressed.connect(_on_new_game_pressed)
	layout.add_child(new_game_button)

	var load_game_button: Button = _create_button("Load Game")
	load_game_button.pressed.connect(_on_load_game_pressed)
	layout.add_child(load_game_button)

	var settings_button: Button = _create_button("Settings")
	settings_button.pressed.connect(_on_settings_pressed)
	layout.add_child(settings_button)

	var exit_button: Button = _create_button("Exit")
	exit_button.pressed.connect(_on_exit_pressed)
	layout.add_child(exit_button)


func _build_strategic_screen(panel: PanelContainer) -> void:
	var layout: VBoxContainer = panel.get_node("Layout") as VBoxContainer
	date_label = Label.new()
	date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(date_label)

	var speed_layout: HBoxContainer = HBoxContainer.new()
	speed_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(speed_layout)

	pause_button = _create_button("Pause")
	pause_button.pressed.connect(_on_pause_pressed)
	speed_layout.add_child(pause_button)

	for multiplier in SPEED_MULTIPLIERS:
		var speed_button: Button = _create_button("%dx" % multiplier)
		speed_button.toggle_mode = true
		speed_button.pressed.connect(_on_speed_pressed.bind(multiplier))
		speed_buttons[multiplier] = speed_button
		speed_layout.add_child(speed_button)

	var action_layout: HBoxContainer = HBoxContainer.new()
	action_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(action_layout)

	var save_button: Button = _create_button("Save Game")
	save_button.pressed.connect(_on_save_game_pressed)
	action_layout.add_child(save_button)

	var main_menu_button: Button = _create_button("Main Menu")
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	action_layout.add_child(main_menu_button)


func _build_settings(panel: PanelContainer) -> void:
	var layout: VBoxContainer = panel.get_node("Layout") as VBoxContainer
	var no_settings_label: Label = Label.new()
	no_settings_label.text = "No settings available"
	no_settings_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(no_settings_label)

	var back_button: Button = _create_button("Back")
	back_button.pressed.connect(_on_settings_back_pressed)
	layout.add_child(back_button)


func _build_slot_panel(panel: PanelContainer) -> void:
	var layout: VBoxContainer = panel.get_node("Layout") as VBoxContainer
	slot_title_label = Label.new()
	slot_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(slot_title_label)

	for slot in range(1, 4):
		var slot_button: Button = _create_button("")
		slot_button.pressed.connect(_on_slot_pressed.bind(slot))
		slot_buttons[slot] = slot_button
		layout.add_child(slot_button)

	slot_status_label = Label.new()
	slot_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(slot_status_label)

	var back_button: Button = _create_button("Back")
	back_button.pressed.connect(_on_slot_back_pressed)
	layout.add_child(back_button)


func _create_centered_panel(title: String) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 440)
	panel.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER,
		Control.PRESET_MODE_KEEP_SIZE
	)
	panel.position = Vector2(-220, -220)

	var layout: VBoxContainer = VBoxContainer.new()
	layout.name = "Layout"
	layout.add_theme_constant_override("separation", 14)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.offset_left = 24
	layout.offset_top = 24
	layout.offset_right = -24
	layout.offset_bottom = -24
	panel.add_child(layout)

	var title_label: Label = Label.new()
	title_label.text = title
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.add_theme_font_size_override("font_size", 28)
	layout.add_child(title_label)
	return panel


func _create_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(240, 44)
	button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	return button


func _show_panel(panel: PanelContainer) -> void:
	main_menu_panel.visible = panel == main_menu_panel
	strategic_panel.visible = panel == strategic_panel
	settings_panel.visible = panel == settings_panel
	slot_panel.visible = panel == slot_panel


func _open_slot_panel(action: String) -> void:
	slot_action = action
	slot_title_label.text = "Load Game" if action == "load" else "Save Game"
	for slot in range(1, 4):
		var slot_info: Dictionary = game_manager.get_save_slot_info(slot)
		var slot_button: Button = slot_buttons[slot]
		var slot_text: String = "Slot %d" % slot
		if slot_info["exists"]:
			slot_text += " - " + ("Valid" if slot_info["valid"] else "Invalid")
		else:
			slot_text += " - Empty"
		slot_button.text = slot_text
		slot_button.disabled = action == "load" and not slot_info["exists"]
	slot_status_label.text = ""
	_show_panel(slot_panel)


func _update_date_label() -> void:
	var datetime: Dictionary = game_manager.get_simulation_datetime()
	date_label.text = "%04d-%02d-%02d %02d:%02d" % [
		datetime["year"],
		datetime["month"],
		datetime["day"],
		datetime["hour"],
		datetime["minute"],
	]


func _update_status(message: String) -> void:
	status_label.text = message


func _update_speed_controls() -> void:
	var active_speed: int = game_manager.get_speed_multiplier()
	for multiplier in speed_buttons.keys():
		speed_buttons[multiplier].button_pressed = multiplier == active_speed
	pause_button.text = "Resume" if game_manager.is_paused() else "Pause"


func _on_new_game_pressed() -> void:
	game_manager.start_new_game()


func _on_load_game_pressed() -> void:
	_open_slot_panel("load")


func _on_settings_pressed() -> void:
	_show_panel(settings_panel)


func _on_exit_pressed() -> void:
	game_manager.exit_game()


func _on_save_game_pressed() -> void:
	_open_slot_panel("save")


func _on_main_menu_pressed() -> void:
	game_manager.return_to_main_menu()
	_show_panel(main_menu_panel)
	_update_status("Ready")


func _on_pause_pressed() -> void:
	game_manager.toggle_pause()


func _on_speed_pressed(multiplier: int) -> void:
	game_manager.set_speed_multiplier(multiplier)


func _on_settings_back_pressed() -> void:
	_show_panel(main_menu_panel)


func _on_slot_pressed(slot: int) -> void:
	if slot_action == "load":
		game_manager.load_game(slot)
	else:
		game_manager.save_game(slot)


func _on_slot_back_pressed() -> void:
	if game_manager.is_game_active():
		_show_panel(strategic_panel)
	else:
		_show_panel(main_menu_panel)


func _on_game_started() -> void:
	_show_panel(strategic_panel)
	_update_date_label()
	_update_speed_controls()
	_update_status("New game started")


func _on_game_loaded(slot: int) -> void:
	_show_panel(strategic_panel)
	_update_date_label()
	_update_speed_controls()
	_update_status("Loaded slot %d" % slot)


func _on_game_saved(slot: int) -> void:
	_show_panel(strategic_panel)
	_update_status("Saved slot %d" % slot)


func _on_game_error(message: String) -> void:
	_update_status(message)
	if slot_panel.visible:
		slot_status_label.text = message


func _on_simulation_advanced() -> void:
	_update_date_label()


func _on_speed_changed(_multiplier: int) -> void:
	_update_speed_controls()


func _on_pause_changed(_paused: bool) -> void:
	_update_speed_controls()
