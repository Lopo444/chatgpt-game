class_name MainUI
extends Control

const SPEED_MULTIPLIERS: Array[int] = [1, 2, 4, 8]

@onready var game_manager: GameManager = get_node("../GameManager") as GameManager

var foreign := preload("res://src/ui/foreign_office.gd").new()
var indicators := Label.new()
var forces := preload("res://src/ui/forces_panel.gd").new()
var resume_button := Button.new()
var latest := 0
var page := "Stock"
var economy_tabs := {}
var overlay := OptionButton.new()
var resources := GridContainer.new()
var context := PanelContainer.new()
var province := ""
var profile := Label.new()
const LAYERS := {"Hybrid":"Satellite and borders","Political":"Sovereign borders","Terrain":"NASA Blue Marble   /   February 2004","Provinces":"Zoom to 18x for administrative boundaries","Control":"Zoom to 18x   /   Cyan controlled   /   Orange occupied","Roads":"Zoom to 64x   /   Gold roads   /   Blue rivers   /   Route grid","Economy":"Industries by reporting region","Supply":"Bars show available supply"}
var preferences := ConfigFile.new()
var main_menu_panel: PanelContainer
var strategic_panel: PanelContainer
var economic_panel: PanelContainer
var settings_panel: PanelContainer
var slot_panel: PanelContainer
var date_label: Label
var status_label: Label
var slot_title_label: Label
var slot_status_label: Label
var pause_button: Button
var selected_country_label: Label
var controlled_country_label: Label
var territory_info_label: Label
var economy_summary_label: Label
var economic_industry_layout: VBoxContainer
var map_view: StrategicMapView
var speed_buttons: Dictionary[int, Button] = {}
var country_buttons: Dictionary[String, Button] = {}
var map_mode_buttons: Dictionary[int, Button] = {}
var economic_industry_buttons: Dictionary[String, Button] = {}
var slot_buttons: Dictionary[int, Button] = {}
var slot_action: String = "load"


func _ready() -> void:
	preferences.load("user://display.cfg")
	_build_ui()
	var pause_menu = preload("res://src/ui/session_menu.gd").new()
	pause_menu.setup.call_deferred(null,self,preferences)
	_connect_signals()
	game_manager.battle_view_changed.connect(func(active): visible = not active)
	game_manager.battle_report.connect(func(message):
		map_view.operations.clear_selection()
		territory_info_label.text = message
		_update_status(message))
	_show_panel(main_menu_panel)
	_update_selected_country_label()
	_update_status("Ready")


func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	theme = Theme.new()
	for key in ["normal","hover","pressed","hover_pressed","disabled","panel"]:
		var style := StyleBoxFlat.new()
		style.set_content_margin_all(9 if key=="panel" else 7)
		style.set_corner_radius_all(4)
		style.bg_color = Color({"panel":"0b1b29f7","normal":"20374b","hover":"305674","pressed":"086e71","hover_pressed":"087c7c","disabled":"162430"}[key])
		style.border_color = Color("59d8c4") if "pressed" in key else Color("34516a")
		style.border_width_bottom = 2
		theme.set_stylebox(key,"PanelContainer" if key=="panel" else "Button",style)
	theme.set_color("font_color","Label",Color("d8e7ef"))
	var background := TextureRect.new()
	background.texture = load("res://assets/world/political_earth.png")
	background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	background.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	background.modulate = Color(0.24,0.38,0.48)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	main_menu_panel = _create_centered_panel(
		"MERIDIAN   /   WORLD STRATEGY",
		Vector2(540, 620)
	)
	_build_main_menu(main_menu_panel)
	add_child(main_menu_panel)

	strategic_panel = _create_centered_panel(
		"Strategic Command",
		Vector2(920, 620)
	)
	_build_strategic_screen(strategic_panel)
	add_child(strategic_panel)
	strategic_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strategic_panel.offset_bottom = -40

	economic_panel = _create_centered_panel(
		"Economic Management",
		Vector2(770, 552)
	)
	_build_economic_screen(economic_panel)
	add_child(economic_panel)
	economic_panel.set_anchors_preset(PRESET_TOP_LEFT)
	economic_panel.position = Vector2(14,58)
	add_child(foreign)
	foreign.setup(game_manager,map_view)
	foreign.closed.connect(_on_economic_back_pressed)
	add_child(forces)
	forces.setup(game_manager,map_view.operations)
	forces.closed.connect(_on_economic_back_pressed)

	settings_panel = _create_centered_panel("Settings")
	_build_settings(settings_panel)
	add_child(settings_panel)

	slot_panel = _create_centered_panel("Save Slots")
	_build_slot_panel(slot_panel)
	add_child(slot_panel)

	status_label = Label.new()
	status_label.text = ""
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.clip_text = true
	status_label.position = Vector2(0, 680)
	status_label.size = Vector2(1280, 24)
	add_child(status_label)


