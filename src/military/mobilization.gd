extends RefCounted
## Only this service transfers stock between the civilian economy, depots and groups.
const Forces = preload("res://src/military/formations.gd")
static var definitions: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/mobilization.json"))

static func initial(countries: Dictionary) -> Dictionary:
	var result := {}
	for country in countries:
		result[country] = {"stock":definitions.reserve.duplicate(),"queue":[],"spent":0,"serial":1}
	return result

static func valid(data: Dictionary) -> bool:
	var depots = data.get("depots")
	if not depots is Dictionary or depots.size()!=data.countries.size():
		return false
	for country in data.countries:
		var d = depots.get(country)
		if not d is Dictionary or not d.get("stock") is Dictionary or not d.get("queue") is Array:
			return false
		if not Forces.whole(d.get("spent")) or not Forces.whole(d.get("serial")) or d.serial<1 or d.serial>1e9 or d.queue.size()>12:
			return false
		for item in definitions.reserve:
			if item in ["dragoon","btr82at"] and not d.stock.has(item):
				continue
			if not Forces.whole(d.stock.get(item)) or d.stock[item]>1e9:
				return false
		for job in d.queue:
			if not job is Dictionary or not definitions.programs.has(job.get("item")) or not Forces.whole(job.get("work")):
				return false
			if job.work<1 or job.work>definitions.programs[job.item].minutes*1000:
				return false
	return true

static func pay(e: Dictionary, depot: Dictionary, cost: int, inputs: Dictionary) -> bool:
	if e.treasury<cost:
		return false
	for item in inputs:
		if e.inventories.get(item,0)<inputs[item]:
			return false
	for item in inputs:
		e.inventories[item] -= int(inputs[item])
	e.treasury -= cost
	depot.spent += cost
	return true

static func commission(state, item: String, country := "") -> String:
	if country=="":
		country = state.selected_country_id
	var d: Dictionary = state.depots[country]
	var spec: Dictionary = definitions.programs.get(item,{})
	if spec.is_empty() or d.queue.size()>=12:
		return "Order unavailable or queue full."
	if spec.has("from") and d.stock[spec.from]<spec.batch:
		return "Need %d %s." % [spec.batch,spec.from]
	if not pay(state.economic_state[country],d,int(spec.cost),spec.inputs):
		return "Insufficient treasury or materials. Check Economy."
	if spec.has("from"):
		d.stock[spec.from] -= spec.batch
	d.queue.append({"item":item,"work":spec.minutes*1000})
	return "Funded "+spec.label

static func allocate(g: Dictionary, stock: Dictionary, limit: int) -> void:
	var spec: Dictionary = Forces.templates[g.kind]
	var count := mini(limit*10,mini(stock.personnel,spec.personnel-g.personnel))
	g.personnel += count
	stock.personnel -= count
	for item in spec.equipment:
		count = mini(limit,mini(stock[item],spec.equipment[item]-g.equipment[item]))
		g.equipment[item] += count
		stock[item] -= count

static func register(state, g: Dictionary) -> String:
	var d: Dictionary = state.depots[g.owner]
	var id := "formation_%s_%s_%d" % [g.owner,g.kind,d.serial]
	d.serial += 1
	state.formations[id] = g
	return id

static func create(state, kind: String, country := "") -> String:
	if country=="":
		country = state.selected_country_id
	var d: Dictionary = state.depots[country]
	var spec: Dictionary = Forces.templates.get(kind,{})
	if spec.is_empty() or d.stock.personnel<spec.personnel:
		return ""
	for item in spec.equipment:
		if d.stock[item]<spec.equipment[item]:
			return ""
	if not pay(state.economic_state[country],d,100,{"refined_fuel":10000}):
		return ""
	var g: Dictionary = Forces.reserves({country:true},true)["formation_%s_%s" % [country,kind]]
	d.stock.personnel -= g.personnel
	for item in g.equipment:
		d.stock[item] -= g.equipment[item]
	g.rest = state.simulation_unix_time
	g.readiness = 7000
	return register(state,g)

static func idle(state, id: String) -> bool:
	var g: Dictionary = state.formations.get(id,{})
	return not g.is_empty() and g.owner==state.selected_country_id and g.target.is_empty() and not state.engaged(id)

