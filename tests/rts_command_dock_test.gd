extends SceneTree
## Visual and interaction verification for the standalone tactical HUD.
var broken := false
var baseline := false
var graphics := false
var out := ""

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		printerr(message)
		broken = true

func capture(label: String) -> void:
	if not graphics or out.is_empty():
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(out.path_join(label+".png"))==OK,"Screenshot: "+label)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	baseline = "--before" in args
	graphics = DisplayServer.get_name()!="headless"
	out = OS.get_environment("MERIDIAN_CAPTURES")
	if graphics:
		root.borderless = true
		root.size = Vector2i(1280,720) if "--compact" in args else Vector2i(1920,1080)
	else:
		root.size = Vector2i(1280,720)
	if "--campaign" in args:
		await campaign_check()
		return
	var scene: PackedScene = load("res://scenes/tactical/rts_demo.tscn")
	var field = scene.instantiate()
	field.map_size = "small"
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	for i in 4:
		await process_frame
	var hud = field.hud
	var lead = field.units[0]
	hud.select_all(lead)
	field.orders.command(KEY_T)
	var selected: Array = field.selected.duplicate()
	check(selected.size()>1,"Squad is selected")
	field.camera_position = lead.position+Vector3(0,35,28)
	field.camera_pitch = -.89
	field._update_camera()
	hud.assign_control_group(1)
	hud.refresh(1.)
	for i in 4:
		await process_frame
	await capture("before-rtshud" if baseline else ("compact-rtshud" if "--compact" in args else "after-rtshud"))
	if not baseline:
		await exercise(field,selected)
	field.free()
	for i in 3:
		await process_frame
	print("RTS command dock ", "failed" if broken else "passed.")
	quit(int(broken))

func exercise(field, selected: Array) -> void:
	var hud = field.hud
	var canvas := Rect2(Vector2.ZERO,hud.size)
	for panel in [hud.detail_frame,hud.orders_frame,hud.selection_frame,hud.map_frame,hud.squad_frame,hud.drawer_toggle]:
		check(panel.is_visible_in_tree(),"HUD panel is visible")
		if graphics:
			check(canvas.grow(1).encloses(panel.get_global_rect()),"HUD panel is on canvas: "+str(panel.get_global_rect()))
	check(not hud.detail_frame.get_global_rect().intersects(hud.selection_frame.get_global_rect()),"Unit and selection panels do not overlap")
	check(not hud.selection_frame.get_global_rect().intersects(hud.orders_frame.get_global_rect()),"Selection and orders do not overlap")
	check(hud.squad_buttons.size()>1,"Friendly roster contains more than the selected squad")
	if graphics:
		await check_hover(field)
	var pick: Button = hud.squad_buttons.values()[-1]
	pick.pressed.emit()
	check(not field.selected.is_empty() and field.selected!=selected,"Roster picks another friendly group")
	var focus_before: Vector3 = field.camera_position
	var double_click := InputEventMouseButton.new()
	double_click.button_index = MOUSE_BUTTON_LEFT
	double_click.pressed = true
	double_click.double_click = true
	pick.gui_input.emit(double_click)
	check(not field.camera_position.is_equal_approx(focus_before),"Double-click centers the camera on a roster card")
	hud.group_buttons[0].pressed.emit()
	check(field.selected==selected,"Saved control group recalls the original selection")
	check(not hud.menu_frame.visible,"Reinforcements start collapsed")
	hud.pause_button.pressed.emit()
	check(not field.paused,"Pause button resumes standalone field")
	hud.pause_button.pressed.emit()
	check(field.paused,"Pause button pauses standalone field")
	hud.drawer_toggle.pressed.emit()
	hud.refresh(1.)
	await process_frame
	check(hud.menu_frame.visible and not hud.buttons.is_empty(),"Drawer exposes existing reinforcement actions")
	await capture("after-reinforcements" if "--compact" not in OS.get_cmdline_user_args() else "compact-reinforcements")
	hud.buttons.keys()[0].pressed.emit()
	check(not field.dispatch.is_empty(),"Drawer starts an eligible standalone purchase")
	hud.drawer_toggle.pressed.emit()
	hud.commands.get_child(1).pressed.emit()
	hud.refresh(1.)
	check(field.attack_move_enabled and hud.commands.get_child(1).button_pressed,"Order toggle reflects current state")
	var p := InputEventMouseButton.new()
	p.button_index = MOUSE_BUTTON_RIGHT
	p.pressed = true
	p.position = hud.map.size*.18
	var before: Vector3 = field.camera_position
	hud.pan(p)
	check(not field.camera_position.is_equal_approx(before),"Right-click navigation moves the camera")
	field.direct.focused = true
	field.orders.command(KEY_V)
	hud.refresh(1.)
	check(field.orders.actor==selected[0] and not hud.detail_frame.visible and not hud.squad_frame.visible and hud.control_badge.get_parent().visible,"RTS panels clear in first person")
	await capture("after-direct" if "--compact" not in OS.get_cmdline_user_args() else "compact-direct")
	field.orders.command(KEY_V)
	hud.refresh(1.)
	check(field.selected==selected and hud.detail_frame.visible and hud.squad_frame.visible,"Returning restores RTS panels and selection")

