extends RefCounted
## A passenger remains in the original roster. Only its carrier ID is saved.
static func count(field, truck: TacticalUnit) -> int:
	var total := 0
	for u in field.units:
		if u.carrier == truck.tactical_id:
			total += 1
	return total

static func mount(field, u: TacticalUnit, truck: TacticalUnit) -> void:
	field.release_route_reservation(u.tactical_id)
	u.order_move([],false)
	u.carrier = truck.tactical_id
	u.velocity = Vector3.ZERO
	u.position = truck.position
	u.move_goal = u.position
	u.collision_layer = 0
	u.collision_mask = 0
	u.select(false)
	field.selected.erase(u)
	u.hide()

static func seat(field, truck: TacticalUnit, slot: int) -> String:
	var state = truck.kit.vehicle
	if not truck.alive or truck.velocity.length_squared()>.01 or field.ended:
		return "Stop before changing crew"
	if slot<0 or slot>=state.crew.size():
		return "Invalid position"
	var role: String = state.spec.stations[slot]
	if state.crew[slot]>0:
		return role+" dismounted" if unload(field,truck,false,state.crew[slot]) else "Exit blocked"
	if state.crew[slot]<0:
		state.crew[slot] = 0
		return role+" off duty"
	if state.losses & (1<<slot):
		return role+" lost / N to replace"
	state.crew[slot] = -slot-1
	return role+" on duty"

static func assign(field, truck: TacticalUnit) -> String:
	var state = truck.kit.vehicle
	if not truck.alive or truck.velocity.length_squared()>.01 or field.ended:
		return "Stop before boarding"
	var slot: int = state.crew.find(0)
	if slot<0:
		slot = state.crew.find_custom(func(id):return id<0)
	if slot<0:
		return "All stations assigned"
	var candidate: TacticalUnit
	var closest: float = state.spec.radius
	for u in field.units:
		if not u.deployed() or u.kind!="infantry" or u.team!=truck.team or u.possessed or u.shelter>=0:
			continue
		var gap: float = u.position.distance_to(truck.position)
		if gap<closest and u._clear_line(truck,field.obstacles):
			closest = gap
			candidate = u
	if not candidate:
		return "Bring infantry within 9 m"
	state.cover_open = true
	if closest>4.8:
		var goal := truck.position+truck.position.direction_to(candidate.position)*2.9
		if field.terrain_movement_multiplier(goal,"infantry")<=0:
			return "Approach blocked"
		field.release_route_reservation(candidate.tactical_id)
		var approach: Array[Vector3] = [goal]
		candidate.order_move(approach)
		return "Approaching / press N at hull"
	state.crew[slot] = candidate.tactical_id
	var start := candidate.position
	mount(field,candidate,truck)
	if candidate.presentation and DisplayServer.get_name()!="headless":
		candidate.presentation.board_from(start-truck.position)
	return "%s aboard / #%d" % [state.spec.stations[slot],candidate.tactical_id]

static func board(field, truck: TacticalUnit) -> int:
	var seats := int(truck.kit.spec.get("seats",0))-count(field,truck)
	var total := 0
	for u in field.units:
		if seats<=0:
			break
		if not u.deployed() or u.kind!="infantry" or u.team!=truck.team or u.possessed or u.shelter>=0:
			continue
		if u.position.distance_to(truck.position)>truck.kit.spec.radius or not u._clear_line(truck,field.obstacles):
			continue
		mount(field,u,truck)
		total += 1
		seats -= 1
	return total

static func exit_point(field, truck: TacticalUnit, id: int) -> Vector3:
	for i in 32:
		var p := truck.position+Vector3.BACK.rotated(Vector3.UP,(i+id*3)*TAU/16)*(5 if i<16 else 8)
		if maxf(absf(p.x),absf(p.z))>field.battlefield_half-2:
			continue
		if field.terrain_movement_multiplier(p,"infantry")<=0:
			continue
		p.y = field.terrain_height_at(p)+0.08
		var blocked := false
		for obj in field.obstacles:
			if not obj.get("destroyed",false) and p.distance_to(obj.position)<obj.radius+1:
				blocked = true
				break
		if not blocked:
			for other in field.units:
				if other.deployed() and p.distance_to(other.position)<(3 if other.kind=="vehicle" else 1.6):
					blocked = true
					break
		if not blocked:
			return p
	return Vector3.INF

