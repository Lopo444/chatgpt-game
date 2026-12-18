extends RefCounted
## Decisions are staggered across four cohorts. Movement and combat stay on physics time.
const MODES := ["Direct","Assist","Autonomous"]
var risks := [{},{}]
var next_risk := 0.
var cohort := 0
var route_slice := 0
const SLICES := 5

func set_mode(field, mode: int) -> void:
	for u in field.selected:
		if u.team!=0 or u.possessed or not u.deployed():
			continue
		u.autonomy = mode
		u.task = MODES[mode]
		if mode==0:
			u.intent = Vector3.INF
	field.feedback = "Orders / "+MODES[mode]

func update_risk(field) -> void:
	risks = [{},{}]
	for team in 2:
		var marked := {}
		for contact in field.intel.contacts[team].values():
			var cell: Vector2i = field.navigation.to_cell(field.intel.B.vec(contact.p))
			if marked.has(cell):
				continue
			marked[cell] = true
			var weight: float = contact.confidence*(4. if contact.kind=="vehicle" else 2.)
			for x in range(-2,3):
				for y in range(-2,3):
					var at := cell+Vector2i(x,y)
					risks[team][at] = maxf(risks[team].get(at,1.),1.+weight/(1.+x*x+y*y))
			if marked.size()>=48:
				break
		for cloud in field.intel.smoke:
			var cell: Vector2i = field.navigation.to_cell(field.intel.B.vec(cloud.p))
			risks[team].erase(cell)

func assigned(field,u) -> Vector3:
	var goal: Vector3 = u.intent
	if u.autonomy==1:
		u.task = "Support"
		if u.suppression>.38:
			var threat: Vector3 = -u.position
			for report in field.intel.contacts[u.team].values():
				threat = field.intel.B.vec(report.p)
				break
			return cover(field,u,threat)
		return goal
	var local := choose(field,u)
	if u.intent.is_finite():
		# Keep autonomous maneuvers inside the player's objective area.
		return goal+(local-goal).limit_length(22.)
	return local

var elapsed_us := 0
var decisions := 0
var squad_us := 0
var navigation_us := 0
var plans := {}
var cover_claims := {}

# Rebuild from live units each decision pass. No persistent second roster.
func coordinate(field) -> void:
	var before := Time.get_ticks_usec()
	plans.clear()
	cover_claims.clear()
	for u: TacticalUnit in field.units:
		if not u.deployed() or u.kind!="infantry" or u.kit.detached:
			continue
		var key := Vector2i(u.team,u.kit.squad)
		if not plans.has(key):
			plans[key] = {"lead":u,"threat":null,"pressure":0.0,"count":0,"goal":Vector3.INF}
		var plan: Dictionary = plans[key]
		if plan.lead.shelter>=0 and u.shelter<0:
			plan.lead = u
		plan.count += 1
		plan.pressure += u.suppression
		if u.tracked and field.intel.observed(u.team,u.tracked) and u.tracked.deployed() and u.tracked.team!=u.team:
			if not plan.threat or u.position.distance_squared_to(u.tracked.position)<u.position.distance_squared_to(plan.threat.position):
				plan.threat = u.tracked
	squad_us += Time.get_ticks_usec()-before

func leader(field, unit: TacticalUnit) -> TacticalUnit:
	if not unit.kit.detached and unit.kind=="infantry":
		for other in field.units:
			if other.deployed() and other.team==unit.team and other.kit.squad==unit.kit.squad and not other.kit.detached:
				return other
	return unit

func cover(field, u: TacticalUnit, threat: Vector3) -> Vector3:
	var best := 22.0
	var goal := u.position
	var chosen := Vector3.INF
	for feature in field.terrain_services.cover_features:
		var center: Vector3 = feature.position
		var distance := u.position.distance_to(center)
		if distance>=best:
			continue
		var away := center-threat
		away.y = 0
		var p: Vector3 = center+away.normalized()*maxf(1.0,feature.influence-1.0)
		if cover_claims.get(center,0)>=2:
			continue
		if field.target_cover_accuracy_multiplier(p,threat)<1.0:
			goal = p
			chosen = center
			best = distance
	if chosen.is_finite():
		cover_claims[chosen] = cover_claims.get(chosen,0)+1
	return goal