func _connect_signals() -> void:
	game_manager.production_delivered.connect(func(country,item,amount):
		if country==game_manager.game_state.selected_country_id:
			var message := "Depot received   +%d   %s" % [amount,GameState.Mobilization.definitions.programs[item].label]
			_update_status(message)
			if forces.visible:
				forces.notice.text = message)
	game_manager.game_started.connect(_on_game_started)
	game_manager.game_loaded.connect(_on_game_loaded)
	game_manager.game_saved.connect(_on_game_saved)
	game_manager.game_error.connect(_on_game_error)
	game_manager.simulation_advanced.connect(_on_simulation_advanced)
	game_manager.speed_changed.connect(_on_speed_changed)
	game_manager.pause_changed.connect(_on_pause_changed)
	game_manager.country_selected.connect(_on_country_selected)
	game_manager.territorial_change.connect(_on_territorial_change)
	game_manager.economy_updated.connect(_on_economy_updated)
	game_manager.industry_constructed.connect(_on_industry_constructed)


func _build_main_menu(panel: PanelContainer) -> void:
	var layout: VBoxContainer = panel.get_node("Layout") as VBoxContainer
	selected_country_label = Label.new()
	selected_country_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(selected_country_label)

	for country in game_manager.get_available_countries():
		var country_id: String = country["id"]
		var country_button: Button = _create_button(country["name"])
		var country_color: Color = Color(country["color"])
		country_button.add_theme_color_override("font_color", country_color.lightened(0.65))
		country_button.add_theme_color_override(
			"font_hover_color",
			country_color.lightened(0.85)
		)
		country_button.pressed.connect(_on_country_button_pressed.bind(country_id))
		country_buttons[country_id] = country_button
		layout.add_child(country_button)

	var new_game_button: Button = _create_button("New Game")
	new_game_button.pressed.connect(_on_new_game_pressed)
	layout.add_child(new_game_button)
	resume_button.custom_minimum_size = Vector2(240,44)
	resume_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	resume_button.pressed.connect(func(): game_manager.load_game(latest))
	layout.add_child(resume_button)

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
	layout.add_theme_constant_override("separation", 5)
	var header := HBoxContainer.new()
	layout.add_child(header)
	layout.move_child(header, 0)
	var title := layout.get_child(1) as Label
	title.reparent(header)
	title.add_theme_font_size_override("font_size", 19)
	title.text = "MERIDIAN"
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 16)
	date_label = Label.new()
	date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(date_label)

	controlled_country_label = Label.new()
	controlled_country_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	header.add_child(controlled_country_label)
	indicators.add_theme_font_size_override("font_size",14)
	indicators.add_theme_color_override("font_color",Color("7eeacb"))
	header.add_child(indicators)

	var map_mode_layout: HBoxContainer = HBoxContainer.new()
	map_mode_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_child(map_mode_layout)

	for key in LAYERS:
		overlay.add_item(key)
	overlay.item_selected.connect(_layer_selected)
	overlay.tooltip_text = "Earth layers   /   Tab to cycle"
	map_mode_layout.add_child(overlay)
	var nation := _create_button("Country")
	nation.tooltip_text = "Country report   /   E economy   /   M forces   /   Space pause   /   Esc close"
	nation.pressed.connect(func():
		context.visible = not context.visible
		_profile())
	map_mode_layout.add_child(nation)
	var diplomacy := _create_button("Diplomacy")
	diplomacy.pressed.connect(open_foreign)
	map_mode_layout.add_child(diplomacy)
	var reset := _create_button("World")
	reset.pressed.connect(func(): map_view.set_map_mode(StrategicMapView.MapMode.GLOBAL))
	map_mode_layout.add_child(reset)
	map_view = StrategicMapView.new()
	map_view.custom_minimum_size = Vector2(760, 360)
	map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_view.territory_selected.connect(_on_territory_selected)
	map_view.earth_inspected.connect(_inspect_earth)
	map_view.region_selected.connect(_on_region_selected)
	map_view.subdivision_selected.connect(_on_subdivision_selected)
	layout.add_child(map_view)

	territory_info_label = Label.new()
	territory_info_label.clip_text = true
	territory_info_label.text = "Drag to pan   |   Scroll to zoom   |   Click to inspect or select a campaign country"
	territory_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(territory_info_label)
	map_view.operations = preload("res://src/ui/formation_layer.gd").new()
	map_view.operations.setup(map_view,game_manager,territory_info_label)
	map_view.add_child(context)
	context.position = Vector2(14,14)
	context.custom_minimum_size = Vector2(280,0)
	context.add_child(profile)
	context.hide()

	var speed_layout: HBoxContainer = HBoxContainer.new()
	speed_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(speed_layout)

	pause_button = _create_button("Pause")
	pause_button.pressed.connect(_on_pause_pressed)
	speed_layout.add_child(pause_button)

	for multiplier in SPEED_MULTIPLIERS:
		var speed_button: Button = _create_button("%dx" % multiplier)
		speed_button.toggle_mode = true
		speed_button.tooltip_text = "%d strategic minutes per second" % multiplier
		speed_button.pressed.connect(_on_speed_pressed.bind(multiplier))
		speed_buttons[multiplier] = speed_button
		speed_layout.add_child(speed_button)

	var action_layout: HBoxContainer = HBoxContainer.new()
	action_layout.alignment = BoxContainer.ALIGNMENT_CENTER
	speed_layout.add_child(action_layout)

	var save_button: Button = _create_button("Save Game")
	save_button.pressed.connect(_on_save_game_pressed)
	action_layout.add_child(save_button)

	var main_menu_button: Button = _create_button("Main Menu")
	main_menu_button.pressed.connect(_on_main_menu_pressed)
	action_layout.add_child(main_menu_button)

	var economy_button: Button = _create_button("Economy")
	economy_button.pressed.connect(_on_economy_pressed)
	action_layout.add_child(economy_button)
	var manage := _create_button("Forces")
	manage.pressed.connect(func():
		_on_global_map_pressed()
		_show_panel(forces)
		forces.open())
	action_layout.add_child(manage)
	var roster := _create_button("Cycle")
	roster.tooltip_text = "Cycle line group, mobile group, then clear. Click home land to deploy. Right-click to move. Shift-right-click to halt."
	roster.pressed.connect(func():
		if map_view.map_mode != StrategicMapView.MapMode.GLOBAL:
			_on_global_map_pressed()
		map_view.operations.cycle())
	action_layout.add_child(roster)
	var battle := _create_button("Intercept")
	battle.tooltip_text = "Pursue the nearest declared enemy within 150 km. Engage within 12 km. Right-click a marker to choose."
	action_layout.add_child(battle)
	map_view.operations.intercept_button = battle
	battle.disabled = true
	map_view.operations.organize.connect(func():
		_show_panel(forces)
		forces.open()
		forces.switch(true)
		forces.command.select_ids(map_view.operations.picked))
	battle.pressed.connect(func():
		if map_view.operations.battle_key!="":
			game_manager.enter_battle(map_view.operations.battle_key)
		else:
			_update_status(game_manager.intercept_order(map_view.operations.selected)))
	var board := preload("res://src/ui/battle_board.gd").new()
	board.name = "BattleBoard"
	add_child(board)
	board.setup(game_manager,map_view)
	var battles := _create_button("Battles")
	battles.pressed.connect(board.show_board)
	action_layout.add_child(battles)
	game_manager.battle_view_changed.connect(func(_active):
		map_view.operations.update_status()
		battles.text = "Battles (%d)" % game_manager.game_state.battles.size())
	for row in [map_mode_layout, speed_layout, action_layout]:
		for control in row.get_children():
			if control is Button:
				control.custom_minimum_size = Vector2(84 if control not in speed_buttons.values() else 54, 36)


