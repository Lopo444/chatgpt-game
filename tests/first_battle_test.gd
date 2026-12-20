extends SceneTree
## Main-menu entry, source-of-truth debrief, and exact-once settlement.
const Scenario = preload("res://src/tactical/first_battle.gd")
var failures := 0
var captures := ""
var game: GameManager
var ui: MainUI

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> bool:
	if not ok:
		printerr(note)
		failures += 1
	return ok

func key(code: Key, pressed := true) -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = pressed
	return e

func snapshot(name: String) -> void:
	if DisplayServer.get_name()!="headless" and not captures.is_empty():
		for i in 3:
			await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(captures.path_join(name+".png"))==OK,"Capture "+name)

func run() -> void:
	if DisplayServer.get_name()!="headless":
		root.borderless = true
		captures = OS.get_environment("MERIDIAN_CAPTURES")
		if not captures.is_empty():
			DirAccess.make_dir_recursive_absolute(captures)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	game = main.get_node("GameManager")
	ui = main.get_node("MainUI")
	game.save_system = SaveSystem.new("user://orchard_fixture")
	game.set_process(false)
	await process_frame
	await snapshot("01_main_menu")
	await play(true)
	game.return_to_main_menu()
	ui._show_panel(ui.main_menu_panel)
	await process_frame
	await play(false)
	main.free()
	await process_frame
	print("First battle suite: ",failures," failures")
	quit(int(failures>0))

func open_scenario() -> bool:
	for button in ui.main_menu_panel.find_children("*","Button",true,false):
		if button.text.begins_with("Play first battle"):
			check(root.get_visible_rect().encloses(button.get_global_rect()),"Scenario button fits on the title screen")
			button.pressed.emit()
			return true
	return false

func dismiss_brief(host) -> void:
	for child in host.get_children():
		if child is AcceptDialog:
			child.confirmed.emit()

func check_foley(field) -> void:
	var heard := {}
	var services = field.terrain_services
	for x in range(-850,851,25):
		for z in range(-850,851,25):
			var result: int = field.player_steps.surface(services,Vector3(x,0,z),false)
			heard[result] = true
			if heard.size()==3:
				break
		if heard.size()==3:
			break
	check(heard.size()==3,"Seeded scene supplies grass, dirt and hard-surface steps")
	var clips := []
	for kind in 3:
		for variant in 2:
			var wav: AudioStreamWAV = field.player_steps.make_clip(kind,variant)
			check(wav.get_length()>.12 and not clips.has(wav.data),"Every local foley variation is distinct")
			clips.append(wav.data)

