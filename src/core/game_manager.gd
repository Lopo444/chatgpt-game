class_name GameManager
extends Node

const Engagement = preload("res://src/military/engagement.gd")
signal battle_view_changed(visible: bool)
signal battle_report(message: String)
signal foreground_battle_resolved(result: Dictionary)
const FirstBattle = preload("res://src/tactical/first_battle.gd")
var battle_hosts := {}
var battle_host
signal contact_started(candidate: Dictionary)
var _contact_keys := {}
var policy = preload("res://src/military/national_policy.gd").new()

signal production_delivered(country: String, item: String, amount: int)
signal game_started
signal game_loaded(slot: int)
signal game_saved(slot: int)
signal game_error(message: String)
signal simulation_advanced
signal speed_changed(multiplier: int)
signal pause_changed(paused: bool)
signal settings_changed
signal main_menu_opened
signal country_selected(country_id: String)
signal territorial_change(change: Dictionary)
signal economy_updated(country_id: String)
signal industry_constructed(country_id: String, industry_id: String)

var game_state: GameState = GameState.new()
var world_simulation: WorldSimulation = WorldSimulation.new()
var economy_simulation: EconomySimulation = EconomySimulation.new()
var simulation_clock: SimulationClock = SimulationClock.new()
var save_system: SaveSystem = SaveSystem.new()
var game_active: bool = false
var construction_request_counter: int = 0


func _init() -> void:
	world_simulation.territorial_change.connect(_on_world_territorial_change)
	world_simulation.country_selected.connect(_on_world_country_selected)
	economy_simulation.economy_updated.connect(_on_economy_updated)
	economy_simulation.industry_constructed.connect(_on_industry_constructed)
	economy_simulation.economy_error.connect(_on_economy_error)
	world_simulation.initialize_new_game(game_state, "usa")
	if not economy_simulation.initialize_new_game(
		game_state,
		world_simulation
	):
		game_error.emit("Could not initialize economic state.")


func start_new_game(country_id: String = "", preferred_speed := 1) -> void:
	var selected_country_id: String = country_id
	if selected_country_id.is_empty():
		selected_country_id = game_state.get_selected_country_id()
	if selected_country_id.is_empty():
		selected_country_id = world_simulation.get_default_country_id()

	var new_state: GameState = GameState.new()
	if not world_simulation.initialize_new_game(
		new_state,
		selected_country_id
	):
		game_error.emit("Could not initialize a new game.")
		return

	if not economy_simulation.initialize_new_game(
		new_state,
		world_simulation
	):
		game_error.emit("Could not initialize economic state.")
		return

	_close_field()
	game_state = new_state
	routes.treaties = game_state.treaties
	simulation_clock.reset()
	if preferred_speed in SimulationClock.SPEED_MULTIPLIERS:
		simulation_clock.speed_multiplier = preferred_speed
	game_active = true
	_contact_keys.clear()
	game_started.emit()


# Starts a fresh normal campaign session; no existing slot is read or written.
func start_first_battle() -> bool:
	start_new_game("usa")
	if not game_active or not order_formation(FirstBattle.LEAD,FirstBattle.LOCATION):
		return false
	var site: Dictionary = game_state.formations[FirstBattle.LEAD].origin
	if site.is_empty() or not negotiate("gbr","war"):
		return false
	for id in [FirstBattle.OPPONENT,FirstBattle.RESERVE]:
		GameState.Forces.settle(game_state.formations[id],site,game_state.simulation_unix_time)
	var key := Engagement.begin(game_state,[FirstBattle.LEAD,FirstBattle.OPPONENT],site)
	var record: Dictionary = game_state.battles[key]
	record["scenario"] = FirstBattle.ID
	_open_field(key)
	enter_battle(key)
	set_paused(true)
	battle_hosts[key].show_brief()
	return true


