extends RefCounted
const Veterans = preload("res://src/military/veterans.gd")

# Each tactical counter represents a bounded share of the deployed roster.
static func roster(group: Dictionary) -> Array:
	var result := []
	var remaining: Dictionary = group.equipment.duplicate()
	for row in group.get("veterans",[]):
		remaining[row.item] -= row.amount
		result.append({"item":row.item,"amount":row.amount,"kind":"infantry" if row.item=="rifle_squad" else "vehicle"})
	for key in ["rifle_squad","main_battle_tank","dragoon","btr82at"]:
		var count := int(remaining.get(key,0))
		while count>0:
			var amount := mini(count,5 if key=="rifle_squad" else 2)
			result.append({"item":key,"amount":amount,"kind":"infantry" if key=="rifle_squad" else "vehicle"})
			count -= amount
	return result

static func begin(state: GameState, ids: Array, site: Dictionary) -> String:
	var key := "battle_field_%d" % state.next_battle
	state.next_battle += 1
	var counters := []
	for id in ids:
		counters.append_array(roster(state.formations[id]))
	state.active_battle_refs.append(key)
	state.battles[key] = {"map_size":"sector","participants":ids.duplicate(),"site":site.duplicate(),"seed":state.simulation_unix_time,
		"snapshot":{},"counters":counters,"blue_count":roster(state.formations[ids[0]]).size(),"waves":{}}
	for i in range(state.battle_history.size()-1,-1,-1):
		var prior: Dictionary = state.battle_history[i]
		if prior.has("terrain_changes") and GameState.Forces.xy(prior.site).distance_to(GameState.Forces.xy(site))<.0001:
			state.battles[key].terrain_changes = prior.terrain_changes.duplicate(true)
			state.battles[key].map_size = prior.terrain_changes.get("map_size","small")
			break
	return key

static func resolve(state: GameState, key: String, winner: int, units: Array, withdrawn: bool, red_out := false) -> Dictionary:
	var record: Dictionary = state.battles.get(key,{})
	if record.is_empty() or record.counters.size()!=units.size():
		return {}
	var summary := {"id":key,"winner":winner,"red_withdrawn":red_out,"withdrawn":withdrawn,"site":record.site,"participants":record.participants,
		"losses":[],"time":state.simulation_unix_time}
	if record.has("scenario"):
		summary["scenario"] = record.scenario
	var offset := 0
	for slot in record.participants.size():
		var team := 1 if slot==1 else 0
		var g: Dictionary = state.formations[record.participants[slot]]
		var count_here := roster(g).size()
		var lost := {}
		var total := 0
		var casualties := 0
		var survivors := []
		var crew_losses := 0
		for i in range(offset,offset+count_here):
			if units[i].team!=team:
				continue
			var counter: Dictionary = record.counters[i]
			var count := int(counter.amount)
			total += count
			if not units[i].alive or (units[i] is TacticalUnit and units[i].abandoned):
				g.equipment[counter.item] -= count
				lost[counter.item] = lost.get(counter.item,0)+count
				casualties += count
			elif units[i] is TacticalUnit:
				var u = units[i]
				if u.kit.vehicle:
					for seat in 4:
						if (u.kit.vehicle.losses & ~u.prior_losses) & (1<<seat):
							crew_losses += 1
				survivors.append(Veterans.capture(u,count))
			elif i-offset<g.get("veterans",[]).size():
				survivors.append(g.veterans[i-offset])
		g.veterans = survivors
		offset += count_here
		var people := mini(g.personnel,crew_losses+roundi(float(g.personnel)*casualties/maxi(1,total)))
		g.personnel -= people
		var stock := GameState.Forces.resources(g,maxi(int(g.rest),int(record.seed)))
		g.rest = state.simulation_unix_time
		g.readiness = maxi(0,stock.y-(1200 if winner==team else 3000))
		g.supply = maxi(0,stock.x-1500)
		summary.losses.append({"personnel":people,"equipment":lost})
		if (withdrawn and team==0) or (team==1 and red_out):
			g.origin = {}
			g.readiness = maxi(0,g.readiness-2000)
	if record.has("terrain_changes"):
		summary.terrain_changes = record.terrain_changes
	for hq in state.commands.values():
		if hq.get("objective",{}).get("battle","")==key:
			hq.erase("objective")
	state.battles.erase(key)
	state.active_battle_refs.erase(key)
	state.battle_history.append(summary)
	if state.battle_history.size()>40:
		state.battle_history.pop_front()
	state.last_engagement = summary
	return summary

# A wave is identified by battle + formation. Movement settles at its exact
# scheduled timestamp. Legacy saves lack sector and arrival history.
static func migrate(record: Dictionary, formations: Dictionary) -> void:
	if record.has("waves"):
		return
	record.waves = {}
	var id: String = record.get("pending","")
	if id!="":
		record.waves[id] = {"arrival":formations.get(id,{}).get("arrival",0),"sector":""}
	if record.participants.size()==3:
		record.waves[record.participants[2]] = {"arrival":0,"sector":"Unknown"}
	record.erase("pending")