func play(win: bool) -> void:
	if not check(open_scenario() and game.battle_host!=null,"Main menu did not open a scenario"):
		return
	var host = game.battle_host
	host.set_physics_process(false)
	var field = host.field
	field.set_physics_process(false)
	var id: String = host.key
	if not check(Scenario.applies(field.campaign) and field.map_seed==Scenario.SEED and host.visible and game.is_paused(),
			"Expected visible, paused first battle with its fixed seed"):
		return
	check(not Scenario.target(field.objectives.objectives).is_empty(),"BRAVO exists")
	check(game.game_state.formations[Scenario.RESERVE].origin==field.campaign.site,"Reserve is available")
	await process_frame
	if win:
		check_foley(field)
		await snapshot("02_brief")
	dismiss_brief(host)
	await process_frame
	var infantry: Array = field.units.filter(func(u): return u.team==0 and u.kind=="infantry" and u.deployed())
	if not check(infantry.size()>2,"Roster has available infantry"):
		return
	var squad: Array = infantry.slice(0,3)
	var lead = squad[0]
	field.hud.select_group(squad)
	field.camera_position = lead.position+Vector3(0,36,23)
	field.camera_pitch = -.98
	field.camera_yaw = 0.
	field._update_camera()
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_RIGHT
	click.pressed = true
	var goal: Vector3 = lead.position+Vector3(3,0,-13)
	goal.y = field.terrain_height_at(goal)
	click.position = field.camera.unproject_position(goal)
	field._unhandled_input(click)
	check(not squad[1].path.is_empty(),"RTS right-click assigned a path")
	var plan: Array = squad[1].path.duplicate()
	if win:
		await snapshot("03_command")
	field.direct.focused = true
	field.orders.command(KEY_V)
	check(field.orders.actor==lead and field.orders.first_person,"Selected infantry enters first person")
	game.set_paused(false)
	field.direct.handle(key(KEY_W))
	for i in 50:
		field._step_field(1./60.)
	field.direct.handle(key(KEY_W,false))
	check(field.player_steps.step_index>0,"First-person movement triggered local footsteps")
	check(squad[1].path==plan or squad[1].intent.is_finite(),"The rest of the squad kept its order")
	if win:
		await snapshot("04_first_person")
	field.orders.command(KEY_V)
	check(field.selected==squad and not field.direct.captured,"RTS selection and pointer restored")
	check(game.reinforce(id,Scenario.RESERVE),"Reserve dispatched through campaign")
	if win:
		check(game.save_game(1) and game.load_game(1),"Active scenario saves and reloads")
		host = game.battle_hosts[id]
		host.set_physics_process(false)
		field = host.field
		field.set_physics_process(false)
		game.enter_battle(id)
		check(Scenario.applies(field.campaign) and field.campaign.waves.has(Scenario.RESERVE),"Scenario rules and support survived load")
		var blue_equipment: int = int(game.game_state.formations[Scenario.LEAD].equipment.rifle_squad)
		var red_equipment: int = int(game.game_state.formations[Scenario.OPPONENT].equipment.rifle_squad)
		var red_index: int = field.campaign.blue_count
		check([-1,0,1].any(func(lane): return game.deploy_support(id,lane,Scenario.RESERVE)),"Arrived reserve entered through an available lane")
		var point := Scenario.target(field.objectives.objectives)
		var live: Array = field.units.filter(func(u): return u.team==0 and u.kind=="infantry" and u.deployed())
		live[0].position = point.position
		for i in 280:
			field.objectives.tick(1./60.,field.units)
		check(point.owner==0,"Occupied BRAVO through normal capture tick")
		var lost: Dictionary = field.campaign.counters[red_index]
		field.units[red_index].alive = false # Fixture casualty, reconciled by the live settlement.
		# Reload is paused; actively step only after the real resume command.
		game.set_paused(false)
		field.time_elapsed = Scenario.DURATION-.01
		field._step_field(1./60.)
		if not check(field.ended and field.winner_team==0,"Scenario timer settles control of BRAVO"):
			return
		game.finish_engagement(id)
		check(int(game.game_state.last_engagement.losses[1].equipment.get(lost.item,0))==int(lost.amount),"Debrief uses counted equipment losses")
		check(int(game.game_state.formations[Scenario.LEAD].equipment.rifle_squad)==blue_equipment and int(game.game_state.formations[Scenario.OPPONENT].equipment.rifle_squad)==red_equipment-int(lost.amount),"Survivors and losses carry through to campaign inventory")
	else:
		game.set_paused(false)
		check(preload("res://tests/withdrawal_steps.gd").complete(game,id),"Physical withdrawal reached the exit")
	var result: Dictionary = game.game_state.last_engagement
	if not check(result.get("id","")==id and result.get("withdrawn",false)!=win,"Battle archived with correct ending"):
		return
	check(ui.board.debrief.visible,"Foreground settlement opened the debrief")
	if win:
		await snapshot("05_debrief")
	var resources := game.game_state.formations.duplicate(true)
	game.finish_engagement(id)
	check(game.game_state.formations==resources and game.game_state.battle_history.size()==1,"Repeated settlement does not change any inventory")
	ui.board.debrief.hide()
	check(game.save_game(2) and game.load_game(2),"Resolved scenario saves and reloads")
	check(game.game_state.battle_history.size()==1 and not game.battle_hosts.has(id),"Reload restores report but not resolved field")
	ui.board.show_board()
	ui.board.show_debrief(game.game_state.battle_history[0])
	check(ui.board.debrief.visible,"Archived debrief reopens from Battle Board")
	ui.board.debrief.hide()