func load_game(slot: int) -> bool:
	var result: Dictionary = save_system.load_game(
		slot,
		economy_simulation.get_data_definitions()
	)
	if not result.get("ok", false):
		game_error.emit(String(result.get("error", "Could not load the game.")))
		return false

	var loaded_state: GameState = result["state"] as GameState
	if not economy_simulation.is_valid_runtime_state(loaded_state):
		game_error.emit("Loaded economic state is invalid.")
		return false

	_close_field()
	game_state = loaded_state
	routes.treaties = game_state.treaties
	simulation_clock.reset()
	simulation_clock.speed_multiplier = int(game_state.playback.speed)
	simulation_clock.pending_minutes = game_state.playback.pending
	game_active = true
	_contact_keys.clear()
	for key in game_state.active_battle_refs:
		_open_field(key)
	game_loaded.emit(slot)
	return true


func save_game(slot: int) -> bool:
	if not game_active:
		game_error.emit("A game must be active before it can be saved.")
		return false

	game_state.playback = {"speed":simulation_clock.speed_multiplier,"pending":simulation_clock.pending_minutes}
	for key in battle_hosts.keys():
		var field = battle_hosts[key].field
		if field.ended:
			finish_engagement(key)
		else:
			game_state.battles[key].snapshot = field.snapshot_field()
	var result: Dictionary = save_system.save_game(slot, game_state)
	if not result.get("ok", false):
		game_error.emit(String(result.get("error", "Could not save the game.")))
		return false

	game_saved.emit(slot)
	return true


func get_save_slot_info(slot: int) -> Dictionary:
	return save_system.get_slot_info(
		slot,
		economy_simulation.get_data_definitions()
	)


func get_available_countries() -> Array[Dictionary]:
	return world_simulation.get_available_country_definitions()


func get_world_simulation() -> WorldSimulation:
	return world_simulation


func get_economy_simulation() -> EconomySimulation:
	return economy_simulation


func get_economy_summary(country_id: String = "") -> Dictionary:
	var selected_country_id: String = country_id
	if selected_country_id.is_empty():
		selected_country_id = game_state.get_selected_country_id()
	return economy_simulation.get_economy_summary(
		game_state,
		selected_country_id
	)


func get_available_industry_types() -> Array[Dictionary]:
	return economy_simulation.get_available_industry_types()


func get_economic_good_definition(good_id: String) -> Dictionary:
	return economy_simulation.get_good_definition(good_id)


func construct_industry(
	industry_type_id: String,
	ownership: String = "government",
	region_id: String = ""
) -> bool:
	construction_request_counter += 1
	var request_id: String = "construction_%d_%d" % [
		Time.get_ticks_usec(),
		construction_request_counter,
	]
	return economy_simulation.construct_industry(
		game_state,
		game_state.get_selected_country_id(),
		industry_type_id,
		ownership,
		request_id,
		region_id
	)


func select_country(country_id: String) -> bool:
	return world_simulation.select_country(game_state, country_id)


func get_selected_country_id() -> String:
	return game_state.get_selected_country_id()


func get_selected_country_definition() -> Dictionary:
	return world_simulation.get_country_definition(
		game_state.get_selected_country_id()
	)


func get_territory_owner(territory_id: String) -> String:
	return world_simulation.get_territory_owner(game_state, territory_id)


func get_territory_controller(territory_id: String) -> String:
	return world_simulation.get_territory_controller(game_state, territory_id)


func get_territories_controlled_by(country_id: String) -> Array[String]:
	return world_simulation.get_territories_controlled_by(
		game_state,
		country_id
	)


func change_territory_owner(
	territory_id: String,
	country_id: String
) -> bool:
	return world_simulation.change_political_owner(
		game_state,
		territory_id,
		country_id
	)


func change_territory_controller(
	territory_id: String,
	country_id: String
) -> bool:
	return world_simulation.change_military_controller(
		game_state,
		territory_id,
		country_id
	)


func set_speed_multiplier(multiplier: int) -> bool:
	if not simulation_clock.set_speed_multiplier(multiplier):
		return false
	speed_changed.emit(multiplier)
	pause_changed.emit(simulation_clock.is_paused())
	return true


func set_paused(paused: bool) -> void:
	simulation_clock.set_paused(paused)
	pause_changed.emit(paused)


func toggle_pause() -> void:
	simulation_clock.toggle_pause()
	pause_changed.emit(simulation_clock.is_paused())


func is_paused() -> bool:
	return simulation_clock.is_paused()


