extends CanvasLayer
const CommandStyle = preload("res://src/ui/command_style.gd")
## One isolated physics world. Hiding it suspends presentation only.
var key := ""
var field
var screen: SubViewportContainer
var viewport_node: SubViewport
var manager: GameManager
var clock: Label

func open(game: GameManager, record: Dictionary) -> void:
	manager = game
	layer = 8
	screen = SubViewportContainer.new()
	add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.stretch = true
	viewport_node = SubViewport.new()
	viewport_node.own_world_3d = true
	screen.add_child(viewport_node)
	field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.campaign = record
	field.host = self
	field.map_size = record.get("map_size","small")
	var seed: int = field.FirstBattle.SEED if field.FirstBattle.applies(record) else int(record.seed)
	field.map_seed = int(record.get("terrain_changes",{}).get("seed",seed))
	field.set_campaign_location(record.site)
	viewport_node.add_child(field)
	var back := Button.new()
	back.text = "Return to Earth"
	add_child(back)
	back.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	back.position = Vector2(get_viewport().get_visible_rect().size.x-195,18)
	back.custom_minimum_size = Vector2(175,42)
	clock = Label.new()
	add_child(clock)
	clock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	clock.position = back.position + Vector2(0,48)
	clock.add_theme_color_override("font_shadow_color",Color.BLACK)
	var switch := Button.new()
	switch.text = "Next battle"
	add_child(switch)
	switch.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	switch.position = back.position + Vector2(0,80)
	switch.custom_minimum_size = Vector2(175,36)
	if field.FirstBattle.applies(record):
		switch.text = "Withdraw..."
		switch.pressed.connect(confirm_withdrawal)
		var brief := Button.new()
		brief.text = "Field briefing"
		add_child(brief)
		brief.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		brief.offset_left = -325
		brief.offset_right = -205
		brief.offset_top = 98
		brief.offset_bottom = 134
		brief.pressed.connect(show_brief)
	else:
		switch.pressed.connect(func():
			var ids := manager.game_state.active_battle_refs
			if ids.size()>1:
				manager.enter_battle(ids[(ids.find(key)+1)%ids.size()]))
	game.simulation_advanced.connect(refresh_clock)
	refresh_clock()
	back.pressed.connect(focus_battle.bind(false))
	focus_battle(false)
	game.pause_changed.connect(set_paused)
	set_paused(game.is_paused())

func confirm_withdrawal() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.title = "Withdraw from Orchard Crossing?"
	dialog.dialog_text = "Your squads will head for the exit. Resume time for them to move."
	dialog.ok_button_text = "Order withdrawal"
	add_child(dialog)
	dialog.confirmed.connect(func():
		manager.withdraw(key)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func show_brief() -> void:
	# Direct mode owns the pointer; pause releases it before opening the brief.
	manager.set_paused(true)
	var brief := AcceptDialog.new()
	brief.title = field.FirstBattle.TITLE
	brief.theme = CommandStyle.theme()
	brief.add_theme_stylebox_override("panel",CommandStyle.box("122839",16,CommandStyle.EDGE))
	brief.ok_button_text = "To the battlefield"
	brief.dialog_text = "Hold BRAVO when the 10-minute clock reaches zero.\n\nDrag to select a squad, then right-click to move.\nV takes over the selected unit; V again returns to command.\nOpen the support icon for a reserve formation.\n\nSpace starts or pauses the clock."
	add_child(brief)
	brief.confirmed.connect(brief.queue_free)
	brief.canceled.connect(brief.queue_free)
	brief.popup_centered()


func refresh_clock() -> void:
	clock.text = "Earth   "+Time.get_datetime_string_from_unix_time(manager.game_state.simulation_unix_time,true).left(16)

func _input(event: InputEvent) -> void:
	if not visible or not field.field_control:
		return
	# Campaign Space belongs to the foreground host, not to the hidden Earth
	# UI or the direct-control handler that consumes foreground keys.
	if event is InputEventKey and event.keycode==KEY_SPACE:
		if event.pressed and not event.echo and not field.ended:
			manager.toggle_pause()
		get_viewport().set_input_as_handled()
		return
	if field.direct.handle(event):
		get_viewport().set_input_as_handled()

func set_paused(value: bool) -> void:
	field.paused = value
	field.direct.sync()

func focus_battle(show_field: bool) -> void:
	if not show_field:
		field.orders.leave()
		field._clean_tracers(1.0)
	for unit in field.units:
		if unit.presentation and unit.presentation.player:
			unit.presentation.player.process_mode = Node.PROCESS_MODE_INHERIT if show_field else Node.PROCESS_MODE_DISABLED
		if show_field and unit.kind=="vehicle" and unit.presentation:
			unit.presentation.rotation.y = unit.kit.facing
	field.set_local_presentation_active(show_field)
	field.set_process(show_field)
	field.field_control = show_field
	field.selecting = false
	field.middle_drag = false
	field.selection_box.hide()
	visible = show_field
	viewport_node.gui_disable_input = not show_field
	viewport_node.render_target_update_mode = SubViewport.UPDATE_ALWAYS if show_field else SubViewport.UPDATE_DISABLED
	if show_field:
		set_paused(manager.is_paused())
	manager.battle_view_changed.emit(show_field)

func _physics_process(_delta: float) -> void:
	if field.ended:
		manager.finish_engagement(key)
