extends SceneTree
var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game = main.get_node("GameManager")
	game.save_system = SaveSystem.new("user://transport_tests")
	game.start_new_game("usa")
	await process_frame
	await process_frame
	var id := GameState.Mobilization.create(game.game_state,"mechanized")
	check(game.order_formation(id,Vector2(-121.49,38.58)),"deploy")
	check(game.order_formation(id,Vector2(-121.09,38.58)),"order")
	game.set_paused(false)
	game._process(1.0)
	check(not game.intercept(id),"no reserve interception")
	check(game.negotiate("gbr","war"),"declare war")
	GameState.Forces.settle(game.game_state.formations.formation_gbr_line,game.formation_location(id),game.game_state.simulation_unix_time)
	check(game.intercept(id),"intercept")
	game.set_paused(true)
	var f = game.battle_host.field
	var u = f.units[0]
	var truck = f.units[4]
	check(truck.kit.item=="dragoon","carrier assigned")
	u.position = truck.position+Vector3.BACK*3
	u.kit.rounds()[1] -= 16
	truck.kit.facing = 0
	truck.take_hit(truck.max_hp*0.1,Vector3.BACK,false)
	truck.take_hit(truck.max_hp*0.1,Vector3.FORWARD,false)
	check(truck.kit.drive_fault and truck.kit.sight_fault,"component damage")
	var before: int = truck.cargo
	f.hud.select_all(truck)
	f.orders.command(KEY_N)
	check(not u.deployed() and u.alive and not u.visible and u.collision_layer==0,"embark")
	f.orders.command(KEY_M)
	check(truck.cargo==before-16 and u.kit.rounds()[1]==80,"supply conservation")
	truck.position.x += 12
	check(game.save_game(1),"save passenger")
	var state = game.game_state.to_dictionary()
	var key = game.battle_host.key
	var rows = state.battles[key].snapshot.units
	check(GameState.is_valid_state_dictionary(state,8),"valid manifest")
	rows[4].cargo = 99999
	check(not GameState.is_valid_state_dictionary(state,8),"overstock")
	rows[4].cargo = before-16
	rows[0].carrier = rows.size()
	check(not GameState.is_valid_state_dictionary(state,8),"enemy carrier")
	rows[0].carrier = 1
	check(not GameState.is_valid_state_dictionary(state,8),"no self boarding")
	check(game.load_game(1),"load passenger")
	f = game.battle_hosts[key].field
	u = f.units[0]
	truck = f.units[4]
	check(u.carrier==5 and u.position==truck.position and truck.cargo==before-16,"restore carrier")
	check(truck.kit.drive_fault and truck.kit.sight_fault,"persist faults")
	check(truck.kit.repair() and not truck.kit.drive_fault and truck.kit.sight_fault and not truck.kit.repair(),"one spare")
	f.Carriers.unload(f,truck)
	check(u.deployed() and u.visible and u.collision_layer==2,"exit")
	var hp: float = u.hp
	f.Carriers.board(f,truck)
	check(u.carrier==5,"remount")
	truck.take_hit(1000,Vector3.ZERO,false)
	check(u.deployed() and u.hp<hp and u.suppression==1,"emergency exit")
	check(game.save_game(2) and game.load_game(2),"persist vehicle loss")
	main.free()
	if failures==0:
		print("Transport tests passed.")
	quit(int(failures>0))
