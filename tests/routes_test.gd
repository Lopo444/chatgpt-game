extends SceneTree

const Forces = GameState.Forces
const Router = preload("res://src/world/land_routes.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _init() -> void:
	var game := GameManager.new()
	game.start_new_game("usa")
	game.save_system = SaveSystem.new("user://route_test_saves")
	var r := game.routes
	check(Router.cost(Router.ROAD)<Router.cost(0),"road cost")
	check(Router.cost(Router.RIVER)>Router.cost(Router.RIVER|Router.ROAD),"crossing cost")
	check(is_inf(Router.cost(Router.PEAK)),"summit")
	var scenarios := [
		["usa",Vector2(-87.63,41.88),Vector2(-85.67,42.96)],
		["fra",Vector2(2.35,48.85),Vector2(4.84,45.76)],
		["gbr",Vector2(-0.12,51.5),Vector2(-1.89,52.48)]]
	for sample in scenarios:
		var t := Time.get_ticks_usec()
		var route := r.plan(sample[1],sample[2],sample[0],{})
		print("route ",sample[0]," us ",Time.get_ticks_usec()-t," cells ",r.last_cells," points ",route.size())
		check(not route.is_empty(),"empty "+sample[0])
		for step in route:
			check(r.allowed(step[2],sample[0],{}),"invalid step")
			if sample[0]=="usa":
				check(not (step[0]>-87.5 and step[0]<-86.6 and step[1]>42.1 and step[1]<42.7),"Lake Michigan shortcut")
	check(r.plan(Vector2(-81.7,41.45),Vector2(-87,44),"usa",{}).is_empty(),"water")
	check(r.plan(Vector2(-121.49,38.58),Vector2(-121.5,38.5),"usa",{"region_usa_california":{"controller_country_id":"fra"}}).is_empty(),"control")
	var start := Time.get_ticks_usec()
	for kind in ["line","mobile"]:
		var id := "formation_usa_"+str(kind)
		check(game.order_formation(id,Vector2(-81.7,41.45)),"deploy")
		check(game.order_formation(id,Vector2(-80.7,41.45)),"order")
	print("two orders us ",Time.get_ticks_usec()-start)
	var state := game.game_state
	var a: Dictionary = state.formations.formation_usa_line
	var b: Dictionary = state.formations.formation_usa_mobile
	var t0 := state.simulation_unix_time
	game.set_speed_multiplier(8)
	game.set_paused(false)
	game._process(75 / 60.0)
	var now := state.simulation_unix_time
	check(now-t0==600 and Forces.position(a,now)!=Forces.position(b,now),"parallel speed")
	var stock := Forces.resources(a,now)
	check(stock.x<10000 and stock.y<10000,"consumption")
	var legacy := state.to_dictionary()
	for g in legacy.formations.values():
		for k in ["supply","readiness","rest","route"]:
			g.erase(k)
	var migrated := GameState.new()
	check(migrated.from_dictionary(legacy,4) and not migrated.formations.formation_usa_line.route.is_empty(),"v4 reroute")
	var bad := state.to_dictionary()
	bad.formations.formation_usa_line.route[0][2]=-1
	check(not GameState.is_valid_state_dictionary(bad,5),"bad times")
	start = Time.get_ticks_usec()
	check(game.save_game(1),"save")
	var saved := Time.get_ticks_usec()
	check(game.load_game(1),"load")
	print("save us ",saved-start," load us ",Time.get_ticks_usec()-saved)
	state = game.game_state
	a = state.formations.formation_usa_line
	check(stock==Forces.resources(a,now),"stock persistence")
	check(game.cancel_movement("formation_usa_line"),"halt")
	check(Forces.resources(a,now+3600).y>stock.y,"rest")
	check(game.order_formation("formation_usa_line",Vector2(-81.3,41.2)),"redirect")
	check(game.contacts().is_empty(),"friendly contact")
	# Synthetic opposing participant only, never saved.
	var other: Dictionary = a.duplicate(true)
	other.owner="fra"
	state.formations.formation_fra_line=other
	check(not game.contacts().is_empty(),"contact")
	var expected := game.contacts().size()
	var events := []
	game.contact_started.connect(func(event): events.append(event))
	game.set_paused(false)
	game._process(1.0)
	game._process(1.0)
	check(events.size()==expected,"duplicate contact")
	var copies := {}
	for i in 1000:
		copies[i] = a.duplicate(true)
	start = Time.get_ticks_usec()
	for i in 100:
		Forces.advance(copies,now+i)
	print("100 x 1000 active advances us ",Time.get_ticks_usec()-start," cached bytes ",r.cache.size()*28800)
	game.free()
	if failures==0:
		print("Routes tests passed.")
	quit(1 if failures else 0)