func get_speed_multiplier() -> int:
	return simulation_clock.get_speed_multiplier()


func get_simulation_datetime() -> Dictionary:
	return game_state.get_simulation_datetime()


func get_simulation_unix_time() -> int:
	return game_state.get_simulation_unix_time()


func get_game_state() -> GameState:
	return game_state


func get_simulation_clock() -> SimulationClock:
	return simulation_clock


func is_game_active() -> bool:
	return game_active


func return_to_main_menu() -> void:
	_close_field()
	game_active = false
	simulation_clock.set_paused(true)
	main_menu_opened.emit()


func set_setting(key: String, value: Variant) -> void:
	game_state.set_setting(key, value)
	settings_changed.emit()


func get_setting(key: String, default_value: Variant = null) -> Variant:
	return game_state.get_setting(key, default_value)


func exit_game() -> void:
	get_tree().quit()


func _process(delta: float) -> void:
	if not game_active:
		return

	var step_count: int = simulation_clock.advance(delta)
	if step_count == 0:
		return

	var seconds_per_step: int = simulation_clock.get_fixed_step_seconds()
	for minute in step_count:
		game_state.advance_simulation(seconds_per_step)
		if not economy_simulation.advance_clock(game_state, seconds_per_step):
			game_error.emit("Economic simulation update failed.")
		GameState.Mobilization.minute(game_state,production_delivered.emit)
		if game_state.simulation_unix_time%3600==0:
			policy.review(self)
		_update_contacts()
	simulation_advanced.emit()

func _update_contacts() -> void:
	var active := {}
	for candidate in contacts():
		var key := "|".join(candidate.participants)
		active[key] = true
		if not _contact_keys.has(key):
			contact_started.emit(candidate)
			var pair: Array = candidate.participants
			var a: Dictionary = game_state.formations[pair[0]]
			var b: Dictionary = game_state.formations[pair[1]]
			if game_state.treaties.get(routes.pair_key(a.owner,b.owner))=="war" and game_state.selected_country_id in [a.owner,b.owner]:
				intercept(pair[0] if a.owner==game_state.selected_country_id else pair[1],false,pair[1] if a.owner==game_state.selected_country_id else pair[0])
	_contact_keys = active


func _on_world_territorial_change(change: Dictionary) -> void:
	# A changed controller can revoke access before arrival.
	var access := movement_control()
	for id in game_state.formations:
		var group: Dictionary = game_state.formations[id]
		for step in group.route:
			if group.departure+step[2]<=game_state.simulation_unix_time:
				continue
			var value := routes.sample(routes.cell(Vector2(step[0],step[1])))
			if not routes.allowed(value,group.owner,access):
				_halt(id,false)
				break
	territorial_change.emit(change)


func _on_world_country_selected(country_id: String) -> void:
	country_selected.emit(country_id)


func _on_economy_updated(country_id: String) -> void:
	economy_updated.emit(country_id)


func _on_industry_constructed(
	country_id: String,
	industry_id: String
) -> void:
	industry_constructed.emit(country_id, industry_id)


func _on_economy_error(message: String) -> void:
	game_error.emit(message)

var routes := preload("res://src/world/land_routes.gd").new()

func cancel_movement(id: String) -> bool:
	return not game_state.engaged(id) and _halt(id,true)

func _halt(id: String, player: bool) -> bool:
	var g: Dictionary = game_state.formations.get(id,{})
	if not game_active or g.is_empty() or (player and g.owner!=game_state.selected_country_id) or g.target.is_empty():
		return false
	var point := formation_location(id)
	if g.get("lift",false) or not routes.access(g.owner,point.get("adm0","")):
		return false
	point.road = bool(routes.sample(routes.cell(GameState.Forces.xy(point))) & routes.ROAD)
	GameState.Forces.settle(g,point,game_state.simulation_unix_time)
	for record in game_state.battles.values():
		record.waves.erase(id)
	return true

func order_formation(id: String, point: Vector2) -> bool:
	if not game_active or not game_state.formations.has(id):
		return false
	var group: Dictionary = game_state.formations[id]
	if game_state.engaged(id) or group.personnel<=0:
		return false
	if group.owner != game_state.selected_country_id:
		return false
	var area := world_simulation.subdivision_at(point)
	if area.is_empty() or not routes.access(group.owner,area.adm0):
		return false
	return game_state.Forces.order(group,area,game_state.simulation_unix_time,routes,movement_control())