static func unload(field, truck: TacticalUnit, emergency := false, only := 0) -> int:
	var tank: bool = truck.kit.vehicle.tracked
	if tank and not emergency and truck.velocity.length_squared()>.01:
		return 0
	var total := 0
	for u in field.units:
		if u.carrier!=truck.tactical_id or (only and u.tactical_id!=only):
			continue
		var p := exit_point(field,truck,u.tactical_id)
		if p==Vector3.INF:
			if not emergency:
				continue
			p = truck.position
		if tank:
			var station: int = truck.kit.vehicle.crew.find(u.tactical_id)
			if station>=0:
				truck.kit.vehicle.crew[station] = 0
			truck.kit.vehicle.cover_open = true
		u.carrier = 0
		u.pending_motion = 0
		u.retry_motion = 0
		u.scan_wait = 0
		u.position = p
		u.move_goal = p
		u.collision_layer = 2 if u.team==0 else 4
		u.collision_mask = 7
		if u.presentation:
			u.presentation.end_boarding()
		if u.medical.state=="evacuated":
			u.medical.state = "stable"
			u.collision_layer = 0
			u.collision_mask = 0
			u.show_casualty()
		u.visible = u.team==0 or field.intel.observed(0,u)
		if u.presentation and not emergency and field.is_inside_tree():
			u.presentation.emerge(u.presentation.global_basis.inverse()*(truck.position-p))
		if emergency:
			u.suppression = 1
			u.take_hit(truck.kit.vehicle.spec.shock if tank else truck.kit.spec.shock,Vector3.ZERO,false)
		total += 1
	return total

static func supply(field, truck: TacticalUnit) -> int:
	var total := 0
	for u in field.units:
		if truck.cargo<=0:
			break
		if u==truck or u.team!=truck.team or not u.alive or u.exited or u.abandoned or u.shelter>=0:
			continue
		if u.carrier!=truck.tactical_id and (u.carrier!=0 or u.position.distance_to(truck.position)>truck.kit.spec.radius or not u._clear_line(truck,field.obstacles)):
			continue
		for weapon in u.kit.spec.arms:
			var pool: Array = u.kit.pools[weapon]
			var spec: Dictionary = u.Kit.data.weapons[weapon]
			var price: int = field.ballistics.rules.transfer[spec.ammo]
			var amount := mini(int(truck.cargo/price),int(spec.reserve)-int(pool[1]))
			pool[1] += amount
			truck.cargo -= amount*price
			total += amount
			if pool[0]==0 and u.kit.spec.arms[u.kit.slot]==weapon:
				u.kit.reload_weapon()
	return total

static func valid(rows: Array, counters: Array, booked: Dictionary, blue: int, red_end: int) -> bool:
	var loads := {}
	var stations := {}
	for index in rows.size():
		if counters[index].item!="main_battle_tank":
			continue
		var machine = rows[index].get("kit",{}).get("vehicle",{})
		for seat_id in machine.get("crew",[]):
			if seat_id<=0:
				continue
			var rider := int(seat_id)-1
			if rider>=rows.size() or stations.has(rider) or rows[rider].get("carrier",0)!=index+1:
				return false
			stations[rider] = index
	var specs: Dictionary = preload("res://src/tactical/loadout.gd").data.profiles
	for i in rows.size():
		var row: Dictionary = rows[i]
		var id = row.get("carrier",0)
		var stock = row.get("cargo",0)
		if not GameState.Forces.whole(stock) or stock>specs[counters[i].item].get("cargo",0) or not GameState.Forces.whole(id) or id>rows.size():
			return false
		if id==0:
			continue
		var j := int(id)-1
		if (i>=blue and i<red_end)!=(j>=blue and j<red_end) or rows[j].hp<=0 or row.hp<=0:
			return false
		if counters[i].kind!="infantry" or booked.has(i) or row.get("inside",false) or row.target!=-1 or not row.path.is_empty():
			return false
		if counters[j].item=="main_battle_tank":
			if stations.get(i,-1)!=j:
				return false
			continue
		loads[j] = loads.get(j,0)+1
		if loads[j]>specs[counters[j].item].get("seats",0):
			return false
	return true
