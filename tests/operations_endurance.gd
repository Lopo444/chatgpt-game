extends SceneTree
## Optional long-duration campaign check, independent of rendering throughput.
## Hold fire to isolate clocks, objective ownership and the persistence boundary.
const ID := "formation_usa_mobile"
const FOE := "formation_gbr_mobile"
const HOUR := 3600 * 60

func _initialize() -> void:
	run.call_deferred()

func open_field(snapshot: Dictionary):
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	var rifle := {"item":"rifle_squad","amount":4,"kind":"infantry"}
	field.campaign = {"snapshot":snapshot,"participants":["a","b"],"waves":{},
		"blue_count":1,"counters":[rifle,rifle.duplicate()]}
	field.map_size = "small"
	field.map_seed = 486
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.field_control = false
	field.paused = false
	return field

func run() -> void:
	var field = open_field({})
	for u in field.units:
		u.stance = 0
		u.identity = str(u.tactical_id)
	field.units[0].autonomy = 0
	field.objectives.tickets = [0.,0.]
	field.damage.crater(field,Vector3.ZERO)
	var stock: int = field.units[0].kit.rounds()[0]
	for hour in 2:
		for i in HOUR:
			field._step_field(1./60.)
		var snapshot: Dictionary = JSON.parse_string(JSON.stringify(field.snapshot_field()))
		assert(not field.ended and snapshot.step==(hour+1)*HOUR)
		assert(field.ballistics.launched==0 and field.units[0].kit.rounds()[0]==stock)
		print("seconds=",field.time_elapsed," ticks=",field.field_step," ",field.objectives.summary()," save bytes=",JSON.stringify(snapshot).length())
		field.free()
		field = open_field(snapshot)
		assert(field.damage.craters.size()==1 and field.units[0].identity=="1")
	assert(absf(field.time_elapsed-7200.)<.01)
	field.free()
	print("Campaign endurance tests passed.")
	await revisit()
	quit()

func revisit() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game: GameManager = main.get_node("GameManager")
	game.save_system = SaveSystem.new("user://phase6d_return")
	game.set_process(false)
	game.start_new_game("usa")
	await process_frame
	await process_frame
	assert(game.order_formation(ID,Vector2(-121.49,38.58)))
	assert(game.negotiate("gbr","war"))
	var site := game.formation_location(ID)
	GameState.Forces.settle(game.game_state.formations[FOE],site,game.game_state.simulation_unix_time)
	assert(game.intercept(ID))
	var f = game.battle_host.field
	var key = game.battle_host.key
	var wall := -1
	for i in f.obstacles.size():
		if f.obstacles[i].has("garrison"):
			wall = i
			break
	assert(wall>=0)
	var seed_before = f.map_seed
	f.damage_structure(wall,100,false)
	f.damage.crater(f,Vector3(4,0,-3))
	var a = f.units[0]
	var identity = a.identity
	a.kit.rounds()[0] = 4
	f.triage.wound(f,a,5.,Vector3.FORWARD,"leg",false)
	# Sector deployment cells are 6 m apart. Bring the medic within reach.
	f.units[1].position = a.position.move_toward(f.units[1].position,4.)
	f.units[1].move_goal = f.units[1].position
	assert(f.triage.stabilize(f.units[1],a))
	var hp = a.hp
	for u in f.units:
		u.stance = 0
		u.autonomy = 0
		if u.team==1:
			for pool in u.kit.pools.values():
				pool.fill(0)
	# One vehicle cannot be recovered. The remainder must physically exit.
	var walker = f.units[f.campaign.blue_count]
	var entry = f.navigation.nearest_open(f.navigation.grids.infantry,f.navigation.to_cell(Vector3(12,0,-20)))
	walker.position = f.navigation.to_world(entry)
	walker.position.y = f.terrain_height_at(walker.position)
	walker.move_goal = walker.position
	var initial_z: float = walker.position.z
	var disabled = f.units.back()
	var cell = f.navigation.nearest_open(f.navigation.grids.vehicle,f.navigation.to_cell(Vector3(0,0,-12)))
	disabled.position = f.navigation.to_world(cell)
	disabled.position.y = f.terrain_height_at(disabled.position)
	disabled.move_goal = disabled.position
	disabled.kit.vehicle.crew[0] = 0
	disabled.kit.spares = 0
	f.paused = false
	for i in maxi(7200,ceili(f.battlefield_half/4.)*60):
		f._step_field(1./60.)
		if f.ended:
			break
	print("Elapsed ",f.time_elapsed," exit ",f.operation.retreat," hulls ",f.damage.hulls.size())
	assert(f.ended and f.operation.retreat[1] and not f.operation.retreat[0])
	assert(walker.exited and walker.position.z<initial_z-20.)
	assert(disabled.abandoned and f.damage.hulls.size()==1)
	for u in f.units:
		if u.team==1:
			assert(u.exited or u.abandoned)
	game.finish_engagement(key)
	assert(game.game_state.formations[FOE].equipment.main_battle_tank==6)
	assert(game.save_game(1) and game.load_game(1))
	game.game_state.advance_simulation(3600)
	GameState.Forces.settle(game.game_state.formations[FOE],site,game.game_state.simulation_unix_time)
	assert(game.intercept(ID))
	f = game.battle_host.field
	assert(f.battlefield_half==1000 and f.map_seed==seed_before and f.obstacles[wall].destroyed)
	assert(f.damage.craters.size()==1 and f.damage.hulls.size()==1)
	a = f.units[0]
	assert(a.identity==identity and is_equal_approx(a.hp,hp) and a.medical.zone=="leg")
	assert(a.kit.rounds()[0]==4 and f.units[1].medical.dressings==0)
	assert(game.save_game(1) and game.load_game(1))
	assert(game.battle_host.field.damage.hulls.size()==1)
	print("Campaign return tests passed.")
	main.free()
