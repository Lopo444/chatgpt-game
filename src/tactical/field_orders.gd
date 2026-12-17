extends RefCounted
## Decisions are staggered across four cohorts. Movement and combat stay on physics time.
var cohort := 0
var elapsed_us := 0
var decisions := 0
var navigation_us := 0

func leader(field, unit: TacticalUnit) -> TacticalUnit:
	if not unit.kit.detached and unit.kind=="infantry":
		for other in field.units:
			if other.deployed() and other.team==unit.team and other.kit.squad==unit.kit.squad and not other.kit.detached:
				return other
	return unit

func cover(field, u: TacticalUnit, threat: Vector3) -> Vector3:
	var best := 22.0
	var goal := u.position
	for feature in field.terrain_services.cover_features:
		var center: Vector3 = feature.position
		var distance := u.position.distance_to(center)
		if distance>=best:
			continue
		var away := center-threat
		away.y = 0
		var p: Vector3 = center+away.normalized()*maxf(1.0,feature.influence-1.0)
		if field.target_cover_accuracy_multiplier(p,threat)<1.0:
			goal = p
			best = distance
	return goal

func choose(field, u: TacticalUnit) -> Vector3:
	var base: Vector3 = field.blue_spawn if u.team==0 else field.red_spawn
	if u.kit.rounds()[0]+u.kit.rounds()[1]==0:
		if not u.kit.pools.values().any(func(a): return a[0]+a[1]>0) or not u.kit.cycle():
			return base
		u.apply_weapon()
	if u.kind=="vehicle" and u.hp<u.max_hp*0.25:
		return base
	if u.kind=="infantry" and u.suppression>=0.48:
		u.set_posture(2 if u.suppression>0.75 else 1)
		var threat: Vector3 = u.tracked.position if u.tracked and u.tracked.deployed() else -base
		return cover(field,u,threat)
	if u.kind=="infantry" and u.suppression<0.18:
		u.set_posture(0)
	var lead := leader(field,u)
	if lead!=u and lead.shelter<0 and lead.position.distance_to(u.position)>12:
		return lead.position
	var goal := base
	var score := INF
	for point in field.objectives.objectives:
		var cost: float = lead.position.distance_to(point.position)
		if point.owner==u.team:
			cost += 60
		elif point.owner>=0:
			cost -= 14
		if cost<score:
			goal = point.position
			score = cost
	var lane := float(u.tactical_id%5-2)
	if u.kind=="vehicle":
		goal += (base-goal).normalized()*minf(15,u.weapon_range*0.4)
		goal.x += lane*4
	else:
		goal.x += lane*2
	return goal

func advance(field) -> void:
	var start := Time.get_ticks_usec()
	for unit in field.units:
		if not unit.deployed() or unit.shelter>=0 or unit.possessed or unit.tactical_id%4!=cohort:
			continue
		var automatic: bool = unit.team==1 or (not field.campaign.is_empty() and not field.field_control)
		var follow: bool = field.orders.actor!=null and field.orders.follow and unit.team==0 and unit.kind=="infantry" and not unit.kit.detached and unit.kit.squad==field.orders.actor.kit.squad
		if not automatic and not follow:
			continue
		if unit.target!=null or (unit.path_index<unit.path.size() and unit.suppression<0.48):
			continue
		var goal: Vector3 = field.orders.actor.position if follow else choose(field,unit)
		if unit.position.distance_to(goal)<=5:
			continue
		var before := Time.get_ticks_usec()
		var path: Array[Vector3] = field.replan_unit_route(unit.position,goal,unit.kind,unit.tactical_id)
		navigation_us += Time.get_ticks_usec()-before
		if not path.is_empty():
			unit.order_move(path,unit.suppression<0.48)
		decisions += 1
	cohort = (cohort+1)%4
	elapsed_us += Time.get_ticks_usec()-start
