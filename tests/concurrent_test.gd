extends SceneTree
const A := "formation_usa_line"
const B := "formation_usa_mobile"
var failures := 0
var game: GameManager

func check(ok: bool, text: String) -> void:
	if not ok:
		failures+=1
		push_error(text)

func _initialize() -> void:
	run.call_deferred()

func stage(id: String, point: Vector2) -> void:
	check(game.order_formation(id,point),"deploy "+id)
	check(game.order_formation(id,point+Vector2(0.4,0)),"order "+id)

func exercise_waves(first: String, second: String) -> void:
	var ids := []
	var s := game.game_state
	for i in 5:
		var id := GameState.Mobilization.create(s,"platoon")
		ids.append(id)
		var key := first if i<3 else second
		var site := GameState.Forces.xy(s.battles[key].site)
		check(game.order_formation(id,site-Vector2([0.06,0.19,0.35,0,0][i],0)),"stage wave "+id)
		check(game.reinforce(key,id),"dispatch "+id)
		check(not game.reinforce(second,id),"exclusive wave")
	var arrivals := []
	for id in ids.slice(0,3):
		arrivals.append(s.formations[id].arrival)
	check(arrivals[0]<arrivals[1] and arrivals[1]<arrivals[2],"staggered ETA")
	check(game.save_game(1) and game.load_game(1),"multi transit")
	s = game.game_state
	check(s.formations[ids[1]].arrival==arrivals[1],"preserve ETA")
	s.advance_simulation(int(arrivals[0])-s.simulation_unix_time)
	check(s.formations[ids[0]].target.is_empty() and not s.formations[ids[1]].target.is_empty(),"only first arrived")
	check(not game.deploy_support(first,0,ids[1]),"early wave")
	var traveling = game.battle_hosts[first].field.hud
	traveling.refresh(1.)
	traveling.waves.select(1)
	var record: Dictionary=s.battles[first]
	var actual_eta: int=record.waves[ids[1]].arrival
	record.waves[ids[1]].arrival=s.simulation_unix_time
	traveling.refresh(1.)
	check(traveling.status.text.contains("Traveling / ETA unavailable") and not traveling.entry.visible,
		"An overdue traveling wave must not show 0m or offer entry.")
	record.waves[ids[1]].arrival=actual_eta
	game.enter_battle(second)
	check(not game.deploy_support(second,0,ids[0]),"wrong battle")
	game.enter_battle(first)
	s.advance_simulation(int(arrivals[2])-s.simulation_unix_time)
	check(game.save_game(1) and game.load_game(1),"multi arrival")
	var field = game.battle_hosts[first].field
	var hud = field.hud
	hud.refresh(1.0)
	check(hud.waves.item_count==3 and hud.entry.visible,"three selectable waves")
	hud.waves.select(2)
	hud.refresh(1.0)
	check(hud.waves.get_item_metadata(2)==ids[2],"HUD wave identity")
	var initial: int = field.units.size()
	var limit: int = field.unit_limit
	field.unit_limit = initial
	hud.refresh(1.)
	check(not hud.entry.visible and hud.status.text.contains("Field capacity reached"),"HUD advertised entry despite capacity")
	hud.land(0)
	check(field.feedback=="Field capacity reached" and hud.blocked.is_empty() and field.units.size()==initial,
		"A currently impossible request should not be represented as a failed route")
	check(not game.deploy_support(first,0,ids[2]) and field.units.size()==initial,"blocked capacity")
	field.unit_limit = limit
	hud.refresh(1.)
	check(hud.entry.visible and hud.status.text.contains("Ready"),"Available space should restore entry actions")
	var nav = field.navigation
	var grid: AStarGrid2D = nav.grids.infantry
	var anchor: Vector2i = nav.nearest_open(grid,nav.to_cell(field.blue_spawn))
	var blocked := []
	for step in 90:
		var cell := anchor+Vector2i(-13+step%9,-floori(step/9.0))
		if grid.region.has_point(cell) and not grid.is_point_solid(cell):
			grid.set_point_solid(cell)
			blocked.append(cell)
	hud.land(-1)
	hud.refresh(1.0)
	check(hud.entry.visible and field.units.size()==initial and hud.status.text.contains("Last attempt failed / West"),"blocked west")
	if DisplayServer.get_name()!="headless":
		game.enter_battle(first)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var path := "res://tools/reports/"+"waves"+str(image.get_width())
		image.save_png(path+".png")
		image.resize(800,450,Image.INTERPOLATE_LANCZOS)
		image.save_png(path+"-small.png")
	for cell in blocked:
		grid.set_point_solid(cell,false)
	hud.land(1)
	hud.refresh(1.0)
	check(not hud.entry.visible and field.units.size()==initial+1,"retry east from HUD")
	hud.land(1)
	check(field.units.size()==initial+1,"repeated HUD click")
	for i in [0,1]:
		check(game.deploy_support(first,i-1,ids[i]),"independent sector "+str(i))
		check(not game.deploy_support(first,0,ids[i]),"duplicate wave")
	check(game.save_game(1) and game.load_game(1),"multi deployment")
	s = game.game_state
	field = game.battle_hosts[first].field
	check(field.units.size()==initial+3 and s.battles[first].waves[ids[2]].sector=="East","exact restored roster")
	check(not game.deploy_support(first,0,ids[0]),"duplicate after reload")
	field.units[initial].take_hit(10000)
	check(preload("res://tests/withdrawal_steps.gd").complete(game,first) and s.battles[second].waves.size()==2,"independent queues")
	for i in ids.size():
		var g: Dictionary = s.formations[ids[i]]
		check(g.personnel==(0 if i==2 else 40) and g.equipment.rifle_squad==(0 if i==2 else 4),"wave inventory "+ids[i])
	check(game.deploy_support(second,0,ids[3]) and preload("res://tests/withdrawal_steps.gd").complete(game,second),"settle second")
	check(not s.engaged(ids[4]),"release undeployed wave")