static func valid_waves(record: Dictionary, data: Dictionary, ids: Array) -> bool:
	if not record.get("waves") is Dictionary or record.has("pending"):
		return false
	for id in ids.slice(2):
		if not record.waves.has(id):
			return false
	for id in record.waves:
		var wave: Variant = record.waves[id]
		var g: Dictionary = data.formations.get(id,{})
		if not wave is Dictionary or not GameState.Forces.whole(wave.get("arrival")):
			return false
		if g.is_empty() or g.owner!=data.formations[ids[0]].owner or g.origin.is_empty() or g.personnel<=0 or roster(g).is_empty():
			return false
		var moving: bool = not g.target.is_empty()
		if GameState.Forces.xy(g.target if moving else g.origin).distance_to(GameState.Forces.xy(record.site))>0.001:
			return false
		if (moving and wave.arrival!=g.arrival) or (not moving and wave.arrival>data.simulation_unix_time):
			return false
		if id in record.participants:
			if id in record.participants.slice(0,2) or wave.get("sector") not in ["West","Mid","East","Unknown"]:
				return false
		else:
			if wave.get("sector")!="":
				return false
			ids.append(id)
	return true

static func valid_all(data: Dictionary) -> bool:
	if not data.get("battles") is Dictionary or not data.get("battle_history") is Array or not data.get("occupations") is Dictionary:
		return false
	if not GameState.Forces.whole(data.get("next_battle")) or data.next_battle<1 or data.battles.size()!=data.active_battle_refs.size():
		return false
	if not Veterans.valid(data.formations):
		return false
	var used := {}
	for key in data.active_battle_refs:
		var record: Variant = data.battles.get(key)
		if not record is Dictionary or record.is_empty():
			return false
		if key!="battle_campaign" and (not key.begins_with("battle_field_") or not key.trim_prefix("battle_field_").is_valid_int() or int(key.trim_prefix("battle_field_"))>=data.next_battle):
			return false
		if not valid({"engagement":record,"active_battle_refs":["battle_campaign"],"formations":data.formations,"last_engagement":{}},true):
			return false
		var ids: Array = record.participants.duplicate()
		if not record.has("waves"):
			if not record.get("pending") is String or ids.size()>3 or (ids.size()==3 and record.pending!=""):
				return false
			record = record.duplicate()
			migrate(record,data.formations)
		if ids.size()>=3:
			var expected_end := roster(data.formations[ids[0]]).size()+roster(data.formations[ids[1]]).size()
			if record.get("red_end")!=expected_end:
				return false
		elif record.has("red_end"):
			return false
		if not valid_waves(record,data,ids):
			return false
		for id in ids:
			if used.has(id):
				return false
			used[id]=true
	if data.battle_history.size()>40:
		return false
	var archived := {}
	for entry in data.battle_history:
		if not entry is Dictionary or not entry.get("site") is Dictionary or not entry.site.get("name") is String or not entry.get("id") is String or not number(entry.get("winner")):
			return false
		if entry.has("terrain_changes") and not preload("res://src/tactical/field_damage.gd").valid(entry.terrain_changes):
			return false
		if archived.has(entry.id) or data.battles.has(entry.id) or (entry.id.begins_with("battle_field_") and int(entry.id.trim_prefix("battle_field_"))>=data.next_battle):
			return false
		archived[entry.id] = true
		if not entry.get("participants") is Array or not entry.get("losses") is Array or not entry.get("withdrawn") is bool:
			return false
		if entry.participants.size()<2 or entry.losses.size()!=entry.participants.size() or entry.winner not in [-1,0,1,-1.0,0.0,1.0]:
			return false
		for id in entry.participants:
			if not id is String or not id.begins_with("formation_"):
				return false
		for loss in entry.losses:
			if not loss is Dictionary or not GameState.Forces.whole(loss.get("personnel")):
				return false
	for id in data.occupations:
		if not data.countries.has(data.occupations[id]):
			return false
	return data.get("last_engagement") is Dictionary

