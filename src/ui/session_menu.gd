extends CanvasLayer
## Lives outside campaign SubViewports. Pausing the tree blocks RTS polling,
## gameplay hotkeys and background fields as well as strategic map gestures.
var ui
var solo
var game
var cfg: ConfigFile
var list := VBoxContainer.new()
var previous_pause := false
var resolutions := [Vector2i(1280,720),Vector2i(1600,900),Vector2i(1920,1080),Vector2i(2560,1440)]

func setup(field, interface, preferences: ConfigFile) -> void:
	solo = field
	ui = interface
	cfg = preferences
	layer = 100
	name = "SessionMenu"
	process_mode = Node.PROCESS_MODE_ALWAYS
	hide()
	if ui:
		game = ui.game_manager
		ui.get_parent().add_child(self)
	else:
		solo.add_child(self)
	var shade := ColorRect.new()
	shade.color = Color("040c16c9")
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	if ui:
		panel.theme = ui.theme
	var margin := MarginContainer.new()
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side,18)
	panel.add_child(margin)
	list.custom_minimum_size.x = 420
	list.add_theme_constant_override("separation",7)
	margin.add_child(list)
	apply_display()

func field_now():
	if solo:
		return solo
	if game.battle_host and game.battle_host.visible:
		return game.battle_host.field
	return null

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or event.keycode!=KEY_ESCAPE or not event.pressed or event.echo:
		return
	if game and not game.is_game_active():
		return
	get_viewport().set_input_as_handled()
	if visible:
		resume()
		return
	open()

func open(show_settings := false) -> void:
	if get_tree().paused:
		return
	previous_pause = game.is_paused() if game else solo.paused
	if game:
		game.set_paused(true)
	else:
		solo.paused = true
		solo.direct.sync()
	var field = field_now()
	if field:
		field.selecting = false
		field.middle_drag = false
		field.selection_box.hide()
	if ui:
		ui.map_view.dragging = false
	get_tree().paused = true
	show()
	if show_settings:
		settings()
	else:
		home()

func resume() -> void:
	hide()
	get_tree().paused = false
	if game:
		game.set_paused(previous_pause)
	else:
		solo.paused = previous_pause
		solo.direct.sync()

func page(title: String) -> void:
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size",21)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(label)
	list.add_child(HSeparator.new())

func action(title: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 34
	button.pressed.connect(callback)
	list.add_child(button)
	return button

func home() -> void:
	page("MERIDIAN    /    PAUSED")
	action("Resume",resume)
	action("Settings",settings)
	if game:
		action("Save Game",slots.bind(true))
		action("Load Game",slots.bind(false))
		if field_now():
			action("Return to Strategic Map",to_map)
		else:
			for id in game.battle_hosts:
				var record = game.game_state.battles[id]
				if game.game_state.formations[record.participants[0]].owner==game.game_state.selected_country_id:
					action("Return to Active Battle  ·  "+str(id),to_field.bind(id))
					break
	action("Main Menu",confirm.bind("Leave without saving?",main_menu))
	action("Quit Game",confirm.bind("Quit without saving?",get_tree().quit))

func to_map() -> void:
	game.battle_host.focus_battle(false)
	ui._show_panel(ui.strategic_panel)
	resume()

func to_field(id: String) -> void:
	resume()
	game.enter_battle(id)

func main_menu() -> void:
	if game:
		if field_now():
			to_map()
		else:
			resume()
		ui._on_main_menu_pressed()
	else:
		solo.orders.leave()
		resume()
		get_tree().change_scene_to_file("res://scenes/main.tscn")

func confirm(message: String, callback: Callable) -> void:
	page(message)
	action("Confirm",callback)
	action("Cancel",home)

func slots(saving: bool) -> void:
	page("Save Game" if saving else "Load Game")
	for slot in range(1,4):
		var info = game.get_save_slot_info(slot)
		var title := "Slot %d   /   %s" % [slot,str(info.saved_at) if info.valid else "Empty"]
		var callback := use_slot.bind(slot,saving)
		if not saving or info.valid:
			callback = confirm.bind("Overwrite slot %d?" % slot if saving else "Replace current session?",callback)
		action(title,callback).disabled = not saving and not info.valid
	action("Back",home)

func use_slot(slot: int, saving: bool) -> void:
	if saving:
		page("Saved to slot %d" % slot if game.save_game(slot) else "Save failed")
		action("Back",home)
	elif game.load_game(slot):
		ui.show()
		previous_pause = game.is_paused()
		resume()
	else:
		page("Load failed")
		action("Back",home)

func store(section: String, key: String, value: Variant) -> void:
	cfg.set_value(section,key,value)
	if cfg.save("user://display.cfg")!=OK:
		push_warning("Could not save settings")
	if game:
		for host in game.battle_hosts.values():
			host.field.direct.preferences = cfg
			host.field.hud.visible = cfg.get_value("gameplay","hud",true)
	else:
		solo.hud.visible = cfg.get_value("gameplay","hud",true)
	if section=="display":
		apply_display()

func apply_display() -> void:
	var window := get_window()
	var full: bool = cfg.get_value("display","fullscreen",false)
	var mode := Window.MODE_FULLSCREEN if full else Window.MODE_WINDOWED
	if window.mode!=mode:
		window.mode = mode
	var size = cfg.get_value("display","resolution",Vector2i.ZERO)
	var default_size := Vector2i(
		int(ProjectSettings.get_setting("display/window/size/window_width_override",0)),
		int(ProjectSettings.get_setting("display/window/size/window_height_override",0)))
	# On an exactly matching display, Windows can clamp a decorated 1080p
	# window below 1080p. Use a borderless window only for the native fit.
	var saved_size: bool = size in resolutions
	if not full and not window.is_embedded() and DisplayServer.get_name()!="headless":
		var screen := window.current_screen
		var launched_at_default := window.size.x==default_size.x and window.get_size_with_decorations().y>=default_size.y
		var wants_default: bool = size==default_size if saved_size else launched_at_default
		var native_fit := wants_default and default_size==DisplayServer.screen_get_size(screen)
		if native_fit and not window.borderless:
			window.borderless = true
			window.position = DisplayServer.screen_get_position(screen)
			window.size = default_size
		elif saved_size and not native_fit and window.borderless:
			window.borderless = false
	if not full and saved_size and window.size!=size:
		window.size = size
	if cfg.has_section_key("display","vsync"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if cfg.get_value("display","vsync") else DisplayServer.VSYNC_DISABLED)
	AudioServer.set_bus_mute(0,cfg.get_value("display","mute",false))
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.0001,cfg.get_value("display","volume",1.))))

