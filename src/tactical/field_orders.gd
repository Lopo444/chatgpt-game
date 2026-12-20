extends RefCounted
## Decisions are staggered across four cohorts. Movement and combat stay on physics time.
const MODES := ["Direct","Assist","Autonomous"]
var risks := [{},{}]
var next_risk := 0.
var cohort := 0
var route_slice := 0
const SLICES := 5
const Entry = preload("res://src/tactical/entry_zone.gd")
const POST_MARGIN := 12.
const OBJECTIVE_LOAD_COST := 48.
const OBJECTIVE_LOAD_CAP := 3
const OBJECTIVE_SWITCH_MARGIN := 18.

func set_mode(field, mode: int) -> void:
	for u in field.selected:
		if u.team!=0 or u.possessed or not u.deployed():
			continue
		u.autonomy = mode
		u.auto_route.clear()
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
	var plan: Dictionary = plans.get(Vector2i(u.team,u.kit.squad),{}) if u.kind=="infantry" and not u.kit.detached else {}
	if goal.is_finite() and u.autonomy>0:
		for point in field.objectives.objectives:
			if point.owner!=u.team or goal.distance_to(point.position)>field.objectives.capture_radius or u.position.distance_to(point.position)>field.objectives.capture_radius+POST_MARGIN:
				continue
			if u.autonomy==1:
				if u.kind!="infantry":
					return goal
				u.task = "Defend"
				return defensive_position(field,u,point.position,plan.get("approach",field.red_spawn if u.team==0 else field.blue_spawn))
			# The autonomous capture order is complete. Keep unrelated waypoints.
			u.intent = Vector3.INF
			break
	if plan.has("post") and not u.intent.is_finite() and u.suppression<.48 and u.kit.rounds()[0]+u.kit.rounds()[1]>0:
		u.task = plan.order
		return defensive_position(field,u,plan.post,plan.approach,u==plan.lead)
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
# Squad keys -> objective index. No unit references survive a decision slice.
var objective_claims: Dictionary = {}
var recovery = preload("res://src/tactical/autonomous_route_recovery.gd").new()

func _squad_before(a: Vector2i,b: Vector2i) -> bool:
	return a.x<b.x or (a.x==b.x and a.y<b.y)

func objective_snapshot() -> Array:
	var rows: Array = []
	var keys := objective_claims.keys()
	keys.sort_custom(_squad_before)
	for key: Vector2i in keys:
		rows.append([key.x,key.y,objective_claims[key]])
	return rows

func restore_objectives(rows: Variant, max_squads: int, point_count: int) -> void:
	objective_claims.clear()
	if not rows is Array:
		return
	for index in mini(rows.size(),max_squads):
		var row: Variant = rows[index]
		if not row is Array or row.size()!=3:
			continue
		var numeric := true
		for value in row:
			if (not value is int and not value is float) or not is_finite(float(value)) or float(value)<0. or float(value)>2147483647. or floorf(float(value))!=float(value):
				numeric = false
				break
		if numeric and int(row[0]) in [0,1] and int(row[1])>=0 and int(row[2])>=0 and int(row[2])<point_count:
			objective_claims[Vector2i(int(row[0]),int(row[1]))] = int(row[2])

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
			plans[key] = {"lead":u,"threat":null,"pressure":0.0,"count":0,"available":0,"ready":0,"free_lead":null,"goal":Vector3.INF}
		var plan: Dictionary = plans[key]
		var following_player: bool = u.team==0 and field.orders.actor!=null and field.orders.follow and u.kit.squad==field.orders.actor.kit.squad
		if not following_player and not u.possessed and u.shelter<0 and not u.intent.is_finite() and (u.team==1 or u.autonomy==2):
			if plan.free_lead==null or u.tactical_id<plan.free_lead.tactical_id:
				plan.free_lead = u
		if u.autonomy==2 and not u.possessed and u.shelter<0:
			if plan.available==0:
				plan.lead = u
			plan.available += 1
			if u.hp>=u.max_hp*.4 and u.kit.rounds()[0]+u.kit.rounds()[1]>0:
				plan.ready += 1
		if plan.lead.shelter>=0 and u.shelter<0:
			plan.lead = u
		plan.count += 1
		plan.pressure += u.suppression
		if u.tracked and field.intel.observed(u.team,u.tracked) and u.tracked.deployed() and u.tracked.team!=u.team:
			if not plan.threat or u.position.distance_squared_to(u.tracked.position)<u.position.distance_squared_to(plan.threat.position):
				plan.threat = u.tracked
	secure(field)
	_assign_objectives(field)
	squad_us += Time.get_ticks_usec()-before

