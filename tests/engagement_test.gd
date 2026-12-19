extends SceneTree
var failures := 0
const ID := "formation_usa_mobile"

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game: GameManager = main.get_node("GameManager")
	game.save_system = SaveSystem.new("user://engagement_test_saves")
	game.start_new_game("usa")
	await process_frame
	await process_frame
	var hq := GameState.Command.create(game.game_state,"usa",7)
	var reserve := "formation_usa_line"
	check(GameState.Command.attach(game.game_state,"usa",[ID,reserve],hq),"attach actual forces")
	check(GameState.Command.set_reserve(game.game_state,[reserve],true),"set operational reserve")
	check(game.order_formation(reserve,Vector2(-121.1,38.6)),"deploy reserve")
	check(game.order_formation(ID,Vector2(-121.49,38.58)),"deploy")
	check(game.order_formation(ID,Vector2(-121.1,38.6)),"order")
	game.set_paused(false)
	game._process(1.0)
	var start := Time.get_ticks_usec()
	check(not game.intercept(ID),"no reserve interception")
	check(game.negotiate("gbr","war"),"declare war")
	GameState.Forces.settle(game.game_state.formations.formation_gbr_line,game.formation_location(ID),game.game_state.simulation_unix_time)
	check(game.intercept(ID),"interception")
	print("create us ",Time.get_ticks_usec()-start)
	var host = game.battle_host
	var field = host.field
	check(GameState.Command.assign(game,hq,"Support",Vector2.INF,host.key),"support assignment")
	check(GameState.Command.dispatch(game,hq)==0 and not game.reinforce(host.key,reserve),"reserve lock")
	check(GameState.Command.set_reserve(game.game_state,[reserve],false),"release")
	check(GameState.Command.dispatch(game,hq)==1 and GameState.Command.dispatch(game,hq)==0,"dispatch once")
	check(game.game_state.battles[host.key].waves.keys()==[reserve],"real reinforcement identity")
	check(field.units.size()==21 and host.visible,"roster")
	check(not game.order_formation(ID,Vector2(-121.1,38.6)),"lock")
	for i in 5:
		await physics_frame
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tools/reports/battle.png")
	var unit = field.units[0]
	var pick: Vector2 = field.camera.unproject_position(unit.position+Vector3.UP)
	check(field.get_viewport().get_visible_rect().has_point(pick),"spawn out of view")
	for button in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		for pressed in [true,false]:
			var event := InputEventMouseButton.new()
			event.button_index = button
			event.pressed = pressed
			event.position = pick if button==MOUSE_BUTTON_LEFT else field.camera.unproject_position(Vector3.ZERO)
			host.viewport_node.push_input(event,true)
	check(field.selected.has(unit) and not unit.path.is_empty(),"tactical selection and order")
	unit.take_hit(10)
	var hp: float = unit.hp
	host.focus_battle(false)
	var elapsed: float = field.time_elapsed
	var time := game.game_state.simulation_unix_time
	game._process(60.0)
	for i in 10:
		await physics_frame
	check(field.time_elapsed>elapsed and game.game_state.simulation_unix_time>=time+3600,"background clocks")
	host.focus_battle(true)
	check(host.field==field and unit.hp==hp,"rejoin")
	host.focus_battle(false)
	game.set_paused(true)
	elapsed = field.time_elapsed
	await physics_frame
	await physics_frame
	check(field.time_elapsed==elapsed,"pause")
	start = Time.get_ticks_usec()
	check(game.save_game(1),"save")
	var saved := Time.get_ticks_usec()
	check(game.load_game(1),"load")
	print("save us ",saved-start," load us ",Time.get_ticks_usec()-saved)
	field = game.battle_host.field
	check(game.game_state.formations[ID].hq==hq and game.game_state.commands[hq].objective.battle==game.battle_host.key,"command and operation restored")
	check(game.game_state.battles[game.battle_host.key].waves.has(reserve),"wave restored")
	check(is_equal_approx(field.time_elapsed,elapsed) and field.units[0].hp==hp,"restored")
	var invalid := game.game_state.to_dictionary()
	var stored = invalid.battles.values()[0].snapshot
	var original: String = stored.units[1].identity
	stored.units[1].identity = stored.units[0].identity
	check(not GameState.is_valid_state_dictionary(invalid,8),"duplicate tactical identity")
	stored.units[1].identity = original
	stored.combat_version = 2
	check(not GameState.is_valid_state_dictionary(invalid,8),"future battle format")
	stored.combat_version = 1
	check(GameState.is_valid_state_dictionary(invalid,8),"uncorrupted battle")
	invalid.battles.values()[0].snapshot.units[0].target=999
	check(not GameState.is_valid_state_dictionary(invalid,7),"corrupt target")
	check(not GameState.is_valid_state_dictionary(invalid,8),"corrupt current target")
	game.set_paused(false)
	for u in field.units:
		if u.team==0:
			u.take_hit(u.hp)
	for i in 4:
		await physics_frame
	check(game.battle_host==null and game.game_state.engagement.is_empty(),"background settlement")
	game.finish_engagement()
	var g: Dictionary = game.game_state.formations[ID]
	var remaining := GameState.Command.strength(game.game_state,[hq])
	check(g.hq==hq and not game.game_state.commands[hq].has("objective"),"retain chain and close operation")
	check(remaining.people==game.game_state.formations[reserve].personnel and remaining.equipment.get("main_battle_tank",0)==0,"HQ losses reconciled")
	check(g.personnel==0 and g.equipment.rifle_squad==0 and g.equipment.main_battle_tank==0,"losses")
	check(game.game_state.get_territory_controller("region_usa_california")=="gbr","control")
	check(game.save_game(2) and game.load_game(2),"post battle save")
	check(game.game_state.last_engagement.get("winner")==1 and game.battle_host==null,"result persistence")
	if "--autoplay" in OS.get_cmdline_user_args():
		check(game.load_game(1),"autoplay load")
		game.set_paused(false)
		start = Time.get_ticks_usec()
		var frames := 0
		while game.battle_host!=null and frames<11000:
			await physics_frame
			frames += 1
		check(game.battle_host==null,"autoplay timeout")
		print("autoplay ticks ",frames," wall ms ",(Time.get_ticks_usec()-start)/1000," report ",game.game_state.last_engagement)
	main.free()
	if failures==0:
		print("Engagement tests passed.")
	quit(1 if failures else 0)