func option(title: String, section: String, key: String, fallback := false) -> void:
	var toggle := CheckButton.new()
	toggle.text = title
	toggle.button_pressed = cfg.get_value(section,key,fallback)
	toggle.toggled.connect(func(on): store(section,key,on))
	list.add_child(toggle)

func slider(title: String, section: String, key: String, low: float, high: float) -> void:
	var label := Label.new()
	var bar := HSlider.new()
	bar.min_value = low
	bar.max_value = high
	bar.step = .05
	bar.value = cfg.get_value(section,key,1.)
	label.text = "%s   %d%%" % [title,roundi(bar.value*100)]
	bar.value_changed.connect(func(value):
		label.text = "%s   %d%%" % [title,roundi(value*100)]
		store(section,key,value))
	list.add_child(label)
	list.add_child(bar)

func settings() -> void:
	page("Settings")
	action("Controls",controls)
	if ui:
		preload("res://src/ui/command_style.gd").scale_menu(list,cfg,ui.set_ui_scale)
	action("Graphics",graphics)
	action("Gameplay",gameplay)
	slider("Master volume","display","volume",0.,1.)
	option("Mute audio","display","mute")
	action("Back",home)

func controls() -> void:
	page("Controls")
	slider("Mouse sensitivity","controls","sensitivity",.1,3.)
	option("RustDesk / absolute mouse","controls","remote_pointer")
	option("Invert vertical look","controls","invert")
	option("Toggle aim instead of hold","controls","toggle_ads")
	var help := Label.new()
	help.text = "V   Direct / RTS      Esc   Pause\nMouse   Look      Left   Fire      Right   Aim\n1–9   Equipment      R   Reload      M   Fire mode\nWASD   Move      Shift   Sprint\nCtrl   Crouch      Z   Prone      F6   Squad autonomy"
	if ui:
		help.text += "\n\nEarth   Drag to pan, scroll to zoom, click land to inspect\nTab   Layers     Space   Time     E   Economy     D   Diplomacy\nM   Forces     Ctrl-click   Group     Right-click   Move\nShift-right-click   Halt"
	list.add_child(help)
	action("Back",settings)

func graphics() -> void:
	page("Graphics")
	option("Fullscreen","display","fullscreen")
	var sizes := OptionButton.new()
	sizes.add_item("Window size")
	for size in resolutions:
		sizes.add_item("Windowed   %d × %d" % [size.x,size.y])
	sizes.select(resolutions.find(cfg.get_value("display","resolution",get_window().size))+1)
	sizes.item_selected.connect(func(i):
		if i>0:
			store("display","resolution",resolutions[i-1]))
	list.add_child(sizes)
	option("VSync","display","vsync",DisplayServer.window_get_vsync_mode()!=DisplayServer.VSYNC_DISABLED)
	action("Back",settings)

func gameplay() -> void:
	page("Gameplay")
	option("Show tactical HUD","gameplay","hud",true)
	var modes := OptionButton.new()
	for mode in preload("res://src/tactical/field_orders.gd").MODES:
		modes.add_item("New standalone squads   /   "+mode)
	modes.select(cfg.get_value("gameplay","autonomy",0))
	modes.item_selected.connect(func(i): store("gameplay","autonomy",i))
	list.add_child(modes)
	var field = field_now()
	if field and not field.orders.actor and not field.selected.is_empty():
		for i in 3:
			action("Selected squad   /   "+field.tactics.MODES[i],field.tactics.set_mode.bind(field,i))
	action("Back",settings)