func _build_economic_screen(panel: PanelContainer) -> void:
	var layout: VBoxContainer = panel.get_node("Layout") as VBoxContainer
	layout.add_theme_constant_override("separation",7)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(tabs)
	for category in ["Stock","Production","Markets","Government","Employment","Defense"]:
		var tab := Button.new()
		tab.text = category
		tab.toggle_mode = true
		economy_tabs[category] = tab
		tab.pressed.connect(func():
			page = category
			_update_economy_summary())
		tabs.add_child(tab)
	economy_summary_label = Label.new()
	economy_summary_label.text = "No economic data"
	economy_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	economy_summary_label.custom_minimum_size = Vector2(716, 54)
	layout.add_child(economy_summary_label)
	resources.columns = 8
	resources.add_theme_constant_override("h_separation",12)
	layout.add_child(resources)

	var industry_scroll: ScrollContainer = ScrollContainer.new()
	industry_scroll.custom_minimum_size = Vector2(716, 300)
	layout.add_child(industry_scroll)

	economic_industry_layout = VBoxContainer.new()
	economic_industry_layout.add_theme_constant_override("separation", 8)
	economic_industry_layout.size_flags_horizontal = SIZE_EXPAND_FILL
	industry_scroll.add_child(economic_industry_layout)

	for industry_type in game_manager.get_available_industry_types():
		var industry_type_id: String = industry_type["id"]
		var industry_button: Button = _create_button(
			"Construct " + industry_type["name"]
		)
		industry_button.pressed.connect(
			_on_construct_industry_pressed.bind(industry_type_id)
		)
		economic_industry_buttons[industry_type_id] = industry_button
		economic_industry_layout.add_child(industry_button)

	var back_button: Button = _create_button("Return to Strategic Map")
	back_button.pressed.connect(_on_economic_back_pressed)
	layout.add_child(back_button)