# One local security squad per captured point while there is a maneuver element.
# A lone mobile squad can move on because uncontested ownership persists.
func secure(field) -> void:
	var mobile := [0,0]
	for plan in plans.values():
		plan.weak = plan.ready*2<plan.available or plan.pressure>.35*plan.count
		if plan.available and not plan.weak:
			mobile[plan.lead.team] += 1
	for point in field.objectives.objectives:
		var side: int = point.owner
		if side<0 or field.operation.retreat[side]:
			continue
		var approach: Vector3 = field.red_spawn if side==0 else field.blue_spawn
		var nearest := 90.
		for report in field.intel.contacts[side].values():
			var p: Vector3 = field.intel.B.vec(report.p)
			var distance: float = point.position.distance_to(p)
			if report.confidence>=.4 and distance<nearest:
				nearest = distance
				approach = p
		var advance := can_advance(field,side)
		var guarded := false
		var local_radius: float = field.objectives.capture_radius+POST_MARGIN
		for plan in plans.values():
			var lead: TacticalUnit = plan.lead
			if lead.team!=side or plan.has("post") or not plan.available:
				continue
			var distance: float = lead.position.distance_to(point.position)
			var support: bool = nearest<90. and distance<65. and not plan.weak
			if distance>local_radius and not support:
				continue
			if advance and not plan.weak and not support and (mobile[side]<=1 or guarded):
				continue
			plan.post = point.position
			plan.approach = approach
			plan.order = "Regroup" if plan.weak else ("Support" if distance>local_radius else "Defend")
			guarded = true
			if not plan.weak:
				mobile[side] -= 1

func can_advance(field, side: int) -> bool:
	return field.operation.orders[side]=="Advance" and field.objectives.objectives.any(func(o): return o.owner!=side)

func free_post(field, u, p: Vector3) -> bool:
	for report in field.intel.contacts[u.team].values():
		if report.state=="observed" and not Entry.separated(p,field.intel.B.vec(report.p),u.kind,report.kind,5.):
			return false
	for other in field.units:
		if other==u or other.team!=u.team or not other.deployed():
			continue
		if not Entry.separated(p,other.position,u.kind,other.kind,5.):
			return false
		if other.path_index<other.path.size() and not Entry.separated(p,other.move_goal,u.kind,other.kind,5.):
			return false
	return Entry.clear(field,p,u.kind)

## Explicit player order. Uses existing authored outdoor cover features; it
## does not add armor, change stances, or alter legacy garrison reservations.
func find_cover_for_selection(field) -> int:
	if field.ended or field.orders.actor or field.selected.is_empty():
		return 0
	var selected: Array = field.selected.duplicate()
	selected.sort_custom(func(a: TacticalUnit,b: TacticalUnit) -> bool: return a.tactical_id<b.tactical_id)
	var sent := 0
	for u: TacticalUnit in selected:
		if u.team!=0 or u.kind!="infantry" or u.possessed or u.seated or u.shelter>=0 or not u.deployed():
			continue
		if _send_to_cover(field,u):
			sent += 1
	field.feedback = "Find Cover / %d assigned" % sent if sent else "Find Cover / No reachable free positions"
	return sent

func _send_to_cover(field, u: TacticalUnit) -> bool:
	var nav = field.navigation
	var grid: AStarGrid2D = nav.grids.get("infantry")
	if not grid or not field.terrain_services:
		return false
	var start: Vector2i = nav.to_cell(u.global_position)
	if not grid.region.has_point(start) or grid.is_point_solid(start):
		return false
	var candidates: Dictionary = {}
	const RANGE_SQ := 22. * 22.
	for i in field.terrain_services.cover_features.size():
		var feature: Dictionary = field.terrain_services.cover_features[i]
		var center: Vector3 = feature.position
		var range_m: float = clampf(float(feature.get("influence",7.)),1.,12.)
		var offset := center-u.position
		offset.y = 0.
		if offset.length_squared() > pow(22.+range_m,2.):
			continue
		for index in 8:
			var offset_point := center+Vector3.RIGHT.rotated(Vector3.UP,TAU*index/8.)*maxf(.8,range_m-1.)
			var key: Vector2i = nav.to_cell(offset_point)
			if not grid.region.has_point(key) or grid.is_point_solid(key):
				continue
			var world: Vector3 = nav.to_world(key)
			var distance := Vector2(world.x-u.position.x,world.z-u.position.z).length_squared()
			var feature_distance := Vector2(world.x-center.x,world.z-center.z).length_squared()
			if distance>RANGE_SQ or feature_distance>range_m*range_m or feature_distance<.8*.8:
				continue
			var score := distance+12.*float(feature.get("damage_factor",.7))
			if not candidates.has(key) or candidates[key].score>score:
				candidates[key] = {"cell":key,"point":world,"score":score}
	var ranked: Array = candidates.values()
	ranked.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
		if a.score!=b.score:
			return a.score<b.score
		var left: Vector2i = a.cell
		var right: Vector2i = b.cell
		return left.x<right.x or (left.x==right.x and left.y<right.y))
	var route_checks := 0
	for row: Dictionary in ranked:
		var destination: Vector3 = row.point
		destination.y = field.terrain_height_at(destination)
		if not free_post(field,u,destination):
			continue
		if row.cell==start and u.position.distance_squared_to(destination)<1.:
			# Already in a suitable place. Don't spend a route or change intent.
			return false
		route_checks += 1
		var path: Array[Vector3] = nav.route(u.global_position,destination,u.kind)
		if (not path.is_empty() and nav.to_cell(path[-1])==row.cell) or row.cell==start:
			if path.is_empty():
				path.append(destination)
			else:
				path[-1] = destination
			path = nav.reserve_route(u.tactical_id,path,u.speed,field.time_elapsed)
			u.intent = destination
			u.task = "Find Cover"
			u.order_move(path,false)
			return true
		if route_checks>=4:
			break
	return false

