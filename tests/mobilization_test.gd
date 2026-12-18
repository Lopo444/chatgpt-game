extends SceneTree

const M = GameState.Mobilization
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game := GameManager.new()
	root.add_child(game)
	game.set_process(false)
	game.save_system = SaveSystem.new("user://mobilization_test")
	game.start_new_game("usa")
	var s := game.game_state
	var d: Dictionary = s.depots.usa
	var e: Dictionary = s.economic_state.usa
	var legacy := s.to_dictionary()
	legacy.erase("depots")
	legacy.erase("playback")
	var migrated := GameState.new()
	check(migrated.from_dictionary(legacy,7,game.economy_simulation.get_data_definitions()) and migrated.depots.size()==3,"v7 migration")
	var deliveries := []
	game.production_delivered.connect(func(country,item,amount): deliveries.append([country,item,amount]))
	var initial: Dictionary = d.stock.duplicate()
	var mech := M.create(s,"mechanized")
	check(mech!="" and d.stock.dragoon==0 and d.stock.btr82at==0,"mechanized allocation")
	check(M.reorganize(s,mech,"disband") and d.stock==initial,"mechanized recovery")
	var start := Time.get_ticks_usec()
	for i in 100:
		var line := M.create(s,"line")
		check(M.reorganize(s,line,"split"),"split")
		var half: String = s.formations.keys().back()
		check(M.reorganize(s,line,"merge",half),"merge")
		check(M.reorganize(s,line,"disband"),"disband")
	check(initial==d.stock,"stock drift")
	print("100 restructure cycles us ",Time.get_ticks_usec()-start)
	var id := M.create(s,"mobile")
	check(id!="" and M.create(s,"mobile")=="","finite inventory")
	check(not M.reorganize(s,"formation_fra_line","disband"),"foreign")
	check(M.commission(s,"personnel").begins_with("Need"),"training prerequisite")
	M.commission(s,"recruits")
	game.set_speed_multiplier(8)
	game._process(7.4375)
	check(d.stock.recruits==0,"premature recruitment")
	start = Time.get_ticks_usec()
	check(game.save_game(1) and game.load_game(1),"save/load")
	print("Round trip us ",Time.get_ticks_usec()-start)
	s = game.game_state
	d = s.depots.usa
	e = s.economic_state.usa
	check(game.is_paused() and game.get_speed_multiplier()==8 and s.formations.has(id),"load")
	game.set_speed_multiplier(8)
	game._process(0.0625)
	check(d.stock.recruits==320,"fractional time")
	M.commission(s,"personnel")
	M.commission(s,"main_battle_tank")
	check(d.queue.size()==2 and d.stock.recruits==0,"funding")
	start = Time.get_ticks_usec()
	for i in 180:
		game._process(1.0)
	print("8x day including production us ",Time.get_ticks_usec()-start)
	check(deliveries.filter(func(event): return event[0]=="usa").size()==3,"one event per order")
	check(d.queue.is_empty() and d.stock.main_battle_tank==4 and d.stock.personnel==920,"manufacturing")
	s.formations[id].personnel -= 30
	s.formations[id].equipment.main_battle_tank -= 2
	M.reorganize(s,id,"priority")
	game._process(7.5)
	check(d.stock.personnel==890 and d.stock.main_battle_tank==2,"replacement")
	e = s.economic_state.usa
	e.treasury = 0
	var before: Dictionary = e.inventories.duplicate()
	M.commission(s,"recruits")
	check(d.queue.is_empty() and before==e.inventories,"atomic rejection")
	var bad := s.to_dictionary()
	bad.depots.usa.queue.append({"item":"recruits","work":0})
	check(not GameState.is_valid_state_dictionary(bad,8),"invalid work")
	bad = s.to_dictionary()
	bad.depots.usa.stock.personnel = -1
	check(not GameState.is_valid_state_dictionary(bad,8),"invalid inventory")
	game.start_new_game("usa")
	s = game.game_state
	d = s.depots.usa
	mech = M.create(s,"mechanized")
	var battle = preload("res://src/military/engagement.gd")
	var key: String = battle.begin(s,[mech,"formation_fra_line"],{})
	var actors := []
	for row in s.battles[key].counters:
		actors.append({"team":int(actors.size()>=s.battles[key].blue_count),"alive":row.item!="dragoon"})
	var result: Dictionary = battle.resolve(s,key,0,actors,false)
	check(result.losses[0].equipment=={"dragoon":4} and s.formations[mech].equipment.btr82at==4,"separate casualty ledgers")
	check(battle.resolve(s,key,0,actors,false).is_empty(),"settle only once")
	for item in ["dragoon","btr82at"]:
		M.commission(s,item)
		check(d.queue.size()==1,"production accepted "+item)
		for minute in 1500:
			if d.queue.is_empty():
				break
			M.minute(s,func(_country,_item,_amount): pass)
		check(d.stock[item]==4,"delivered "+item)
	game.free()
	if failures==0:
		print("Mobilization tests passed.")
	quit(1 if failures else 0)