func _build_settings(panel: PanelContainer) -> void:
	var layout: VBoxContainer = panel.get_node("Layout") as VBoxContainer
	var fullscreen := CheckButton.new()
	fullscreen.visibility_changed.connect(func():
		fullscreen.set_pressed_no_signal(preferences.get_value("display","fullscreen",false)))
	fullscreen.text = "Fullscreen"
	fullscreen.button_pressed = preferences.get_value("display","fullscreen",false)
	layout.add_child(fullscreen)
	var mute := CheckButton.new()
	mute.text = "Mute audio"
	mute.visibility_changed.connect(func():
		mute.set_pressed_no_signal(preferences.get_value("display","mute",false)))
	mute.button_pressed = preferences.get_value("display","mute",false)
	layout.add_child(mute)
	var pace := OptionButton.new()
	for speed in SPEED_MULTIPLIERS:
		pace.add_item("New campaign speed   /   %dx" % speed,speed)
	pace.select(clampi(int(preferences.get_value("display","speed",0)),0,3))
	layout.add_child(pace)
	var apply := func():
		get_window().mode = Window.MODE_FULLSCREEN if fullscreen.button_pressed else Window.MODE_WINDOWED
		AudioServer.set_bus_mute(0,mute.button_pressed)
	apply.call()
	for control in [fullscreen,mute,pace]:
		var changed: Signal = control.item_selected if control==pace else control.toggled
		changed.connect(func(_value):
			preferences.set_value("display","fullscreen",fullscreen.button_pressed)
			preferences.set_value("display","mute",mute.button_pressed)
			preferences.set_value("display","speed",pace.selected)
			preferences.save("user://display.cfg")
			apply.call())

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