func defensive_position(field, u, center: Vector3, approach: Vector3, anchor := true) -> Vector3:
	var nav = field.navigation
	var grid: AStarGrid2D = nav.grids[u.kind]
	var base: Vector3 = field.blue_spawn if u.team==0 else field.red_spawn
	var front := (approach-center).slide(Vector3.UP).normalized()
	var best: Vector3 = u.position
	var score := -INF
	# Leaders and assisted soldiers stay inside the capture radius. The
	# rest can screen beyond it, with a passable step toward friendly lines.
	var inner: float = field.objectives.capture_radius-u.arrival_tolerance
	var outer := inner if anchor else inner+8.
	for i in 16:
		var angle := TAU*i/16.
		var cell: Vector2i = nav.to_cell(center+Vector3.RIGHT.rotated(Vector3.UP,angle)*(inner*.65 if i%2 else outer*.9))
		var p: Vector3 = nav.to_world(cell)
		p.y = field.terrain_height_at(p)
		var radius := p.distance_to(center)
		if radius<5. or radius>outer or grid.is_point_solid(cell):
			continue
		var rear: Vector2i = nav.to_cell(p+p.direction_to(base)*nav.cell_size)
		if grid.is_point_solid(rear) or grid.is_point_solid(Vector2i(cell.x,rear.y)) or grid.is_point_solid(Vector2i(rear.x,cell.y)):
			continue
		if not free_post(field,u,p):
			continue
		var value := 12.*(1.-float(field.target_cover_accuracy_multiplier(p,approach)))
		value += (p-center).normalized().dot(front)+clampf(p.y-center.y,-2.,2.)
		if field.terrain_height_at(p+front*9.)<=p.y+1.4 and not field.intel.obscure(p,p+front*18.):
			value += 1.
		value -= risks[u.team].get(cell,1.)+risks[u.team].get(rear,1.)*.5
		value -= .06*p.distance_to(u.position)
		if p.distance_to(u.position)<2.5:
			value += 2.
		if value>score:
			score = value
			best = p
	return best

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
	# Test a low silhouette and an exposed firing stance against a known bearing.
	for row in field.damage.craters.values():
		var pit := Vector3(row.p[0],0,row.p[2])
		var gap := Vector2(pit.x-u.position.x,pit.z-u.position.z).length()
		if gap>=best or not threat.is_finite():
			continue
		pit.y = field.terrain_height_at(pit)
		var grid: AStarGrid2D = field.navigation.grids.infantry
		var away := (pit-threat).normalized()
		if grid.is_point_solid(field.navigation.to_cell(pit)) or grid.is_point_solid(field.navigation.to_cell(pit+away*4.)):
			continue
		if cover_claims.get(pit,0)>0 or field.neighborhood.candidates(pit,2.,[]).any(func(other):return other!=u and other.team==u.team and other.position.distance_squared_to(pit)<2.):
			continue
		var high := threat+Vector3.UP*1.55
		var relief = field.terrain_services.relief
		if relief.blocked(pit+Vector3.UP*.58,high) and not relief.blocked(pit+Vector3.UP*1.72,high):
			chosen = pit
			goal = pit
			best = gap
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
	var lead: TacticalUnit = plan.get("free_lead") if plan and not u.intent.is_finite() and plan.goal.is_finite() else null
	if lead==null:
		lead = plan.lead if plan else leader(field,u)
	if plan and plan.pressure>0.55*plan.count and not u.tracked:
		return lead.position+(base-lead.position).normalized()*7
	if lead!=u and lead.shelter<0 and lead.position.distance_to(u.position)>12:
		return lead.position+Vector3.BACK.rotated(Vector3.UP,u.tactical_id*TAU/7)*4
	var goal := base
	u.task = "Screen" if u.kind=="infantry" else "Overwatch"
	var weakest := 1.0
	for unit in (field.units if u.kind=="vehicle" else []):
		if unit.team==u.team and unit.deployed() and unit.kind=="infantry" and unit.position.distance_squared_to(u.position)<625:
			weakest = minf(weakest,unit.hp/unit.max_hp)
	if u.kind=="vehicle" and weakest<0.5 and u.tracked and u.tracked.deployed():
		return u.position
	if plan and not u.intent.is_finite() and plan.goal.is_finite():
		goal = plan.goal
	else:
		goal = objective(field,lead,base)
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

