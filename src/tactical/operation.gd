extends RefCounted
## Operational decisions use own strength and the faction's reports. Only the
## referee (resolution) inspects the real survival state of both teams.
const B = preload("res://src/tactical/ballistics.gd")
var automatic := false
var orders := ["Advance","Advance"]
var retreat := [false,false]
var reviews := [0,0]
var next := 0.
var route_due := 0.
var reason := ""
var pressure := [0.,0.]

func snapshot() -> Dictionary:
	return {"automatic":automatic,"orders":orders.duplicate(),"retreat":retreat.duplicate(),
		"reviews":reviews.duplicate(),"next":next,"route_due":route_due,"pressure":pressure.duplicate()}

func restore(row: Dictionary) -> void:
	if row.is_empty():
		return
	automatic = row.automatic
	orders = row.orders.duplicate()
	retreat = row.retreat.duplicate()
	reviews = row.reviews.duplicate()
	next = row.next
	route_due = row.route_due
	pressure = row.pressure.duplicate()

static func valid(row) -> bool:
	if not row is Dictionary or not row.get("automatic") is bool or not B.number(row.get("next")) or not B.number(row.get("route_due")):
		return false
	for k in ["orders","retreat","reviews","pressure"]:
		if not row.get(k) is Array or row[k].size()!=2:
			return false
	for i in 2:
		if not row.retreat[i] is bool or not row.orders[i] is String or not B.number(row.reviews[i]) or not B.number(row.pressure[i]):
			return false
	return true

func assess(f, side: int) -> void:
	if retreat[side]:
		return
	var medical := 0
	var reserve := 0
	var own := 0.
	var support := 0.
	var can_resupply := false
	var losses := 0
	var defense := 0
	var incoming := 0
	var threat := 0.
	for u in f.units:
		if u.team!=side:
			continue
		if not u.alive:
			losses += 1
			continue
		if not u.deployed():
			continue
		var rounds := 0
		for pool in u.kit.pools.values():
			rounds += int(pool[0]+pool[1])
		if u.kind=="infantry" and u.medical.dressings>0:
			medical += 1
		if u.cargo>0:
			support += .4
		if u.seated:
			defense += 1
		if u.kit.jammed() or (u.kit.vehicle and not u.kit.vehicle.available(1)):
			continue
		if not rounds:
			if not can_resupply:
				for truck in f.neighborhood.neighbors(u.position):
					if truck!=u and truck.team==side and truck.deployed() and truck.cargo>=B.rules.transfer[u.kit.rule().ammo] and u.position.distance_to(truck.position)<=truck.kit.spec.get("radius",0):
						can_resupply = true
						break
			continue
		var weight := 2.5 if u.kind=="vehicle" else 1.
		own += weight*minf(1.,rounds/5.)*(.4+.6*u.hp/u.max_hp)*(1.-u.suppression*.35)
		if not u.kit.immobilized():
			reserve += 1
	for report in f.intel.contacts[side].values():
		threat += report.confidence*(2.5 if report.kind=="vehicle" else 1.)
	for point in f.objectives.objectives:
		if point.owner==side:
			defense += 1
	if side==0:
		for id in f.campaign.get("waves",{}):
			if id not in f.campaign.participants:
				incoming += 1
	pressure[side] = threat
	var risk := (threat+minf(losses*.12,threat*.3))/maxf(.25,own+defense*.4+support+incoming+medical*.04)
	var critical := (own==0. and not incoming and not can_resupply) or (risk>1.6 and threat>.7)
	reviews[side] = clampi(int(reviews[side])+(1 if critical else -1),0,4)
	orders[side] = "Request support" if critical and not incoming else ("Defend" if risk>1. or incoming>0 or reserve==0 else "Advance")
	if reviews[side]>=3 and f.time_elapsed>=12. and (side==1 or automatic):
		request(f,side)