func _create_centered_panel(
	title: String,
	panel_size: Vector2 = Vector2(440, 440)
) -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = panel_size
	panel.set_anchors_and_offsets_preset(
		Control.PRESET_CENTER,
		Control.PRESET_MODE_KEEP_SIZE
	)
	panel.position = -panel_size / 2.0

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
	title_label.add_theme_color_override("font_color",Color("79e1ce"))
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


func open_foreign() -> void:
	_show_panel(strategic_panel)
	context.hide()
	foreign.open()

func _show_panel(panel: PanelContainer) -> void:
	foreign.hide()
	forces.visible = panel==forces
	main_menu_panel.visible = panel == main_menu_panel
	if main_menu_panel.visible:
		latest = 0
		var stamp := ""
		for slot in range(1,4):
			var info := game_manager.get_save_slot_info(slot)
			if info.valid and info.saved_at>=stamp:
				latest = slot
				stamp = info.saved_at
		resume_button.disabled = latest==0
		resume_button.text = "Continue   /   Slot %d" % latest if latest else "Continue   /   No saves"
	strategic_panel.visible = panel in [strategic_panel,economic_panel,forces]
	if panel!=strategic_panel:
		context.hide()
	economic_panel.visible = panel == economic_panel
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
			slot_text += " - " + (slot_info.saved_at.replace("T","  ") if slot_info["valid"] else "Invalid")
		else:
			slot_text += " - Empty"
		slot_button.text = slot_text
		slot_button.disabled = action == "load" and not slot_info["valid"]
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


func _on_subdivision_selected(region_id: String) -> void:
	var world_simulation: WorldSimulation = game_manager.get_world_simulation()
	var region: Dictionary = world_simulation.get_regional_territory_definition(
		region_id
	)
	if region.is_empty():
		territory_info_label.text = "Unknown regional territory"
		return
	var owner_id: String = world_simulation.get_regional_territory_owner(
		game_manager.get_game_state(),
		region_id
	)
	var controller_id: String = world_simulation.get_regional_territory_controller(
		game_manager.get_game_state(),
		region_id
	)
	var country: Dictionary = world_simulation.get_country_definition(
		region["country_id"]
	)
	var owner: Dictionary = world_simulation.get_country_definition(owner_id)
	var controller: Dictionary = world_simulation.get_country_definition(
		controller_id
	)
	territory_info_label.text = (
		"%s | Country: %s | Owner: %s | Controller: %s | Terrain: %s" % [
			region["display_name"],
			country.get("name", "Unknown"),
			owner.get("name", "Unknown"),
			controller.get("name", "Unknown"),
			region["terrain"],
		]
	)


func _update_selected_country_label() -> void:
	var country: Dictionary = game_manager.get_selected_country_definition()
	if country.is_empty():
		selected_country_label.text = "Selected country: None"
	else:
		selected_country_label.text = "Selected country: " + country["name"]


func _update_controlled_country_label() -> void:
	var country: Dictionary = game_manager.get_selected_country_definition()
	if country.is_empty():
		controlled_country_label.text = "Controlled country: None"
	else:
		var state := game_manager.game_state
		var e: Dictionary = state.economic_state[country.id]
		var ready := 0
		var total := 0
		for g in state.formations.values():
			if g.owner==country.id and g.personnel>0:
				ready += GameState.Forces.resources(g,state.simulation_unix_time).y
				total += 1
		indicators.text = "%.1fM   /   Ready %d%%   /   %d battle%s" % [e.population/1e6,ready/(100.0*maxi(total,1)),state.battles.size(),"" if state.battles.size()==1 else "s"]
		indicators.tooltip_text = "Population, mean formation readiness and ongoing engagements. D opens diplomacy."
		controlled_country_label.text = country["name"] + "   /   $%d" % game_manager.game_state.economic_state.get(country.id,{}).get("treasury",0)


