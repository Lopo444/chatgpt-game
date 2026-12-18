extends RefCounted
## Pure strategic records. Positions between endpoints derive from the campaign clock.
const Router = preload("res://src/world/land_routes.gd")
static var templates: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/formation_templates.json"))

static func reserves(countries: Dictionary, include_optional := false) -> Dictionary:
	var result := {}
	for owner in countries:
		for kind in templates:
			if not include_optional and not templates[kind].get("initial",true):
				continue
			var spec: Dictionary = templates[kind]
			result["formation_%s_%s" % [owner,kind]] = {
				"owner":owner, "kind":kind, "personnel":int(spec.personnel),
				"equipment":spec.equipment.duplicate(), "origin":{}, "target":{},
				"departure":0, "arrival":0, "route":[], "supply":10000, "readiness":10000, "rest":0}
	return result

static func xy(point: Dictionary) -> Vector2:
	return Vector2(point.longitude,point.latitude)

static func position(group: Dictionary, now: int) -> Vector2:
	if group.origin.is_empty():
		return Vector2.INF
	var a := xy(group.origin)
	var elapsed := now-int(group.departure)
	if group.target.is_empty() or elapsed<=0:
		return a
	var previous := 0
	for step in group.route:
		var p := Vector2(step[0],step[1])
		if elapsed<=step[2]:
			var ratio := float(elapsed-previous)/float(step[2]-previous)
			var lon := a.x+wrapf(p.x-a.x,-180,180)*ratio
			return Vector2(wrapf(lon,-180,180),lerpf(a.y,p.y,ratio))
		a = p
		previous = int(step[2])
	return xy(group.target)

static func resources(g: Dictionary, now: int) -> Vector2i:
	var stock := Vector2i(g.supply,g.readiness)
	if g.target.is_empty():
		var minutes := maxi(0,floori((now-g.rest)/60.0))
		return Vector2i(stock.x,mini(10000,stock.y+3*minutes))
	var elapsed := now-int(g.departure)
	var previous := 0
	var used := 0
	for step in g.route:
		if elapsed<=step[2]:
			used += ceili((step[3]-used)*float(elapsed-previous)/(step[2]-previous))
			break
		previous = int(step[2])
		used = int(step[3])
	return stock-Vector2i(used,ceili(used*0.65))

static func settle(g: Dictionary, point: Dictionary, now: int) -> void:
	var stock := resources(g,now)
	g.supply = stock.x
	g.readiness = stock.y
	g.rest = now
	g.erase("lift")
	g.origin = point.duplicate()
	g.target = {}
	g.route = []
	g.departure = 0
	g.arrival = 0

static func order(g: Dictionary, destination: Dictionary, now: int, router: RefCounted, control: Dictionary) -> bool:
	if not router.access(g.owner,destination.get("adm0","")) or (g.origin.is_empty() and destination.adm0!=g.owner):
		return false
	var end := xy(destination)
	var cell_value: int = router.sample(Router.cell(end))
	if not router.allowed(cell_value,g.owner,control):
		return false
	destination.road = bool(cell_value & Router.ROAD)
	if g.origin.is_empty():
		settle(g,destination,now)
		return true
	if not g.target.is_empty():
		return false
	var a := xy(g.origin)
	if GeographicProjection.distance_km(a,end)<0.01:
		return false
	var route: Array = router.plan(a,end,g.owner,control)
	if route.is_empty():
		return false
	var stock := resources(g,now)
	var speed := float(templates[g.kind].speed_kmh)*(0.55+0.45*stock.y/10000.0)
	var seconds := 0
	var used := 0.0
	for step in route:
		var b := Vector2(step[0],step[1])
		var distance := GeographicProjection.distance_km(a,b)
		var weight := Router.cost(int(step[2]))
		seconds += maxi(1,ceili(distance*weight*3600/speed))
		used += distance*weight*(3.0 if g.kind=="mobile" else 2.0)
		step[2] = seconds
		step.append(ceili(used))
		a = b
	if used>stock.x or ceili(used*0.65)>stock.y:
		return false
	g.supply = stock.x
	g.readiness = stock.y
	g.target = destination.duplicate()
	g.departure = now
	g.arrival = now+seconds
	g.route = route
	return true

static func advance(groups: Dictionary, now: int) -> void:
	for g in groups.values():
		if not g.target.is_empty() and now>=g.arrival:
			settle(g,g.target,int(g.arrival))

static func migrate(groups: Dictionary, now: int, control: Dictionary) -> void:
	for g in groups.values():
		var target: Dictionary = g.target
		if not target.is_empty():
			var a := xy(g.origin)
			var b := xy(target)
			var fraction := float(now-g.departure)/float(g.arrival-g.departure)
			var lon := wrapf(a.x+wrapf(b.x-a.x,-180,180)*fraction,-180,180)
			var point := Vector2(lon,lerpf(a.y,b.y,fraction))
			var geo := preload("res://src/world/admin_index.gd").new()
			var here := geo.lookup(point)
			if here.get("adm0")==g.owner:
				g.origin = here
		g.merge({"supply":10000,"readiness":10000,"rest":now,"route":[]},true)
		g.target = {}
		g.departure = 0
		g.arrival = 0
		if not target.is_empty():
			if not order(g,target,now,Router.new(),control):
				push_warning("Legacy order held at origin because no supported route was found.")