func request(f, side: int) -> bool:
	if retreat[side] or f.ended:
		return false
	retreat[side] = true
	orders[side] = "Withdrawing"
	route_due = 0.
	if side==0:
		f.orders.leave()
	for u in f.units:
		if u.team==side and u.deployed():
			f.release_slot(u.tactical_id-1)
			u.target = null
			u.path.clear()
			u.move_goal = u.position
			u.attack_move = false
			u.task = "Exit"
	return true

func cancel(f) -> void:
	automatic = false
	if not retreat[0]:
		return
	retreat[0] = false
	reviews[0] = 0
	orders[0] = "Defend"
	for u in f.units:
		if u.team==0 and u.deployed() and u.task=="Exit":
			u.path.clear()
			u.path_index = 0
			u.move_goal = u.position
			u.task = "Hold"
			u.autonomy = 0

func exit_lane_busy(f, u) -> bool:
	if u.path.is_empty() or f.battlefield_half-absf(u.position.z)>39.:
		return false
	var last: Vector3 = u.path.back()
	for other in f.neighborhood.neighbors(u.position):
		# Keep the lower-ID occupant's path. Only the extra unit changes lanes.
		if other.tactical_id>=u.tactical_id or other.team!=u.team or not other.deployed() or other.task!="Exit" or other.path.is_empty():
			continue
		if other.position.distance_squared_to(u.position)<81. and absf(other.path.back().x-last.x)<3.:
			return true
	return false

func path_out(f, u, separate := false) -> Array[Vector3]:
	var sign_z := 1 if u.team==0 else -1
	var span: float = f.battlefield_half
	var side := 1 if u.tactical_id%2==0 else -1
	var offsets := [8*side,-8*side,16*side,-16*side,32*side,-32*side,0,64,-64] if separate else [0,8,-8,16,-16,32,-32,64,-64]
	for dx in offsets:
		var goal := Vector3(clampf(u.position.x+dx,7-span,span-7),0,sign_z*(span-6))
		var route: Array[Vector3] = f.replan_unit_route(u.position,goal,u.kind,u.tactical_id)
		if route and route.back().z*sign_z>=span-11:
			if separate and dx!=0 and absf(route.back().x-u.position.x)<3.:
				continue
			return route
	return []

func leave(f,u) -> void:
	u.exited = true
	u.hide()
	u.collision_layer = 0
	u.collision_mask = 0
	u.velocity = Vector3.ZERO
	f.release_route_reservation(u.tactical_id)
	f.selected.erase(u)
	for rider in f.units:
		if rider.carrier==u.tactical_id:
			rider.exited = true

func tick(f) -> void:
	if f.time_elapsed>=next:
		next = f.time_elapsed+4.
		for side in 2:
			assess(f,side)
	for u in f.units:
		if not retreat[u.team] or not u.deployed() or u.possessed:
			continue
		if u.position.z*(1 if u.team==0 else -1)>=f.battlefield_half-13.:
			leave(f,u)
			continue
		if f.time_elapsed<route_due:
			continue
		if u.kit.immobilized() or (u.kit.vehicle and not u.kit.vehicle.available(0)):
			if not u.kit.repair():
				f.Carriers.unload(f,u,true)
				f.damage.abandon(f,u)
			continue
		var shared_destination := exit_lane_busy(f,u)
		if u.path_index>=u.path.size() or u.stuck_seconds>1. or u.task!="Exit" or shared_destination:
			var route := path_out(f,u,shared_destination or u.stuck_seconds>1.)
			if route:
				u.order_move(route,false)
				u.task = "Exit"
			else:
				u.task = "Exit blocked"
	if f.time_elapsed>=route_due:
		route_due = f.time_elapsed+2.

func resolve(f) -> void:
	var present := [0,0]
	for u in f.units:
		if u.deployed():
			present[u.team] += 1
	if (present[0] and present[1]) or (present[0] and retreat[0]) or (present[1] and retreat[1]):
		return
	if not f.ballistics.pending.is_empty():
		return
	f.winner_team = -1 if present[0]==present[1] else (0 if present[0] else 1)
	reason = "Disengaged" if retreat.has(true) else "Combat ineffective"
	f.ended = true