func _update_map_mode_controls() -> void:
	var active_mode: StrategicMapView.MapMode = map_view.get_map_mode()
	for mode in map_mode_buttons.keys():
		map_mode_buttons[mode].button_pressed = mode == active_mode


func _configure_map() -> void:
	territory_info_label.text = "Click land to inspect   |   Forces manages reserves   |   Right-click to move"
	context.hide()
	province = ""
	map_view.configure(
		game_manager.get_world_simulation(),
		game_manager.get_game_state()
	)
	_update_map_mode_controls()


func _on_subdivision_map_pressed() -> void:
	map_view.set_map_mode(StrategicMapView.MapMode.SUBDIVISION)
	_update_map_mode_controls()


func _update_status(message: String) -> void:
	status_label.text = message


func _update_economy_summary() -> void:
	var summary: Dictionary = game_manager.get_economy_summary()
	if summary.is_empty():
		economy_summary_label.text = "No economic data"
		return

	for category in economy_tabs:
		economy_tabs[category].set_pressed_no_signal(category==page)
	var table := page in ["Stock","Markets","Production"]
	resources.visible = table
	economic_industry_layout.get_parent().visible = not table
	var state := game_manager.game_state
	var depot: Dictionary = state.depots[state.selected_country_id]
	var e: Dictionary = state.economic_state[state.selected_country_id]
	if table:
		var alerts := PackedStringArray()
		var rows := [["Resource","Stock","Output","Use","Net","Short","Limit","Price"]]
		for id in e.inventories:
			var net: int = summary.production_rates[id]-summary.consumption_rates[id]
			if summary.shortages[id]>0:
				alerts.append(game_manager.get_economic_good_definition(id).name)
			rows.append([game_manager.get_economic_good_definition(id).name,e.inventories[id],summary.production_rates[id],summary.consumption_rates[id],net,summary.shortages[id],e.storage_limits[id],summary.markets[id].current_price_milli])
		var sort_column := 5 if page=="Stock" else (7 if page=="Markets" else 2)
		var heading = rows.pop_front()
		rows.sort_custom(func(a,b): return a[sort_column]>b[sort_column])
		rows.push_front(heading)
		var index := 0
		for row in rows:
			for col in 8:
				if resources.get_child_count()<=index:
					var cell := Label.new()
					cell.add_theme_font_size_override("font_size",14)
					cell.mouse_filter = Control.MOUSE_FILTER_PASS
					if col==0 and index>=8:
						var meter := ProgressBar.new()
						meter.show_percentage = false
						meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
						meter.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
						meter.offset_top = -2
						for key in ["fill","background"]:
							var paint := StyleBoxFlat.new()
							paint.bg_color = Color("5cd8b9" if key=="fill" else "243646")
							meter.add_theme_stylebox_override(key,paint)
						cell.add_child(meter)
					cell.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if col else HORIZONTAL_ALIGNMENT_LEFT
					cell.size_flags_horizontal = SIZE_EXPAND_FILL
					resources.add_child(cell)
				var cell := resources.get_child(index) as Label
				cell.text = str(row[col]) if index<8 or col==0 else "%.2f" % (float(row[col])/1000.0)
				if index>=8:
					if col==0:
						cell.get_child(0).value = 100.0*row[1]/maxf(1,row[6])
					cell.tooltip_text = "%s   /   %s   /   Storage %.1f%% full" % [row[0],rows[0][col],100.0*row[1]/maxf(1,row[6])]
				cell.modulate = Color("7eeacb") if index<8 or (page=="Markets" and col==7) or (page=="Stock" and col==1) or (page=="Production" and col in [2,3,4]) else Color.WHITE
				if index>=8 and ((col==4 and row[col]<0) or (col==5 and row[col]>0)):
					cell.modulate = Color("ff9479")
				index += 1
		economy_summary_label.text = "%s    /    Treasury $%d    /    %d plants    /    Hourly flows    /    %d shortages" % [page,e.treasury,summary.industries.size(),alerts.size()]
		economy_summary_label.tooltip_text = "Shortages   "+", ".join(alerts) if alerts else "All tracked needs supplied"
		return
	var pages := {
		"Government":"Treasury   $%d\nMilitary spending to date   $%d\nConstruction and procurement draw from the same public funds." % [summary.treasury,depot.spent],
		"Employment":"Population   %d\nEmployed   %d\nUnemployed   %d" % [summary.population,summary.employed_workforce,summary.unemployment],
		"Defense":"Military spending   $%d     /     Orders   %d\nTrained reserves   %d\nUse Forces on Earth to place orders and organize replacements." % [depot.spent,depot.queue.size(),depot.stock.personnel]}
	economy_summary_label.text = pages[page]