static func valid_route(g: Dictionary, now: int, treaties := {}) -> bool:
	if not g.get("lift",false) is bool or (g.get("lift",false) and g.target.is_empty()):
		return false
	if not g.get("route") is Array or not whole(g.get("rest")) or g.rest>now:
		return false
	for key in ["supply","readiness"]:
		if not whole(g.get(key)) or g[key]>10000:
			return false
	if g.target.is_empty():
		return g.route.is_empty()
	var seconds := 0
	var used := 0
	var p := xy(g.origin)
	var router := Router.new()
	router.treaties = treaties
	if g.get("lift",false):
		var policy = preload("res://src/military/national_policy.gd")
		if g.origin.is_empty() or g.origin.adm0!=g.owner or g.kind not in ["line","platoon"] or not policy.policy.hubs.has(g.target.adm0) or g.target.adm0==g.owner:
			return false
		var end: Vector2 = policy.hub(g.target.adm0)+Vector2(0.06,0)
		var expected: Array = policy.lift_step(p,end)
		if g.route.size()!=1 or not g.route[0] is Array or g.route[0].size()!=4:
			return false
		for i in 4:
			var n = g.route[0][i]
			if typeof(n) not in [TYPE_FLOAT,TYPE_INT] or (absf(n-expected[i])>0.000001 if i<2 else n!=expected[i]):
				return false
		return xy(g.target)==end and GeographicProjection.distance_km(p,policy.hub(g.owner))<=25 and g.arrival==g.departure+expected[2] and expected[3]<=g.supply and ceili(expected[3]*0.65)<=g.readiness
	var previous := Router.cell(p)
	for step in g.route:
		if not step is Array or step.size()!=4:
			return false
		if typeof(step[0]) not in [TYPE_FLOAT,TYPE_INT] or typeof(step[1]) not in [TYPE_FLOAT,TYPE_INT]:
			return false
		p = Vector2(step[0],step[1])
		if not GeographicProjection.is_valid_coordinate(p.x,p.y):
			return false
		if not whole(step[2]) or step[2]<=seconds or not whole(step[3]) or step[3]<used:
			return false
		var cell := Router.cell(p)
		var dx := wrapi(cell.x-previous.x,-3600,3600)
		var dy := cell.y-previous.y
		if absi(dx)>1 or absi(dy)>1 or not router.allowed(router.sample(cell),g.owner,{}):
			return false
		if dx!=0 and dy!=0:
			for side in [Vector2i(dx,0),Vector2i(0,dy)]:
				if not router.allowed(router.sample(previous+side),g.owner,{}):
					return false
		previous = cell
		seconds = int(step[2])
		used = int(step[3])
	return seconds>0 and g.arrival==g.departure+seconds and used<=g.supply and ceili(used*0.65)<=g.readiness and p==xy(g.target)

static func whole(n: Variant) -> bool:
	return typeof(n) in [TYPE_FLOAT,TYPE_INT] and is_finite(n) and n>=0 and n==floorf(n)

static func valid(data: Dictionary, version: int) -> bool:
	var groups: Variant = data.get("formations")
	if not groups is Dictionary or groups.size()!=data.military_formation_refs.size() or (version<8 and groups.size()!=data.countries.size()*2):
		return false
	var index = null
	var permissions := Router.new()
	permissions.treaties = data.get("treaties",{})
	for id in data.military_formation_refs:
		var g: Variant = groups.get(id)
		if not g is Dictionary or not data.countries.has(g.get("owner")) or not templates.has(g.get("kind")):
			return false
		var base := "formation_%s_%s" % [g.owner,g.kind]
		if id != base:
			var serial := int(String(id).trim_prefix(base+"_"))
			if version<8 or serial<1 or id!=base+"_"+str(serial) or serial>=data.depots[g.owner].serial:
				return false
		if not g.get("priority",false) is bool or not whole(g.get("personnel")):
			return false
		if not g.get("equipment") is Dictionary or not whole(g.get("departure")) or not whole(g.get("arrival")):
			return false
		var spec: Dictionary = templates[g.kind]
		if g.personnel > spec.personnel or g.equipment.size()!=spec.equipment.size():
			return false
		for item in spec.equipment:
			if not whole(g.equipment.get(item)) or g.equipment[item]>spec.equipment[item]:
				return false
		for key in ["origin","target"]:
			var point: Variant = g.get(key)
			if not point is Dictionary:
				return false
			if point.is_empty():
				continue
			for axis in ["longitude","latitude"]:
				if typeof(point.get(axis)) not in [TYPE_INT,TYPE_FLOAT]:
					return false
			if index == null:
				index = preload("res://src/world/admin_index.gd").new()
			var actual: Dictionary = index.lookup(xy(point))
			if actual.is_empty() or not permissions.access(g.owner,actual.adm0):
				return false
			for field in ["adm0","region_id","territory_id"]:
				if actual[field]!=point.get(field):
					return false
		if version>=5 and not valid_route(g,int(data.simulation_unix_time),permissions.treaties):
			return false
		if g.target.is_empty():
			if g.arrival!=0 or g.departure!=0:
				return false
		elif g.origin.is_empty() or g.departure>data.simulation_unix_time or g.arrival<=data.simulation_unix_time:
			return false
		elif xy(g.origin)==xy(g.target):
			return false
	return true