static func reorganize(state, id: String, action: String, other := "") -> bool:
	if not idle(state,id):
		return false
	var g: Dictionary = state.formations[id]
	if action=="priority":
		g.priority = not g.get("priority",false)
		return true
	if not g.origin.is_empty():
		return false
	match action:
		"disband":
			var stock: Dictionary = state.depots[g.owner].stock
			stock.personnel += g.personnel
			for item in g.equipment:
				stock[item] += g.equipment[item]
			state.formations.erase(id)
		"split":
			if g.personnel<2 or g.equipment.rifle_squad<2:
				return false
			var original := g.duplicate(true)
			var half := g.duplicate(true)
			half.personnel = floori(g.personnel*0.5)
			g.personnel -= half.personnel
			for item in g.equipment:
				half.equipment[item] = floori(g.equipment[item]*0.5)
				g.equipment[item] -= half.equipment[item]
			if g.has("veterans"):
				preload("res://src/military/veterans.gd").divide(g,half)
				if not g.equipment.rifle_squad or not half.equipment.rifle_squad:
					g.merge(original,true)
					return false
			half.supply = floori(g.supply*0.5)
			g.supply -= half.supply
			half.erase("callsign")
			half.priority = false
			register(state,half)
		"merge":
			if id==other or not idle(state,other):
				return false
			var b: Dictionary = state.formations[other]
			var spec: Dictionary = Forces.templates[g.kind]
			if not b.origin.is_empty() or b.kind!=g.kind or b.personnel+g.personnel>spec.personnel:
				return false
			for item in g.equipment:
				if b.equipment[item]+g.equipment[item]>spec.equipment[item]:
					return false
			if b.has("veterans"):
				g.veterans = g.get("veterans",[])+b.veterans
			g.personnel += b.personnel
			for item in g.equipment:
				g.equipment[item] += b.equipment[item]
			g.supply = mini(10000,g.supply+b.supply)
			g.readiness = mini(g.readiness,b.readiness)
			g.rest = state.simulation_unix_time
			state.formations.erase(other)
		_:
			return false
	return true

static func capacity(e: Dictionary, item: String) -> int:
	if definitions.programs[item].has("from"):
		return 1000
	var available := 0
	var labor := 0
	for plant in e.industries.values():
		labor += int(plant.workforce_required)
		if plant.type_id=="military_components_factory":
			available += floori(plant.capacity_milli*plant.efficiency_milli/1000.0)
	return floori(minf(1000,available)*minf(1.0,float(e.available_workforce)/maxi(1,labor)))

static func minute(state, delivered: Callable) -> void:
	for country in state.depots:
		var d: Dictionary = state.depots[country]
		if d.queue.is_empty():
			continue
		var job: Dictionary = d.queue[0]
		job.work -= capacity(state.economic_state[country],job.item)
		if job.work<=0:
			d.stock[job.item] += definitions.programs[job.item].batch
			d.queue.pop_front()
			delivered.call(country,job.item,int(definitions.programs[job.item].batch))
	if state.simulation_unix_time%3600==0:
		service(state)

static func service(state) -> void:
	var ids: Array = state.formations.keys()
	ids.sort()
	for priority in [true,false]:
		for id in ids:
			var g: Dictionary = state.formations[id]
			if g.get("priority",false)!=priority or state.engaged(id) or not g.target.is_empty():
				continue
			var e: Dictionary = state.economic_state[g.owner]
			var d: Dictionary = state.depots[g.owner]
			var stock := Forces.resources(g,state.simulation_unix_time)
			g.rest = state.simulation_unix_time
			g.readiness = stock.y
			if not pay(e,d,ceili(g.personnel/100.0),{}):
				g.readiness = maxi(0,stock.y-300)
				continue
			if g.origin.get("adm0",g.owner)!=g.owner:
				continue
			var limit := 6 if g.origin.get("road",g.origin.is_empty()) else 2
			var fuel := mini(10000-stock.x,limit*100)
			if fuel>0 and pay(e,d,2,{"refined_fuel":fuel,"military_components":ceili(fuel*0.1)}):
				g.supply += fuel
			if priority:
				var next := g.duplicate(true)
				var balance: Dictionary = d.stock.duplicate()
				allocate(next,balance,limit)
				if balance!=d.stock and pay(e,d,10,{"refined_fuel":100*limit}):
					d.stock = balance
					g.personnel = next.personnel
					g.equipment = next.equipment
					g.readiness = maxi(0,g.readiness-100)