# Stable ordering means selection/reinforcement enumeration cannot bias allocation.
# Occupancy is an advisory cost, not a hard cap; a distant point must still earn
# the detour. No extra pathfinding jobs are submitted by this allocator.
func _assign_objectives(field) -> void:
	var next: Dictionary = {}
	var loads := [{},{}]
	var points: Array = field.objectives.objectives
	var keys := plans.keys()
	keys.sort_custom(_squad_before)
	var advances := [can_advance(field,0),can_advance(field,1)]
	for key: Vector2i in keys:
		var plan: Dictionary = plans[key]
		var lead: TacticalUnit = plan.free_lead
		if lead==null or plan.has("post") or field.operation.retreat[key.x]:
			continue
		var base: Vector3 = field.blue_spawn if key.x==0 else field.red_spawn
		var previous: int = objective_claims.get(key,-1)
		var best := -1
		var best_score := INF
		for index in points.size():
			var point: Dictionary = points[index]
			if advances[key.x] and point.owner==key.x:
				continue
			var cost := _objective_cost(field,lead,base,point)
			cost += OBJECTIVE_LOAD_COST*mini(loads[key.x].get(index,0),OBJECTIVE_LOAD_CAP)
			if index==previous:
				cost -= OBJECTIVE_SWITCH_MARGIN
			if cost<best_score:
				best_score = cost
				best = index
		if best>=0:
			loads[key.x][best] = int(loads[key.x].get(best,0))+1
			next[key] = best
			plan.goal = points[best].position
	objective_claims = next

func _objective_cost(field, lead: TacticalUnit, base: Vector3, point: Dictionary) -> float:
	var cost: float = lead.position.distance_to(point.position)
	if field.operation.orders[lead.team]!="Advance":
		cost += point.position.distance_to(base)*.85
		if point.owner==lead.team:
			cost -= 75.
	if point.owner>=0 and point.owner!=lead.team:
		cost -= 14.
	return cost

func objective(field, lead: TacticalUnit, base: Vector3) -> Vector3:
	var goal := base
	var score := INF
	var advance := can_advance(field,lead.team)
	for point in field.objectives.objectives:
		if advance and point.owner==lead.team:
			continue
		var cost := _objective_cost(field,lead,base,point)
		if cost<score:
			goal = point.position
			score = cost
	return goal

func advance(field, slices := 1) -> void:
	var start := Time.get_ticks_usec()
	coordinate(field)
	recovery.begin_slice()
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
		var follow: bool = unit.task!="Hold" and field.orders.actor!=null and field.orders.follow and unit.team==0 and unit.kind=="infantry" and not unit.kit.detached and unit.kit.squad==field.orders.actor.kit.squad
		if not automatic and not follow:
			continue
		var own_motion: bool = recovery.eligible(field,unit,follow)
		if not own_motion and not unit.auto_route.is_empty():
			unit.auto_route.clear()
		if unit.team==0 and own_motion and unit.target==null and not unit.auto_route.is_empty() and recovery.pending(field,unit):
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
		if unit.team==1 and own_motion and unit.target==null and not unit.auto_route.is_empty() and recovery.pending(field,unit):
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
		var tolerance := 2.5 if unit.task in ["Defend","Regroup","Support"] else 5.
		if unit.position.distance_to(goal)<=tolerance:
			continue
		var before := Time.get_ticks_usec()
		if own_motion:
			recovery.dispatch(field,unit,goal,unit.suppression<0.48,false)
			navigation_us += Time.get_ticks_usec()-before
			decisions += 1
			continue
		var path: Array[Vector3] = field.replan_unit_route(unit.position,goal,unit.kind,unit.tactical_id)
		navigation_us += Time.get_ticks_usec()-before
		if not path.is_empty():
			unit.order_move(path,unit.suppression<0.48)
		decisions += 1
	route_slice = (route_slice+1)%slices
	if route_slice==0:
		cohort = (cohort+1)%4
	elapsed_us += Time.get_ticks_usec()-start