func run() -> void:
	if DisplayServer.get_name()!="headless":
		root.borderless = true
		root.size = Vector2i(2560,1440) if "large" in OS.get_cmdline_user_args() else Vector2i(1920,1080)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	game = main.get_node("GameManager")
	game.save_system = SaveSystem.new("user://concurrent_test_saves")
	game.start_new_game("usa")
	await process_frame
	await process_frame
	check(game.order_formation(A,Vector2(-97.1,48.8)),"border deploy")
	check(game.order_formation(A,Vector2(-97.1,49.2)),"allied crossing")
	check(game.save_game(1) and game.load_game(1),"international save")
	game.start_new_game("usa")
	stage(A,Vector2(-121.49,38.58))
	stage(B,Vector2(-81.7,41.45))
	game.set_paused(false)
	game._process(1.0)
	var memory := OS.get_static_memory_usage()
	check(not game.intercept(A),"no reserve interception")
	check(game.negotiate("gbr","war"),"declare war")
	GameState.Forces.settle(game.game_state.formations.formation_gbr_line,game.formation_location(A),game.game_state.simulation_unix_time)
	check(game.intercept(A),"first encounter")
	var first: String = game.battle_host.key
	game.battle_host.focus_battle(false)
	check(not game.intercept(B),"no reserve interception")
	check(game.negotiate("fra","war"),"declare war")
	GameState.Forces.settle(game.game_state.formations.formation_fra_line,game.formation_location(B),game.game_state.simulation_unix_time)
	check(game.intercept(B),"second encounter")
	var second: String = game.battle_host.key
	check(first!=second and game.battle_hosts.size()==2,"two hosts")
	check(not game.intercept(A),"duplicate participation")
	var one = game.battle_hosts[first]
	var two = game.battle_hosts[second]
	check(one.field.campaign.site.territory_id!=two.field.campaign.site.territory_id,"separate regions")
	var malformed := game.game_state.to_dictionary()
	malformed.battles[second].participants = malformed.battles[first].participants
	check(not GameState.is_valid_state_dictionary(malformed,7),"duplicate participants")
	var start := Time.get_ticks_usec()
	for i in 20:
		game.enter_battle(first if i%2==0 else second)
	print("20 focus switches us ",Time.get_ticks_usec()-start)
	check(two.visible and not one.visible and not one.field.field_control,"exclusive focus")
	if DisplayServer.get_name()!="headless":
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var path := "res://tools/reports/"+"campaign"+str(img.get_width())
		img.save_png(path+".png")
		img.resize(720,405,Image.INTERPOLATE_LANCZOS)
		img.save_png(path+"-small.png")
	two.focus_battle(false)
	check(not one.field.is_processing() and not two.field.is_processing(),"background presentation sleeps")
	one.field.profile = true
	two.field.profile = true
	var sim_start: float = one.field.time_elapsed
	print("two fields static delta ",OS.get_static_memory_usage()-memory)
	start = Time.get_ticks_usec()
	for i in 90:
		await physics_frame
	print("90 background physics frames us ",Time.get_ticks_usec()-start)
	print("background script us ",one.field.tick_us+two.field.tick_us," sim seconds ",one.field.time_elapsed-sim_start)
	check(one.field.time_elapsed>1 and two.field.time_elapsed>1,"background progression")
	var board = main.get_node("MainUI/BattleBoard")
	board.show_board()
	await process_frame
	check(board.labels.size()==2,"dashboard")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tools/reports/board.png")
	board.hide()
	game.enter_battle(first)
	check(one.field.is_processing() and not two.field.is_processing(),"focus restoration")
	var before := game.game_state.simulation_unix_time
	var economy := JSON.stringify(game.game_state.economic_state)
	game._process(60.0)
	check(game.game_state.simulation_unix_time==before+3600 and JSON.stringify(game.game_state.economic_state)!=economy,"economy progression")
	one.field.hud.select_all(one.field.units[0])
	one.field.orders.toggle()
	check(one.field.orders.actor!=null,"take control")
	one.focus_battle(false)
	check(one.field.orders.actor==null,"release on handoff")
	game.set_paused(true)
	start = Time.get_ticks_usec()
	var structure := -1
	for i in one.field.obstacles.size():
		if one.field.obstacles[i].has("garrison"):
			structure = i
			break
	check(structure>=0 and one.field.reserve_slot(structure,0,0),"reserve live slot")
	one.field.release_slot(0)
	check(one.field.enter_building(structure,0),"campaign entry")
	var occupant = one.field.units[0]
	occupant.kit.spend()
	occupant.kit.reload_weapon()
	occupant.kit.advance(0.3)
	occupant.set_posture(1)
	occupant.scan_wait = 0.14
	occupant.retaliate_time = 2.25
	var expected = occupant.kit.snapshot()
	occupant.position = one.field.doorway_point(one.field.obstacles[structure],occupant.doorway)
	one.field._check_entry(occupant)
	var stocks: Dictionary = game.game_state.depots.usa.stock.duplicate()
	check(not one.field.purchase("Infantry","Squad") and stocks==game.game_state.depots.usa.stock,"no campaign stock bypass")
	one.field.damage_structure(structure,30)
	check(not GameState.Mobilization.reorganize(game.game_state,A,"disband"),"engagement lock")
	check(game.save_game(2),"concurrent save")
	var saved := Time.get_ticks_usec()
	check(game.load_game(2),"concurrent load")
	var loaded_unit = game.battle_hosts[first].field.units[0]
	check(is_equal_approx(loaded_unit.scan_wait,0.14) and is_equal_approx(loaded_unit.retaliate_time,2.25),"persist decision timing")
	var actual = loaded_unit.kit
	check(actual.rounds()==expected.pools.service_rifle and actual.posture==1 and actual.remaining>0 and is_equal_approx(actual.remaining,expected.remaining),"mid-reload save")
	var restored = game.battle_hosts[first].field.obstacles[structure].garrison
	check(restored.integrity==70 and restored.occupants.has(0) and game.battle_hosts[first].field.units[0].seated,"persistent slots")
	print("save us ",saved-start," reload us ",Time.get_ticks_usec()-saved)
	check(game.battle_hosts.size()==2 and game.battle_hosts[first].field.time_elapsed>1,"restore")
	var auto_start := Time.get_ticks_usec()
	if "--autoplay" in OS.get_cmdline_user_args():
		game.set_paused(false)
		var ticks := 0
		while game.battle_hosts.size()>0 and ticks<11000:
			await physics_frame
			ticks+=1
		check(game.battle_hosts.is_empty() and game.game_state.battle_history.size()==2,"two AI settlements")
		print("two AI battles ticks ",ticks," wall ms ",(Time.get_ticks_usec()-auto_start)/1000)
		check(game.load_game(2),"restore pair")
	await exercise_waves(first,second)
	check(game.load_game(2),"restore before waves")
	start = Time.get_ticks_usec()
	check(preload("res://tests/withdrawal_steps.gd").complete(game,first),"withdraw")
	print("settle us ",Time.get_ticks_usec()-start)
	check(game.game_state.occupations.has("region_usa_california"),"occupation")
	check(game.game_state.formations[A].origin.is_empty() and game.game_state.formations[A].personnel>0,"survivors")
	check(game.battle_hosts.has(second) and not preload("res://tests/withdrawal_steps.gd").complete(game,first),"independent settlement")
	check(preload("res://tests/withdrawal_steps.gd").complete(game,second) and game.game_state.battle_history.size()==2,"outcomes")
	check(GameState.Mobilization.reorganize(game.game_state,A,"disband"),"retire veteran")
	check(game.save_game(3) and game.load_game(3) and game.game_state.battle_history.size()==2,"archive")
	game.start_new_game("usa")
	stage(A,Vector2(-121.49,38.58))
	check(game.order_formation(B,Vector2(-121.55,38.58)),"deploy support")
	game.set_paused(false)
	game._process(1.0)
	check(not game.intercept(A),"no reserve interception")
	check(game.negotiate("gbr","war"),"declare war")
	GameState.Forces.settle(game.game_state.formations.formation_gbr_line,game.formation_location(A),game.game_state.simulation_unix_time)
	check(game.intercept(A),"support scenario")
	var key: String = game.battle_host.key
	game.battle_host.focus_battle(false)
	var legacy := game.game_state.to_dictionary()
	legacy.engagement=legacy.battles[key]
	legacy.engagement.erase("pending")
	legacy.active_battle_refs=["battle_campaign"]
	var migrated := GameState.new()
	check(migrated.from_dictionary(legacy,6) and migrated.battles.has("battle_campaign"),"format 6 migration")
	var hq := GameState.Command.create(game.game_state,"usa",1)
	var old_position := GameState.Forces.xy(game.game_state.formations[B].origin)
	check(GameState.Command.attach(game.game_state,"usa",[A,B],hq),"midbattle assignment")
	check(old_position==GameState.Forces.xy(game.game_state.formations[B].origin) and not game.game_state.engaged(B),"no teleport")
	check(game.reinforce(key,B) and not game.cancel_movement(B),"support locked")
	check(not game.deploy_support(key,0),"no early arrival")
	var old_save := game.game_state.to_dictionary()
	old_save.battles[key].erase("waves")
	old_save.battles[key].pending = B
	check(migrated.from_dictionary(old_save,8) and migrated.battles[key].waves.has(B),"single pending migration")
	check(game.save_game(1),"pending save")
	check(preload("res://tests/withdrawal_steps.gd").complete(game,key) and game.game_state.formations[B].target.is_empty(),"support recall")
	check(game.load_game(1),"pending load")
	game.set_paused(false)
	game._process(60.0)
	check(game.game_state.battles[key].waves.has(B) and not game.game_state.formations[B].target,"waiting for player")
	check(game.save_game(1) and game.load_game(1),"arrival reload")
	check(game.game_state.formations[B].hq==hq,"pending command link")
	if DisplayServer.get_name()!="headless":
		game.enter_battle(key)
		await process_frame
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		var label := "res://tools/reports/"+"arrival"+str(image.get_width())
		image.save_png(label+".png")
		image.resize(720,405,Image.INTERPOLATE_LANCZOS)
		image.save_png(label+"-small.png")
	check(not game.deploy_support(key,4),"invalid sector")
	check(game.deploy_support(key,0) or game.deploy_support(key,1) or game.deploy_support(key,-1),"wave arrived")
	check(not game.deploy_support(key,0),"no double entry")
	check(game.game_state.battles[key].participants.has(B),"wave arrived")
	check(game.save_game(1) and game.load_game(1),"wave reload")
	var field = game.battle_hosts[key].field
	check(field.units.size()==33 and field.units.back().team==0,"wave composition")
	var soldier = field.units[field.campaign.red_end]
	var serial: String = soldier.identity
	soldier.kit.rounds()[0] = 3
	field.triage.wound(field,soldier,4,Vector3.ZERO,"arm",false)
	soldier.medical.bleed = 0
	field.units.back().take_hit(10000)
	check(game.withdraw(key) and not field.ended,"withdrawal requires movement")
	check(game.save_game(1) and game.load_game(1),"mid-withdrawal reload")
	field = game.battle_hosts[key].field
	check(field.operation.retreat[0] and not field.operation.automatic,"retreat restored")
	field.operation.cancel(field)
	check(preload("res://tests/withdrawal_steps.gd").complete(game,key) and game.game_state.formations[B].equipment.main_battle_tank==6,"support reconciliation")
	var vets: Array = game.game_state.formations[B].veterans
	check(vets[0].id==serial and vets[0].kit.pools.service_rifle[0]<=3 and vets[0].medical.zone=="arm","veteran stocks and injuries")
	check(game.save_game(1) and game.load_game(1),"settled veterans reload")
	main.free()
	if DisplayServer.get_name()!="headless":
		for i in 4:
			await process_frame
	if failures==0:
		print("Concurrent tests passed.")
	quit(1 if failures else 0)