func _update_speed_controls() -> void:
	var active_speed: int = game_manager.get_speed_multiplier()
	for multiplier in speed_buttons.keys():
		speed_buttons[multiplier].button_pressed = multiplier == active_speed and not game_manager.is_paused()
	pause_button.text = "Play %dx" % active_speed if game_manager.is_paused() else "Pause"


func _on_new_game_pressed() -> void:
	var index := clampi(int(preferences.get_value("display","speed",0)),0,3)
	game_manager.start_new_game("",SPEED_MULTIPLIERS[index])


func _on_economy_pressed() -> void:
	_show_panel(economic_panel)
	_update_economy_summary()


func _on_country_button_pressed(country_id: String) -> void:
	game_manager.select_country(country_id)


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


func _on_economic_back_pressed() -> void:
	_show_panel(strategic_panel)


func _on_construct_industry_pressed(industry_type_id: String) -> void:
	if game_manager.construct_industry(industry_type_id):
		_update_status("Industry construction completed")
	else:
		_update_status("Industry construction failed")


func _on_global_map_pressed() -> void:
	if map_view.map_mode!=StrategicMapView.MapMode.GLOBAL:
		map_view.set_map_mode(StrategicMapView.MapMode.GLOBAL)
	_update_map_mode_controls()


func _on_regional_map_pressed() -> void:
	map_view.set_map_mode(StrategicMapView.MapMode.REGIONAL)
	_update_map_mode_controls()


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
	_update_controlled_country_label()
	_update_speed_controls()
	_configure_map()
	_update_status("New game started")


func _on_game_loaded(slot: int) -> void:
	_show_panel(strategic_panel)
	_update_date_label()
	_update_controlled_country_label()
	_update_speed_controls()
	_configure_map()
	_update_status("Loaded slot %d" % slot)


func _on_game_saved(slot: int) -> void:
	_show_panel(strategic_panel)
	_update_status("Saved slot %d" % slot)


func _on_game_error(message: String) -> void:
	_update_status(message)
	if slot_panel.visible:
		slot_status_label.text = message


func _on_simulation_advanced() -> void:
	if context.visible:
		_profile()
	_update_date_label()
	_update_controlled_country_label()
	if economic_panel.visible:
		_update_economy_summary()


func _on_speed_changed(_multiplier: int) -> void:
	_update_speed_controls()


func _on_pause_changed(_paused: bool) -> void:
	_update_speed_controls()


func _on_country_selected(_country_id: String) -> void:
	if foreign.visible or forces.visible or economic_panel.visible:
		_show_panel(strategic_panel)
	_update_selected_country_label()
	_update_controlled_country_label()


func _on_territorial_change(_change: Dictionary) -> void:
	map_view.refresh()


func _on_economy_updated(_country_id: String) -> void:
	if economic_panel.visible:
		_update_economy_summary()


func _on_industry_constructed(_country_id: String, _industry_id: String) -> void:
	if _country_id!=game_manager.game_state.selected_country_id:
		return
	_update_economy_summary()
	_update_status("Industry construction completed")