func choose(field, u: TacticalUnit) -> Vector3:
	var plan: Dictionary = plans.get(Vector2i(u.team,u.kit.squad),{}) if u.kind=="infantry" and not u.kit.detached else {}
	var base: Vector3 = field.blue_spawn if u.team==0 else field.red_spawn
	if u.kit.rounds()[0]+u.kit.rounds()[1]==0:
		if not u.kit.pools.values().any(func(a): return a[0]+a[1]>0) or not u.kit.cycle():
			return base
		u.apply_weapon()
	if u.kind=="vehicle" and u.hp<u.max_hp*0.25:
		return base
	if u.kind=="infantry" and u.suppression>=0.48:
		u.set_posture(2 if u.suppression>0.75 else 1)
		var threat: Vector3 = u.tracked.position if u.tracked and field.intel.observed(u.team,u.tracked) else -base
		if not u.tracked and plan.get("threat"):
			threat = plan.threat.position
		return cover(field,u,threat)
	if u.kind=="infantry" and u.suppression<0.18:
		u.set_posture(0)
	var lead: TacticalUnit = plan.lead if plan else leader(field,u)
	if plan and plan.pressure>0.55*plan.count and not u.tracked:
		return lead.position+(base-lead.position).normalized()*7
	if lead!=u and lead.shelter<0 and lead.position.distance_to(u.position)>12:
		return lead.position+Vector3.BACK.rotated(Vector3.UP,u.tactical_id*TAU/7)*4
	var goal := base
	u.task = "Screen" if u.kind=="infantry" else "Overwatch"
	var guard: bool = lead.kit.squad%3==1
	var weakest := 1.0
	for unit in (field.units if u.kind=="vehicle" else []):
		if unit.team==u.team and unit.deployed() and unit.kind=="infantry" and unit.position.distance_squared_to(u.position)<625:
			weakest = minf(weakest,unit.hp/unit.max_hp)
	if u.kind=="vehicle" and weakest<0.5 and u.tracked and u.tracked.deployed():
		return u.position
	if plan and plan.goal.is_finite():
		goal = plan.goal
	else:
		goal = objective(field,lead,base,guard)
		if plan:
			plan.goal = goal
	var lane := float(u.tactical_id%5-2)
	if u.kind=="vehicle":
		goal += (base-goal).normalized()*minf(15,u.weapon_range*0.4)
		goal.x += lane*4
	else:
		goal.x += lane*2
		if lead.kit.squad%3==2 and lead.position.distance_to(goal)>40:
			u.task = "Flank"
			goal += (goal-base).normalized().cross(Vector3.UP)*14
	return goal

func objective(field, lead: TacticalUnit, base: Vector3, guard: bool) -> Vector3:
	var goal := base
	var score := INF
	for point in field.objectives.objectives:
		var cost: float = lead.position.distance_to(point.position)
		if field.operation.orders[lead.team]!="Advance":
			cost += point.position.distance_to(base)*.85
			if point.owner==lead.team:
				cost -= 75
		if point.owner==lead.team:
			cost += 60 if not guard or cost>32 else -24
		elif point.owner>=0:
			cost -= 14
		if cost<score:
			goal = point.position
			score = cost
	return goal

func advance(field, slices := 1) -> void:
	var start := Time.get_ticks_usec()
	coordinate(field)
	if field.time_elapsed>=next_risk:
		update_risk(field)
		next_risk = field.time_elapsed+2.
	# Share the same two-second rotation across smaller batches on busy
	# sectors. Slice IDs use the permanent roster number, including losses.
	for unit in field.units:
		if (unit.tactical_id >> 2)%slices!=route_slice:
			continue
		if unit.task=="Aid" and unit.path_index<unit.path.size():
			continue
		if field.operation.retreat[unit.team] or not unit.deployed() or unit.possessed or unit.tactical_id%4!=cohort:
			continue
		var automatic: bool = unit.team==1 or unit.autonomy==2 or (unit.autonomy==1 and unit.intent.is_finite())
		var follow: bool = field.orders.actor!=null and field.orders.follow and unit.team==0 and unit.kind=="infantry" and not unit.kit.detached and unit.kit.squad==field.orders.actor.kit.squad
		if not automatic and not follow:
			continue
		if unit.target or (unit.team==0 and unit.path_index<unit.path.size() and not follow and unit.shelter<0):
			continue
		if unit.shelter>=0:
			if automatic and field.obstacles[unit.shelter].garrison.integrity<=25:
				field.release_slot(unit.tactical_id-1)
			else:
				continue
		if automatic and unit.kit.spec.has("seats"):
			field.Carriers.supply(field,unit)
			if unit.tracked or unit.suppression>0.2:
				field.Carriers.unload(field,unit)
		if automatic and unit.kind=="infantry" and unit.suppression>0.5:
			var protected := false
			for index in field.obstacles.size():
				var item: Dictionary = field.obstacles[index]
				if item.has("garrison") and item.garrison.integrity>50 and unit.position.distance_to(item.position)<18:
					if field.enter_building(index,unit.tactical_id-1):
						protected = true
						break
			if protected:
				continue
		if unit.target!=null or (unit.path_index<unit.path.size() and unit.suppression<0.48):
			continue
		# Alternate supporting elements when a squad is in contact.
		var plan: Dictionary = plans.get(Vector2i(unit.team,unit.kit.squad),{})
		if not follow and unit.autonomy!=1 and plan.get("threat") and unit.tracked and unit.tactical_id%2==int(field.time_elapsed/4)%2:
			unit.task = "Covering"
			continue
		var goal: Vector3 = assigned(field,unit) if not follow else field.orders.actor.position+Vector3.BACK.rotated(Vector3.UP,unit.tactical_id*TAU/6)*4
		if automatic and unit.kind=="infantry" and unit.kit.rounds()[0]+unit.kit.rounds()[1]==0:
			for carrier in field.units:
				if carrier.deployed() and carrier.team==unit.team and carrier.cargo>0 and unit.position.distance_to(carrier.position)<35:
					goal = carrier.position
					break
		if unit.position.distance_to(goal)<=5:
			continue
		var before := Time.get_ticks_usec()
		var path: Array[Vector3] = field.replan_unit_route(unit.position,goal,unit.kind,unit.tactical_id)
		navigation_us += Time.get_ticks_usec()-before
		if not path.is_empty():
			unit.order_move(path,unit.suppression<0.48)
		decisions += 1
	route_slice = (route_slice+1)%slices
	if route_slice==0:
		cohort = (cohort+1)%4
	elapsed_us += Time.get_ticks_usec()-start
