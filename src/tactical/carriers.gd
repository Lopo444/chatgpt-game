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

static func unload(field, truck: TacticalUnit, emergency := false) -> int:
	var total := 0
	for u in field.units:
		if u.carrier!=truck.tactical_id:
			continue
		var p := exit_point(field,truck,u.tactical_id)
		if p==Vector3.INF:
			if not emergency:
				continue
			p = truck.position
		u.carrier = 0
		u.pending_motion = 0
		u.retry_motion = 0
		u.scan_wait = 0
		u.position = p
		u.move_goal = p
		u.collision_layer = 2 if u.team==0 else 4
		u.collision_mask = 7
		u.show()
		if u.presentation and not emergency and field.is_inside_tree():
			u.presentation.emerge(u.presentation.global_basis.inverse()*(truck.position-p))
		if emergency:
			u.suppression = 1
			u.take_hit(truck.kit.spec.shock,Vector3.ZERO,false)
		total += 1
	return total

static func supply(field, truck: TacticalUnit) -> int:
	var total := 0
	for u in field.units:
		if truck.cargo<=0:
			break
		if u.team!=truck.team or u.kind!="infantry" or not u.alive or u.shelter>=0:
			continue
		if u.carrier!=truck.tactical_id and (u.carrier!=0 or u.position.distance_to(truck.position)>truck.kit.spec.radius or not u._clear_line(truck,field.obstacles)):
			continue
		var pool: Array = u.kit.pools.service_rifle
		var amount := mini(truck.cargo,int(preload("res://src/tactical/loadout.gd").data.weapons.service_rifle.reserve)-int(pool[1]))
		pool[1] += amount
		truck.cargo -= amount
		total += amount
		if pool[0]==0 and u.kit.slot==0:
			u.kit.reload_weapon()
	return total

static func valid(rows: Array, counters: Array, booked: Dictionary, blue: int, red_end: int) -> bool:
	var loads := {}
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
		loads[j] = loads.get(j,0)+1
		if loads[j]>specs[counters[j].item].get("seats",0):
			return false
	return true