static func valid(data: Dictionary, concurrent := false) -> bool:
	var record: Variant = data.get("engagement")
	if not record is Dictionary or not data.get("last_engagement") is Dictionary:
		return false
	if record.is_empty():
		return data.active_battle_refs.is_empty()
	if data.active_battle_refs!=["battle_campaign"] or not record.get("participants") is Array or record.participants.size()<2 or (not concurrent and record.participants.size()>2):
		return false
	if not GameState.Forces.whole(record.get("seed")) or not record.get("site") is Dictionary:
		return false
	if record.has("scenario") and record.scenario != preload("res://src/tactical/first_battle.gd").ID:
		return false
	if record.get("map_size","small") not in ["small","sector"]:
		return false
	if record.has("terrain_changes") and not preload("res://src/tactical/field_damage.gd").valid(record.terrain_changes):
		return false
	var expected := []
	var owner := ""
	for id in record.participants:
		var g: Dictionary = data.formations.get(id,{})
		if g.is_empty() or not g.target.is_empty() or (owner!="" and expected.size()==record.blue_count and g.owner==owner) or roster(g).is_empty():
			return false
		if owner=="":
			if g.origin.is_empty() or g.origin!=record.site or record.get("blue_count")!=roster(g).size():
				return false
		if expected.size()>int(record.blue_count) and g.owner!=data.formations[record.participants[0]].owner:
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
	if not GameState.Forces.whole(snap.get("route_slice",0)) or snap.get("route_slice",0)>=preload("res://src/tactical/field_orders.gd").SLICES:
		return false
	if not GameState.Forces.whole(snap.get("cohort",0)) or snap.get("cohort",0)>3 or not number(snap.get("next_ai",0)) or snap.get("next_ai",0)<0 or snap.get("next_ai",0)>0.51:
		return false
	if not GameState.Forces.whole(snap.get("step",0)):
		return false
	if not snap.get("clear_routes",false) is bool or not snap.get("legacy_layout",true) is bool or not snap.get("structures",[]) is Array:
		return false
	if snap.get("combat_version",0) not in [0,1,0.,1.] or not preload("res://src/tactical/ballistics.gd").valid(snap.get("flights",[]),expected.size()):
		return false
	if not GameState.Forces.whole(snap.get("priority",0)) or snap.get("priority",0)>expected.size() or not number(snap.get("next_aid",0)):
		return false
	var identities := {}
	for u in snap.units:
		if not u is Dictionary or u.get("autonomy",0) not in [0,1,2,0.,1.,2.] or not u.get("task","") is String:
			return false
		if u.has("medical") and not preload("res://src/tactical/triage.gd").valid(u.medical):
			return false
		if not u.get("identity","") is String or not u.get("exited",false) is bool or not u.get("abandoned",false) is bool:
			return false
		if not u.get("reactive",true) is bool or not GameState.Forces.whole(u.get("shots",0)):
			return false
		if u.get("identity","")!="":
			if identities.has(u.identity):
				return false
			identities[u.identity] = true
		if u.get("intent",[])!=[] and not vector_ok(u.intent):
			return false
	var corrections = snap.get("corrections",[[],[]])
	if not corrections is Array or corrections.size()!=2:
		return false
	for p in corrections:
		if p!=[] and not vector_ok(p):
			return false
	if snap.get("district_version",0) not in [0,1,2,3,4,5,6,7,8,0.,1.,2.,3.,4.,5.,6.,7.,8.]:
		return false
	if snap.has("terrain_changes") and not preload("res://src/tactical/field_damage.gd").valid(snap.terrain_changes):
		return false
	if snap.get("terrain_changes",{}).get("district_version",snap.get("district_version",0))!=snap.get("district_version",0):
		return false
	if snap.has("operation") and not preload("res://src/tactical/operation.gd").valid(snap.operation):
		return false
	if snap.has("intel") and not preload("res://src/tactical/field_intel.gd").valid(snap.intel,expected.size()):
		return false
	var booked := {}
	var seen := {}
	for row in snap.get("structures",[]):
		if not row is Array or row.size()!=3 or not GameState.Forces.whole(row[0]) or not GameState.Forces.whole(row[1]) or row[1]>100 or not row[2] is Array:
			return false
		if seen.has(int(row[0])) or (row[1]==0 and not row[2].is_empty()):
			return false
		seen[int(row[0])] = true
		for id in row[2]:
			if not GameState.Forces.whole(id) or id>=expected.size() or booked.has(int(id)) or expected[int(id)].kind!="infantry":
				return false
			booked[int(id)] = true
	for index in snap.units.size():
		var unit = snap.units[index]
		if unit is Dictionary and unit.has("kit") and not preload("res://src/tactical/loadout.gd").valid(unit.kit,expected[index].item):
			return false
		if not unit is Dictionary or not vector_ok(unit.get("pos")) or not unit.get("path") is Array:
			return false
		if not unit.get("inside",false) is bool or not number(unit.get("door",-1)) or unit.get("door",-1)<-1:
			return false
		for point in unit.path:
			if not vector_ok(point):
				return false
		for key in ["hp","cooldown","suppression","stance","target"]:
			if not number(unit.get(key)):
				return false
		var pending = unit.get("pending_motion",0)
		if not number(pending) or pending<0 or pending>0.021:
			return false
		for key in ["scan","retry","retaliate"]:
			if not number(unit.get(key,0)) or unit.get(key,0)<0 or unit.get(key,0)>8:
				return false
		var tracked = unit.get("tracked",-1)
		if not number(tracked) or tracked!=floorf(tracked) or tracked< -1 or tracked>=expected.size():
			return false
		if tracked>=0:
			var red_end: int = int(record.get("red_end",expected.size()))
			if (index>=record.blue_count and index<red_end)==(tracked>=record.blue_count and tracked<red_end):
				return false
		if unit.hp<0 or unit.cooldown<0 or unit.stance not in [0.0,1.0,2.0,0,1,2] or unit.target!=floorf(unit.target) or unit.target < -1 or unit.target>=expected.size() or not unit.get("rng") is String or not unit.get("attack") is bool:
			return false
	if not preload("res://src/tactical/carriers.gd").valid(snap.units,expected,booked,int(record.blue_count),int(record.get("red_end",expected.size()))):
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
