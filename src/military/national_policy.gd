extends RefCounted
const M = GameState.Mobilization
const HQ = GameState.Command
const F = GameState.Forces
static var policy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/national_policy.json"))
var decisions_us := 0
var reviews := 0

static func hub(country: String) -> Vector2:
	var pair: Array = policy.hubs[country]
	return Vector2(pair[0],pair[1])

static func lift_step(start: Vector2, end: Vector2) -> Array:
	var km := GeographicProjection.distance_km(start,end)
	return [end.x,end.y,ceili(policy.assembly_minutes*60+km*3600/policy.lift_speed_kmh),ceili(km*0.35+200)]

static func lift(game, id: String, country: String) -> bool:
	var s: GameState = game.game_state
	var g: Dictionary = s.formations.get(id,{})
	if g.is_empty() or s.engaged(id) or g.origin.is_empty() or not g.target.is_empty() or g.personnel<=0 or g.kind not in ["line","platoon"]:
		return false
	if country==g.owner or not policy.hubs.has(country) or not game.routes.access(g.owner,country) or g.origin.adm0!=g.owner:
		return false
	if GeographicProjection.distance_km(F.xy(g.origin),hub(g.owner))>25:
		return false
	var destination := hub(country)+Vector2(0.06,0)
	var site: Dictionary = game.world_simulation.subdivision_at(destination)
	if site.get("adm0")!=country:
		return false
	var step := lift_step(F.xy(g.origin),destination)
	var stock := F.resources(g,s.simulation_unix_time)
	if stock.x<step[3] or stock.y<ceili(step[3]*0.65) or not M.pay(s.economic_state[g.owner],s.depots[g.owner],100,{"refined_fuel":step[3]*4}):
		return false
	g.target = site
	g.lift = true
	g.route = [step]
	g.departure = s.simulation_unix_time
	g.arrival = g.departure+step[2]
	g.readiness = stock.y
	return true

func review(game) -> void:
	var start := Time.get_ticks_usec()
	var s: GameState = game.game_state
	for country in s.countries:
		if country==s.selected_country_id or not policy.hubs.has(country):
			continue
		reviews += 1
		var d: Dictionary = s.depots[country]
		if s.simulation_unix_time%86400==0:
			for plant in policy.investment_order:
				if game.economy_simulation.invest_in_shortage(s,country,plant,policy.cash_floor):
					break
		var e: Dictionary = s.economic_state[country]
		var enemy := ""
		for other in s.countries:
			if s.treaties.get(game.routes.pair_key(country,other))=="war":
				enemy = other
				break
		var units := []
		for id in s.formations:
			if s.formations[id].owner==country:
				units.append(id)
		if e.treasury>policy.cash_floor and d.queue.is_empty():
			if d.stock.recruits>=M.definitions.programs.personnel.batch:
				M.commission(s,"personnel",country)
			elif d.stock.personnel<policy.training_floor or (enemy!="" and d.stock.personnel<1300):
				M.commission(s,"recruits",country)
			elif d.stock.rifle_squad<policy.kit_floor or (enemy!="" and d.stock.rifle_squad<100):
				M.commission(s,"rifle_squad",country)
			elif units.size()<3:
				var raised := M.create(s,"platoon",country)
				if raised!="":
					units.append(raised)
		var parent := ""
		for key in s.commands:
			if s.commands[key].owner==country and s.commands[key].level==1:
				parent = key
				break
		if parent=="":
			parent = HQ.create(s,country,1)
		for id in units:
			var g: Dictionary = s.formations[id]
			if g.get("hq","")=="":
				HQ.attach(s,country,[id],parent)
			if s.engaged(id) or g.target or g.personnel<=0 or HQ.reserved(s,id) or HQ.authority(s,id)!="":
				continue
			g.priority = true
			if g.origin.is_empty():
				var point: Dictionary = game.world_simulation.subdivision_at(hub(country))
				F.order(g,point,s.simulation_unix_time,game.routes,game.movement_control())
			if enemy!="" and not g.origin.is_empty() and g.origin.adm0==country:
				var threat := nearest_incursion(s,country,enemy,F.xy(g.origin))
				if threat!=Vector2.INF and g.readiness>=4000:
					if GeographicProjection.distance_km(F.xy(g.origin),threat)>12:
						F.order(g,game.world_simulation.subdivision_at(threat),s.simulation_unix_time,game.routes,game.movement_control())
					continue
			if enemy!="" and g.kind=="line" and g.readiness>=7000 and e.treasury>policy.cash_floor:
				lift(game,id,enemy)
	for pair in s.treaties:
		if s.treaties[pair]=="trade":
			var ids: PackedStringArray = pair.split("|")
			exchange(s.economic_state[ids[0]],s.economic_state[ids[1]])
	decisions_us += Time.get_ticks_usec()-start

static func nearest_incursion(s: GameState, country: String, enemy: String, point: Vector2) -> Vector2:
	var best := Vector2.INF
	var distance := 300.0
	for id in s.formations:
		var g: Dictionary = s.formations[id]
		if g.owner!=enemy or g.origin.get("adm0")!=country or g.get("lift",false) or g.personnel<=0 or s.engaged(id):
			continue
		var candidate := F.position(g,s.simulation_unix_time)
		var km := GeographicProjection.distance_km(point,candidate)
		if km<distance:
			best = candidate
			distance = km
	return best

static func exchange(a: Dictionary,b: Dictionary) -> void:
	for good in ["food","steel","refined_fuel"]:
		var seller := a if a.inventories[good]>b.inventories[good] else b
		var buyer := b if seller==a else a
		var amount := mini(policy.trade_batch_milli,mini(floori((seller.inventories[good]-buyer.inventories[good])*0.25),buyer.storage_limits[good]-buyer.inventories[good]))
		if amount<=0:
			continue
		var cost := maxi(1,ceili(float(seller.markets[good].current_price_milli)*amount/1000000.0))
		if buyer.treasury<cost:
			continue
		seller.inventories[good] -= amount
		buyer.inventories[good] += amount
		seller.treasury += cost
		buyer.treasury -= cost
		return