func movement_control() -> Dictionary:
	var access := game_state.territorial_control.duplicate()
	for territory in game_state.occupations:
		if not access.has(territory):
			access[territory] = {"controller_country_id":game_state.occupations[territory]}
	return access

# Query the current location, never the order destination. Transit across
# unmapped water returns no land engagement site.
func formation_location(id: String) -> Dictionary:
	var group: Dictionary = game_state.formations.get(id,{})
	if group.is_empty() or group.origin.is_empty():
		return {}
	var point := GameState.Forces.position(group, game_state.simulation_unix_time)
	return world_simulation.subdivision_at(point)

# Proximity candidates only. Diplomacy determines hostility in a later layer.
func contacts() -> Array:
	var result := []
	var active := []
	for id in game_state.formations:
		var g: Dictionary = game_state.formations[id]
		if g.origin.is_empty() or g.get("lift",false):
			continue
		var p := GameState.Forces.position(g,game_state.simulation_unix_time)
		for other in active:
			if routes.relation(g.owner,other.owner)=="hostile" and GeographicProjection.distance_km(p,other.point)<=12.0:
				result.append({"participants":[other.id,id],"location":world_simulation.subdivision_at(p)})
		active.append({"id":id,"owner":g.owner,"point":p})
	return result

func _open_field(key: String) -> void:
	var host = preload("res://src/tactical/campaign_field.gd").new()
	host.key = key
	battle_hosts[key] = host
	battle_host = host
	add_child(host)
	host.open(self,game_state.battles[key])
	game_state.battles[key].snapshot = host.field.snapshot_field()

func enter_battle(key: String) -> void:
	if not battle_hosts.has(key):
		return
	if game_state.formations[game_state.battles[key].participants[0]].owner!=game_state.selected_country_id:
		battle_report.emit("Only the initiating command can control this battle.")
		return
	var destination = battle_hosts[key]
	# A repeat activation is not a map transition or a direct-control exit.
	if battle_host==destination and destination.visible:
		return
	for host in battle_hosts.values():
		if host!=destination and host.visible:
			host.focus_battle(false)
	battle_host = destination
	battle_host.focus_battle(true)

func _close_field(key := "") -> void:
	for id in battle_hosts.keys():
		if key!="" and id!=key:
			continue
		var host = battle_hosts[id]
		host.hide()
		host.process_mode = Node.PROCESS_MODE_DISABLED
		host.queue_free()
		battle_hosts.erase(id)
		if host==battle_host:
			battle_host = null
	if battle_host==null and not battle_hosts.is_empty():
		battle_host = battle_hosts.values()[0]
	battle_view_changed.emit(battle_host!=null and battle_host.visible)

func reinforce(key: String, id: String) -> bool:
	var record: Dictionary = game_state.battles.get(key,{})
	var g: Dictionary = game_state.formations.get(id,{})
	if record.is_empty() or g.is_empty() or g.origin.is_empty() or game_state.engaged(id) or g.personnel<=0:
		return false
	if GameState.Command.reserved(game_state,id) or not battle_hosts.has(key) or battle_hosts[key].field.ended or battle_hosts[key].field.operation.retreat[0]:
		return false
	if Engagement.roster(g).is_empty() or g.owner!=game_state.formations[record.participants[0]].owner:
		return false
	if g.owner!=game_state.selected_country_id or not g.target.is_empty():
		return false
	var destination := GameState.Forces.xy(record.site)
	var foreign_hub: bool = record.site.adm0!=g.owner and policy.policy.hubs.has(record.site.adm0) and destination.is_equal_approx(policy.hub(record.site.adm0)+Vector2(0.06,0))
	if foreign_hub and g.origin.adm0==g.owner:
		if not policy.lift(self,id,record.site.adm0):
			return false
	elif GeographicProjection.distance_km(GameState.Forces.xy(g.origin),destination)>=0.01:
		if not order_formation(id,destination):
			return false
	record.waves[id] = {"arrival":game_state.simulation_unix_time if g.target.is_empty() else g.arrival,"sector":""}
	return true

