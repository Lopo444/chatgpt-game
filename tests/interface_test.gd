extends SceneTree

var failed := false
func _initialize() -> void:
	run.call_deferred()

func capture(label: String, panel: Control) -> void:
	for i in 3:
		await process_frame
	if not panel.visible or not Rect2(Vector2.ZERO,Vector2(1280,720)).encloses(panel.get_global_rect()):
		push_error(label+" outside canvas "+str(panel.get_global_rect()))
		failed = true
	if DisplayServer.get_name()=="headless":
		return
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	print(label," ",picture.get_size())
	var path := "res://tools/reports/"+label+str(picture.get_width())
	picture.save_png(path+".png")
	picture.resize(640,360,Image.INTERPOLATE_LANCZOS)
	picture.save_png(path+"-small.png")

func map_orders(ui: MainUI) -> void:
	var view := ui.map_view
	var ops = view.operations
	var game := ui.game_manager
	var s := game.game_state
	var a := "formation_usa_line"
	var b := "formation_usa_mobile"
	var site := Vector2(-121.49,38.58)
	ops.select_group(a)
	assert(ops.intercept_button.disabled)
	assert(game.order_formation(a,site) and game.order_formation(b,site+Vector2(0.7,0)))
	ops.clear_selection()
	view.camera_offset = site
	view.zoom = 90
	view.queue_redraw()
	for id in [a,b]:
		var event := InputEventMouseButton.new()
		event.position = view._map_to_screen(GameState.Forces.xy(s.formations[id].origin))
		event.button_index = MOUSE_BUTTON_LEFT
		event.ctrl_pressed = id==b
		event.pressed = true
		view._gui_input(event)
		event.pressed = false
		view._gui_input(event)
	assert(ops.picked==[a,b] and ops.intercept_button.disabled)
	ops.organize.emit()
	var roster = ui.forces.command
	assert(roster.selection().size()==2)
	roster.make(1)
	roster.select_ids([b])
	roster.confirm_move(b)
	assert(roster.apply.disabled and s.formations[b].get("hq","")=="")
	roster.confirm_move(s.formations[a].hq)
	roster.commit()
	assert(s.formations[b].hq==s.formations[a].hq)
	roster.select_ids([a])
	roster.label.text = "Sierra"
	roster.rename_selected()
	ui.forces.closed.emit()
	assert(not ui.forces.visible and view.is_visible_in_tree())
	var zoom_event := InputEventMouseButton.new()
	zoom_event.position = view.size/2
	zoom_event.pressed = true
	zoom_event.button_index = MOUSE_BUTTON_WHEEL_UP
	var old_zoom: float = view.zoom
	view._gui_input(zoom_event)
	assert(view.zoom>old_zoom)
	ops.click(view._map_to_screen(site),false)
	assert(ops.selected==a and ops.heading.text=="Sierra" and ops.intercept_button.disabled)
	ops.click(view._map_to_screen(Vector2(-130,38)),true)
	assert(s.formations[a].target.is_empty() and ops.info.text.contains("accepted"))
	ops.click(view._map_to_screen(site+Vector2(0.4,0.3)),true)
	assert(not s.formations[a].target.is_empty() and ops.progress.visible and ops.halt.visible)
	s.advance_simulation(1800)
	ops.update_status()
	assert(ops.card.size.y<view.size.y and ops.progress.value>0 and ops.summary.text.contains("min left"))
	await capture("orders",ui.strategic_panel)
	ops.stop_orders()
	assert(s.formations[a].target.is_empty())
	ops.click(view._map_to_screen(site+Vector2(0.4,0.3)),true)
	assert(not s.formations[a].target.is_empty())
	ops.clear_selection()

func run() -> void:
	if DisplayServer.get_name()=="headless":
		root.size = Vector2i(1280,720)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	if DisplayServer.get_name()!="headless":
		root.mode = Window.MODE_WINDOWED
		root.borderless = true
		root.size = Vector2i(2560,1440) if "large" in OS.get_cmdline_user_args() else Vector2i(1920,1080)
	var ui: MainUI = main.get_node("MainUI")
	var game := ui.game_manager
	game.save_system = SaveSystem.new("user://interface_test")
	await capture("menu",ui.main_menu_panel)
	ui._on_settings_pressed()
	await capture("settings",ui.settings_panel)
	game.start_new_game("usa")
	ui.speed_buttons[8].pressed.emit()
	game.set_process(false)
	if game.get_speed_multiplier()!=8 or game.is_paused():
		failed = true
	await capture("earth",ui.strategic_panel)
	var view := ui.map_view
	view.camera_offset = Vector2(-121.49,38.58)
	view.zoom = 80.0
	view._select_region(view.size/2)
	for i in ui.overlay.item_count:
		ui.overlay.select(i)
		ui._layer_selected(i)
		await process_frame
		if view.camera_offset!=Vector2(-121.49,38.58) or view.zoom!=80 or view.location.get("territory_id")!="region_usa_california":
			failed = true
		if view.overlay=="Roads":
			await capture("roads",ui.strategic_panel)
	ui.overlay.select(0)
	ui._layer_selected(0)
	view.set_map_mode(StrategicMapView.MapMode.GLOBAL)
	ui._show_panel(ui.forces)
	ui.forces.open()
	ui.forces.raise_group("mobile")
	ui.forces.fund("recruits")
	var start := Time.get_ticks_usec()
	for i in 200:
		ui.forces.refresh()
	print("200 forces updates us ",Time.get_ticks_usec()-start)
	await capture("forces",ui.forces)
	ui.forces.switch(true)
	ui.forces.command.make(1)
	var tree: Tree = ui.forces.command.tree
	var first := tree.get_root().get_first_child()
	first.get_next().select(0)
	ui.forces.command.confirm_move(first.get_metadata(0))
	ui.forces.command.commit()
	if game.game_state.formations.formation_usa_line.get("hq","")=="":
		failed = true
	tree.get_root().get_first_child().select(0)
	ui.forces.command.inspect()
	await capture("command",ui.forces)
	ui.forces.switch(false)
	ui.forces.focus_group()
	if not ui.strategic_panel.visible or ui.map_view.operations.selected!="formation_usa_mobile_1":
		failed = true
	await map_orders(ui)
	ui.open_foreign()
	await capture("diplomacy",ui.foreign)
	ui.foreign.closed.emit()
	ui._on_economy_pressed()
	ui.page = "Markets"
	ui._update_economy_summary()
	await capture("economy",ui.economic_panel)
	ui._on_save_game_pressed()
	await capture("slots",ui.slot_panel)
	ui._on_slot_pressed(1)
	ui._on_main_menu_pressed()
	ui.resume_button.pressed.emit()
	if not game.is_game_active() or not game.game_state.formations.has("formation_usa_mobile_1"):
		failed = true
	assert(game.game_state.formations.formation_usa_line.callsign=="Sierra")
	assert(game.game_state.formations.formation_usa_line.target and game.game_state.formations.formation_usa_line.hq==game.game_state.formations.formation_usa_mobile.hq)
	main.free()
	if not failed:
		print("Interface tests passed.")
	quit(1 if failed else 0)