func campaign_check() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game: GameManager = main.get_node("GameManager")
	game.save_system = SaveSystem.new("user://rts_command_dock_fixture")
	game.set_process(false)
	game.start_new_game("usa")
	await process_frame
	var own := "formation_usa_line"
	var site := Vector2(-121.49,38.58)
	check(game.order_formation(own,site) and game.order_formation("formation_usa_mobile",Vector2(-120.42,38.85)) and game.negotiate("gbr","war"),"Campaign test setup is valid")
	GameState.Forces.settle(game.game_state.formations["formation_gbr_line"],game.formation_location(own),
		game.game_state.simulation_unix_time)
	if not game.intercept(own):
		check(false,"Campaign field opens")
		main.free()
		quit(1)
		return
	var battle = game.battle_host
	game.enter_battle(battle.key)
	var field = battle.field
	field.set_process(false)
	field.set_physics_process(false)
	for i in 4:
		await process_frame
	var hud = field.hud
	var friend = field.units.filter(func(u): return u.team==0 and u.kind=="infantry")[0]
	hud.select_all(friend)
	hud.refresh(1.)
	hud.drawer_toggle.pressed.emit()
	hud.refresh(1.)
	for i in 4:
		await process_frame
	check(hud.menu_frame.visible and hud.request_button.visible and hud.support.item_count>0,"Campaign support drawer exposes available groups")
	if graphics:
		check(Rect2(Vector2.ZERO,hud.size).encloses(hud.menu_frame.get_global_rect()),"Campaign drawer fits within the tactical viewport")
		var toggle_rect: Rect2 = hud.drawer_toggle.get_global_rect()
		for control in battle.get_children():
			if control is Button or control is Label:
				check(not toggle_rect.intersects(control.get_global_rect()),"Support toggle avoids the campaign header: "+str(control.get_global_rect()))
	await capture("after-campaign-support")
	hud.support.select(0)
	hud.request_button.pressed.emit()
	hud.refresh(1.)
	check(field.campaign.waves.has("formation_usa_mobile") and hud.waves.visible,
		"Campaign support is dispatched and shown as an incoming wave")
	var paused := game.is_paused()
	hud.pause_button.pressed.emit()
	check(paused!=game.is_paused() and field.paused==game.is_paused(),"Campaign pause button controls the host and field")
	main.free()
	for i in 3:
		await process_frame
	print("Campaign HUD ", "failed" if broken else "passed.")
	quit(int(broken))

func hover_over(button: Button) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = button.get_global_rect().get_center()
	motion.global_position = motion.position
	motion.relative = Vector2(1.,1.)
	root.push_input(motion,true)

func check_hover(field) -> void:
	var hud = field.hud
	var order: Button = hud.commands.get_child(1)
	check(order.text.is_empty() and order.icon!=null,"Common orders are recognizable icon buttons")
	check(hud.orders_frame.size.y<=42. and hud.strip_frame.size.y<=43.,"Command rows fit in a compact strip")
	hover_over(order)
	await create_timer(.38).timeout
	await process_frame
	var card: Control = hud.hover
	check(card.visible and card.caption.text=="Attack move" and card.description.text.contains("G"),"Pointer hover reveals the action and shortcut")
	if card.visible:
		check(card.get_global_rect().end.y<order.get_global_rect().position.y,"Bottom control tooltip opens above the icon")
		check(Rect2(Vector2.ZERO,hud.size).encloses(card.get_global_rect()),"Order tooltip stays in the viewport")
		await capture("hover-720" if "--compact" in OS.get_cmdline_user_args() else "hover-1080")
	hover_over(hud.drawer_toggle)
	await create_timer(.38).timeout
	await process_frame
	check(card.visible and card.caption.text=="Reinforcements","Top-right icon has a tooltip")
	if card.visible:
		check(Rect2(Vector2.ZERO,hud.size).encloses(card.get_global_rect()),"Top-right tooltip falls back below and stays on-screen")
		check(card.get_global_rect().position.y>hud.drawer_toggle.get_global_rect().end.y,"Tooltip only falls below if there is no space above")
	var leave := InputEventMouseMotion.new()
	leave.position = hud.size*.5
	leave.global_position = leave.position
	leave.relative = Vector2(1.,1.)
	root.push_input(leave,true)
	await process_frame
	check(not card.visible,"Hover card closes when the pointer leaves")