func _on_territory_selected(territory_id: String) -> void:
	var world_simulation: WorldSimulation = game_manager.get_world_simulation()
	var territory: Dictionary = world_simulation.get_territory_definition(
		territory_id
	)
	if territory.is_empty():
		territory_info_label.text = "Unknown territory"
		return
	var owner_id: String = game_manager.get_territory_owner(territory_id)
	var controller_id: String = game_manager.get_territory_controller(
		territory_id
	)
	var owner: Dictionary = world_simulation.get_country_definition(owner_id)
	var controller: Dictionary = world_simulation.get_country_definition(
		controller_id
	)
	territory_info_label.text = "%s | Terrain: %s | Owner: %s | Controller: %s" % [
		territory["name"],
		territory["terrain"],
		owner.get("name", "Unknown"),
		controller.get("name", "Unknown"),
	]


func _inspect_earth(label: String, coordinates: Vector2) -> void:
	province = label
	if not economic_panel.visible and not forces.visible and not foreign.visible:
		context.visible = game_manager.game_state.economic_state.has(map_view.location.get("adm0",""))
		if context.visible:
			_profile()
	var status := "Inspection only" if map_view.selected_region_id.is_empty() else "Campaign country"
	var area: String = map_view.location.get("territory_id","")
	if game_manager.game_state.occupations.has(area):
		status = "Occupied by "+str(game_manager.game_state.occupations[area]).to_upper()
	elif map_view.location.get("adm0","")!="":
		status += " / "+game_manager.routes.relation(game_manager.game_state.selected_country_id,map_view.location.adm0)
	territory_info_label.text = "%s   |   %.4f lat   %.4f lon   |   %s" % [label, coordinates.y, coordinates.x, status]


func _on_region_selected(region_id: String) -> void:
	var world_simulation: WorldSimulation = game_manager.get_world_simulation()
	var region: Dictionary = world_simulation.get_geographic_region_definition(
		region_id
	)
	if region.is_empty():
		territory_info_label.text = "Unknown geographic region"
		return
	game_manager.select_country(region["country_id"])
	var country: Dictionary = world_simulation.get_country_definition(
		region["country_id"]
	)
	territory_info_label.text = "%s | Country: %s | Terrain: %s" % [
		region["display_name"],
		country.get("name", "Unknown"),
		region["terrain"],
	]

func _layer_selected(index: int) -> void:
	var key: String = overlay.get_item_text(index)
	map_view.set_overlay(key)
	_update_status(LAYERS[key])

func _profile() -> void:
	var state := game_manager.game_state
	var id := state.selected_country_id
	if not province.is_empty() and state.economic_state.has(map_view.location.get("adm0","")):
		id = map_view.location.adm0
	var e: Dictionary = state.economic_state[id]
	var people := 0
	for g in state.formations.values():
		if g.owner==id:
			people += int(g.personnel)
	var d: Dictionary = state.depots[id]
	profile.text = "%s   /   NATIONAL REPORT\n\nTreasury     $%d\nPopulation     %d\nEmployed     %d\nIndustries     %d\n\nPersonnel     %d\nReserves     %d\nOrders     %d\n\nCountry to close" % [id.to_upper(),e.treasury,e.population,e.employed_workforce,e.industries.size(),people,d.stock.personnel,d.queue.size()]
	if not province.is_empty() and map_view.location.get("adm0")==id:
		var region: String = map_view.location.get("territory_id","")
		var holder: String = state.occupations.get(region,state.territorial_control.get(region,{}).get("controller_country_id",id))
		var present := 0
		for key in state.formations:
			if not state.formations[key].origin.is_empty() and game_manager.formation_location(key).get("territory_id")==region:
				present += 1
		profile.text += "\n\n"+province+"\nControl   "+holder.to_upper()+"\nForces   "+str(present)+"    /    "+game_manager.routes.relation(state.selected_country_id,id)

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not strategic_panel.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE: _on_pause_pressed()
		KEY_E: _on_economy_pressed()
		KEY_D: open_foreign()
		KEY_M:
			_show_panel(forces)
			forces.open()
		KEY_TAB:
			overlay.select((overlay.selected+1)%overlay.item_count)
			_layer_selected(overlay.selected)
		_: return
	get_viewport().set_input_as_handled()
