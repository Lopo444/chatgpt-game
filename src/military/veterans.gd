extends RefCounted
## Persistent grouped counters. Equipment totals remain on the formation.
const Medical = preload("res://src/tactical/triage.gd")
const Kit = preload("res://src/tactical/loadout.gd")
const B = preload("res://src/tactical/ballistics.gd")

static func capture(u, amount: int) -> Dictionary:
	var kit: Dictionary = u.kit.snapshot()
	if kit.has("vehicle"):
		# Riders remain members of their original formation, never virtual crew.
		kit.vehicle.speed = 0.
		for i in kit.vehicle.crew.size():
			if kit.vehicle.crew[i]>0:
				kit.vehicle.crew[i] = 0
	return {"id":u.identity,"amount":amount,"item":u.kit.item,"kit":kit,"medical":u.medical.duplicate(),
		"hp":u.hp,"cargo":u.cargo,"reactive":u.reactive}

static func issue(u, row: Dictionary) -> void:
	var facing: float = u.kit.facing
	var squad: int = u.kit.squad
	u.identity = row.id
	u.kit.restore(row.kit)
	u.kit.facing = facing
	u.kit.squad = squad
	u.kit.detached = false
	if u.kit.vehicle:
		u.kit.vehicle.yaw = facing
		u.prior_losses = u.kit.vehicle.losses
	u.apply_weapon()
	u.hp = minf(u.max_hp,row.hp)
	u.cargo = int(row.cargo)
	u.reactive = row.reactive
	u.medical = row.medical.duplicate()
	if u.medical.state=="evacuated":
		u.medical.state = "stable"
	if u.medical.state in ["stable","down"]:
		u.show_casualty()
		u.collision_layer = 0
		u.collision_mask = 0

static func valid(groups: Dictionary) -> bool:
	var seen := {}
	for g in groups.values():
		if not g.get("veterans",[]) is Array:
			return false
		var stock: Dictionary = g.equipment.duplicate()
		for r in g.get("veterans",[]):
			if not r is Dictionary or not r.get("id") is String or r.id=="" or seen.has(r.id):
				return false
			seen[r.id] = true
			if not stock.has(r.get("item")) or not GameState.Forces.whole(r.get("amount")) or r.amount<1 or r.amount>stock[r.item]:
				return false
			stock[r.item] -= r.amount
			if not Kit.valid(r.get("kit"),r.item) or not Medical.valid(r.get("medical")) or not r.get("reactive") is bool:
				return false
			if not B.number(r.get("hp")) or r.hp<=0 or not GameState.Forces.whole(r.get("cargo")) or r.cargo>Kit.data.profiles[r.item].get("cargo",0):
				return false
	return true

# Transfer intact cohorts first. Never copy a partially used kit to both halves.
static func divide(g: Dictionary, half: Dictionary) -> void:
	var kept := []
	half.veterans = []
	var left: Dictionary = g.equipment.duplicate()
	for row in g.get("veterans",[]):
		if left[row.item]>=row.amount:
			kept.append(row)
			left[row.item] -= row.amount
		else:
			half.veterans.append(row)
			if left[row.item]>0:
				half.equipment[row.item] += left[row.item]
				g.equipment[row.item] -= left[row.item]
				left[row.item] = 0
	g.veterans = kept
