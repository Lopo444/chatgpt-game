extends RefCounted

# Each tactical counter represents a bounded share of the deployed roster.
static func roster(group: Dictionary) -> Array:
	var result := []
	for key in ["rifle_squad","main_battle_tank"]:
		var count := int(group.equipment.get(key,0))
		while count>0:
			var amount := mini(count,5 if key=="rifle_squad" else 2)
			result.append({"item":key,"amount":amount,"kind":"infantry" if key=="rifle_squad" else "vehicle"})
			count -= amount
	return result

static func begin(state: GameState, ids: Array, site: Dictionary) -> void:
	var counters := []
	for id in ids:
		counters.append_array(roster(state.formations[id]))
	state.active_battle_refs.assign(["battle_campaign"])
	state.engagement = {"participants":ids.duplicate(),"site":site.duplicate(),"seed":state.simulation_unix_time,
		"snapshot":{},"counters":counters,"blue_count":roster(state.formations[ids[0]]).size()}

static func resolve(state: GameState, winner: int, units: Array) -> Dictionary:
	var record := state.engagement
	if record.is_empty() or record.counters.size()!=units.size():
		return {}
	var summary := {"winner":winner,"site":record.site,"participants":record.participants,
		"losses":[],"time":state.simulation_unix_time}
	for team in 2:
		var g: Dictionary = state.formations[record.participants[team]]
		var lost := {}
		var total := 0
		var casualties := 0
		for i in units.size():
			if units[i].team!=team:
				continue
			var counter: Dictionary = record.counters[i]
			var count := int(counter.amount)
			total += count
			if not units[i].alive:
				g.equipment[counter.item] -= count
				lost[counter.item] = lost.get(counter.item,0)+count
				casualties += count
		var people := roundi(float(g.personnel)*casualties/maxi(1,total))
		g.personnel -= people
		var stock := GameState.Forces.resources(g,int(record.seed))
		g.rest = state.simulation_unix_time
		g.readiness = maxi(0,stock.y-(1200 if winner==team else 3000))
		g.supply = maxi(0,stock.x-1500)
		summary.losses.append({"personnel":people,"equipment":lost})
	state.engagement = {}
	state.active_battle_refs.clear()
	state.last_engagement = summary
	return summary

static func valid(data: Dictionary) -> bool:
	var record: Variant = data.get("engagement")
	if not record is Dictionary or not data.get("last_engagement") is Dictionary:
		return false
	if record.is_empty():
		return data.active_battle_refs.is_empty()
	if data.active_battle_refs!=["battle_campaign"] or not record.get("participants") is Array or record.participants.size()!=2:
		return false
	if not GameState.Forces.whole(record.get("seed")) or not record.get("site") is Dictionary:
		return false
	var expected := []
	var owner := ""
	for id in record.participants:
		var g: Dictionary = data.formations.get(id,{})
		if g.is_empty() or not g.target.is_empty() or g.owner==owner or roster(g).is_empty():
			return false
		if owner=="":
			if g.origin.is_empty() or g.origin!=record.site or record.get("blue_count")!=roster(g).size():
				return false
		owner = g.owner
		expected.append_array(roster(g))
	if not record.get("counters") is Array or expected.size()!=record.counters.size():
		return false
	for i in expected.size():
		var c: Variant = record.counters[i]
		if not c is Dictionary or c.get("item")!=expected[i].item or c.get("amount")!=expected[i].amount or c.get("kind")!=expected[i].kind:
			return false
	var snap: Variant = record.get("snapshot")
	if not snap is Dictionary or not snap.get("units") is Array or snap.units.size()!=expected.size():
		return false
	for unit in snap.units:
		if not unit is Dictionary or not vector_ok(unit.get("pos")) or not unit.get("path") is Array:
			return false
		for point in unit.path:
			if not vector_ok(point):
				return false
		for key in ["hp","cooldown","suppression","stance","target"]:
			if not number(unit.get(key)):
				return false
		if unit.hp<0 or unit.cooldown<0 or unit.stance not in [0.0,1.0,2.0,0,1,2] or unit.target!=floorf(unit.target) or unit.target < -1 or unit.target>=expected.size() or not unit.get("rng") is String or not unit.get("attack") is bool:
			return false
	if not number(snap.get("elapsed")) or snap.elapsed<0 or not snap.get("points") is Array or snap.points.is_empty():
		return false
	for key in ["tickets","cp"]:
		if not snap.get(key) is Array or snap[key].size()!=2 or not number(snap[key][0]) or not number(snap[key][1]):
			return false
	for pair in snap.points:
		if not pair is Array or pair.size()!=2 or not number(pair[0]) or not number(pair[1]) or pair[0]!=floorf(pair[0]) or absf(pair[0])>1:
			return false
	return true

static func number(value: Variant) -> bool:
	return typeof(value) in [TYPE_INT,TYPE_FLOAT] and is_finite(value)

static func vector_ok(v: Variant) -> bool:
	return v is Array and v.size()==3 and number(v[0]) and number(v[1]) and number(v[2])