func deploy_support(key: String, lane: int, id := "") -> bool:
	var record: Dictionary = game_state.battles.get(key,{})
	if record.is_empty() or not battle_hosts.has(key):
		return false
	# Legacy commands are unambiguous only for a single-wave battle.
	if id=="" and record.waves.size()==1:
		id = record.waves.keys()[0]
	if not record.waves.has(id) or id in record.participants:
		return false
	var g: Dictionary = game_state.formations[id]
	var field = battle_hosts[key].field
	if field.ended or field.operation.retreat[0] or g.owner!=game_state.selected_country_id or not g.target.is_empty() or g.origin.is_empty():
		return false
	if GameState.Forces.xy(g.origin).distance_to(GameState.Forces.xy(record.site))>0.001 or not routes.access(g.owner,record.site.adm0):
		return false
	var counters := Engagement.roster(g)
	# The route grid does not include every native static collider. Reuse
	# Quick Battle's body-clear entry check before changing any ledger state.
	var slots := preload("res://src/tactical/entry_zone.gd").positions(field,counters,lane,0,false,true)
	if counters.is_empty() or slots.size()!=counters.size():
		return false
	record.waves[id].sector = ["West","Mid","East"][lane+1]
	record.participants.append(id)
	if not record.has("red_end"):
		record.red_end = record.counters.size()
	for i in counters.size():
		record.counters.append(counters[i])
		field.spawn_campaign_counter(record.counters.size()-1,slots[i])
	record.snapshot = field.snapshot_field()
	return true

func withdraw(key: String) -> bool:
	if not battle_hosts.has(key):
		return false
	var field = battle_hosts[key].field
	if field.ended or game_state.formations[game_state.battles[key].participants[0]].owner!=game_state.selected_country_id:
		return false
	return field.operation.request(field,0)

func intercept_order(id: String) -> String:
	if intercept(id):
		return "Engagement confirmed"
	var group: Dictionary = game_state.formations.get(id,{})
	if group.is_empty() or group.origin.is_empty() or game_state.engaged(id) or group.owner!=game_state.selected_country_id:
		return "Select an available deployed formation."
	var target := nearest_wartime_target(group)
	if target=="":
		return "No declared enemy detected within 150 km. Check Diplomacy."
	if pursue(id,target):
		return "Closing on "+GameState.Command.title(game_state,target)+" at its last known position."
	return "No valid route. Check access, current orders and supply."

func nearest_wartime_target(group: Dictionary) -> String:
	var best := 150.0
	var target := ""
	var p := GameState.Forces.position(group,game_state.simulation_unix_time)
	for key in game_state.formations:
		var enemy: Dictionary = game_state.formations[key]
		if enemy.origin.is_empty() or enemy.personnel<=0 or enemy.get("lift",false) or game_state.engaged(key):
			continue
		if game_state.treaties.get(routes.pair_key(group.owner,enemy.owner))!="war":
			continue
		var km := GeographicProjection.distance_km(p,GameState.Forces.position(enemy,game_state.simulation_unix_time))
		if km<=best:
			best = km
			target = key
	return target

func pursue(id: String, enemy_id: String) -> bool:
	var g: Dictionary = game_state.formations.get(id,{})
	var enemy: Dictionary = game_state.formations.get(enemy_id,{})
	if g.is_empty() or enemy.is_empty() or g.origin.is_empty() or enemy.origin.is_empty() or enemy.get("lift",false):
		return false
	if game_state.engaged(enemy_id) or enemy.personnel<=0 or routes.relation(g.owner,enemy.owner)!="hostile":
		return false
	var point := GameState.Forces.position(enemy,game_state.simulation_unix_time)
	var here := GameState.Forces.position(g,game_state.simulation_unix_time)
	var distance := GeographicProjection.distance_km(here,point)
	if distance<=12:
		return intercept(id,true,enemy_id)
	if distance>150 or game_state.treaties.get(routes.pair_key(g.owner,enemy.owner))!="war":
		return false
	return order_formation(id,point)

