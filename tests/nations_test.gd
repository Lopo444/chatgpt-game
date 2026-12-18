extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game: GameManager = main.get_node("GameManager")
	game.save_system = SaveSystem.new("user://national_policy_test")
	game.set_process(false)
	game.start_new_game("gbr")
	var t := Time.get_ticks_usec()
	var mem := OS.get_static_memory_usage()
	var seller: Dictionary = game.game_state.economic_state.usa.duplicate(true)
	var buyer: Dictionary = game.game_state.economic_state.fra.duplicate(true)
	buyer.inventories.food = 0
	var cash: int = seller.treasury+buyer.treasury
	var goods: int = seller.inventories.food
	game.policy.exchange(seller,buyer)
	assert(buyer.inventories.food>0 and seller.inventories.food+buyer.inventories.food==goods)
	assert(seller.treasury+buyer.treasury==cash)
	var initial := game.game_state.simulation_unix_time
	var line := "formation_gbr_line"
	var support := GameState.Mobilization.create(game.game_state,"platoon")
	assert(game.order_formation(support,Vector2(-0.36,51.5)))
	assert(game.order_formation(line,game.policy.hub("gbr")))
	assert(not game.policy.lift(game,line,"fra"))
	assert(game.negotiate("usa","trade"))
	assert(game.negotiate("fra","war"))
	assert(game.policy.lift(game,line,"fra"))
	assert(not game.cancel_movement(line))
	assert(game.save_game(1) and game.load_game(1))
	game.set_paused(false)
	var peak := mem
	for hour in 72:
		game._process(60.0)
		if hour==0:
			assert(game.game_state.commands.size()>=2)
			assert(game.game_state.formations.formation_fra_mobile.origin)
			assert(game.game_state.depots.fra.spent>0)
		if hour==4:
			assert(game.game_state.engaged(line))
			assert(not game.negotiate("fra","peace"))
			assert(game.save_game(2) and game.load_game(2))
			assert(game.game_state.engaged(line))
			game.set_paused(false)
			var key: String = game.game_state.active_battle_refs[0]
			var field = game.battle_hosts[key].field
			assert(not field.purchase("Infantry","Soldier"))
			var before: int = field.units.size()
			field._reinforce()
			field.spawn_campaign_counter(0)
			assert(field.units.size()==before)
			assert(game.reinforce(key,support) and not game.deploy_support(key,0))
			assert(game.game_state.formations[support].lift)
			assert(game.save_game(2) and game.load_game(2))
			game.set_paused(false)
		if hour==8:
			var key: String = game.game_state.active_battle_refs[0]
			assert(game.game_state.battles[key].waves.has(support))
			assert(game.deploy_support(key,0) or game.deploy_support(key,1) or game.deploy_support(key,-1))
			assert(not game.deploy_support(key,0))
			var field = game.battle_hosts[key].field
			field.units[0].take_hit(10000)
			assert(preload("res://tests/withdrawal_steps.gd").complete(game,key))
			assert(game.game_state.formations[line].personnel<600)
		peak = maxi(peak,OS.get_static_memory_usage())
		if hour%12==0:
			await physics_frame
	assert(game.game_state.simulation_unix_time==initial+72*3600)
	assert(game.save_game(3) and game.load_game(3))
	assert(game.negotiate("fra","peace"))
	assert(game.negotiate("usa","sanctions"))
	print("72 hours wall us ",Time.get_ticks_usec()-t," reviews ",game.policy.reviews," policy us ",game.policy.decisions_us," sampled delta ",peak-mem)
	var e: Dictionary = game.game_state.economic_state.usa
	e.treasury = 900000
	e.shortages.food = 1000
	var old_size: int = e.industries.size()
	assert(game.economy_simulation.invest_in_shortage(game.game_state,"usa","farm",4000))
	assert(game.game_state.economic_state.usa.industries.size()==old_size+1)
	assert(game.game_state.economic_state.usa.treasury==600000)
	main.free()
	print("Nation tests passed.")
	quit()