func intercept(id: String, manual := true, expected := "") -> bool:
	if not game_active or game_state.engaged(id):
		return false
	var group: Dictionary = game_state.formations.get(id,{})
	if group.is_empty() or group.owner!=game_state.selected_country_id or group.personnel<=0 or Engagement.roster(group).is_empty():
		return false
	# Prefer an actual contact when the player explicitly chooses to engage.
	for candidate in contacts():
		if id not in candidate.participants:
			continue
		var other_id: String = candidate.participants[1] if candidate.participants[0]==id else candidate.participants[0]
		if (expected!="" and expected!=other_id) or game_state.engaged(other_id):
			continue
		var enemy: Dictionary = game_state.formations[other_id]
		var site := formation_location(id)
		var other_site := formation_location(other_id)
		if routes.relation(group.owner,enemy.owner)!="hostile" or not routes.access(group.owner,site.get("adm0","")) or not routes.access(enemy.owner,other_site.get("adm0","")) or enemy.personnel<=0 or Engagement.roster(enemy).is_empty() or site.is_empty() or other_site.is_empty():
			continue
		if not group.target.is_empty() and not _halt(id,false):
			continue
		if not enemy.target.is_empty() and not _halt(other_id,false):
			continue
		var key := Engagement.begin(game_state,[id,other_id],group.origin)
		_open_field(key)
		if manual:
			enter_battle(key)
		return true
	return false

func negotiate(other: String, pact: String) -> bool:
	var country := game_state.selected_country_id
	if other==country or not game_state.countries.has(other) or pact not in ["war","peace","trade","access","allied","sanctions"]:
		return false
	var pair := routes.pair_key(country,other)
	if routes.treaties.get(pair)=="war" and pact not in ["war","peace"]:
		return false
	# Repatriate only once combat is settled. Never invalidate an in-flight save.
	if pact not in ["war","allied","access"]:
		for id in game_state.formations:
			var g: Dictionary = game_state.formations[id]
			if g.owner not in [country,other]:
				continue
			if not g.target.is_empty() or (g.origin.get("adm0",g.owner) in [country,other] and g.origin.get("adm0",g.owner)!=g.owner and game_state.engaged(id)):
				return false
		for b in game_state.battles.values():
			if routes.pair_key(game_state.formations[b.participants[0]].owner,game_state.formations[b.participants[1]].owner)==pair:
				return false
		for g in game_state.formations.values():
			if g.owner in [country,other] and g.origin.get("adm0",g.owner)!=g.owner and g.origin.adm0 in [country,other]:
				g.origin = {}
	routes.treaties[pair] = pact
	return true

func finish_engagement(key := "", withdrawn := false) -> void:
	if key=="" and battle_host!=null:
		key = battle_host.key
	if not battle_hosts.has(key) or not battle_hosts[key].field.ended:
		return
	var foreground: bool = battle_hosts[key].visible
	var field = battle_hosts[key].field
	var record: Dictionary = game_state.battles[key]
	for id in record.waves.keys():
		if id not in record.participants:
			_halt(id,false)
	record.terrain_changes = field.damage.snapshot(field)
	withdrawn = withdrawn or field.operation.retreat[0]
	var result := Engagement.resolve(game_state,key,field.winner_team,field.units,withdrawn,field.operation.retreat[1])
	_close_field(key)
	if result.is_empty():
		return
	var winner := int(result.winner)
	var site: Dictionary = result.site
	var outcome := "Draw"
	if winner>=0:
		var country: String = game_state.formations[result.participants[winner]].owner
		outcome = country.to_upper()+" victory"
		if country==site.adm0:
			game_state.occupations.erase(site.territory_id)
		else:
			game_state.occupations[site.territory_id]=country
		if game_state.territorial_control.has(site.territory_id):
			world_simulation.change_military_controller(game_state,site.territory_id,country)
		else:
			_on_world_territorial_change({"territory_id":site.territory_id,"new_value":country,"change_type":"military_controller"})
	battle_report.emit("%s | %s | Personnel lost %d / %d" % [site.name,outcome,result.losses[0].personnel,result.losses[1].personnel])
	if foreground and FirstBattle.applies(record):
		set_paused(true)
		foreground_battle_resolved.emit(result.duplicate(true))
