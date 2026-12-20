extends RefCounted
## Stage proposals only. Call on the physics tick and revalidate a
## proposal's actor and free ground before assigning actual movement.
## Never moves a pawn, acquires a door lease or grants building cover.

static func propose(profile, pawns: Array[TacticalUnit]) -> Dictionary:
	if not Engine.is_in_physics_frame() or not is_instance_valid(profile) or profile.retired 			or not is_instance_valid(profile.stock) or not is_instance_valid(profile.shell) 			or not profile.stock.global_transform.is_equal_approx(profile.certified_transform):
		return {}
	var sorted: Array[TacticalUnit] = pawns.duplicate()
	var seen := {}
	for actor in sorted:
		if not is_instance_valid(actor) or not actor.deployed() or actor.team!=0 or actor.kind!="infantry" 				or actor.possessed or actor.shelter>=0 or profile.overlaps_stock(actor) or seen.has(actor.tactical_id):
			return {}
		seen[actor.tactical_id] = true
	sorted.sort_custom(func(a: TacticalUnit,b: TacticalUnit) -> bool: return a.tactical_id<b.tactical_id)
	var footprints := PackedVector3Array()
	var places := {}
	var wait := PackedInt64Array()
	for actor in sorted:
		var point: Vector3 = profile.find_yard(actor,footprints,true)
		if not point.is_finite():
			wait.append(actor.tactical_id)
			continue
		footprints.append(point)
		places[actor.tactical_id] = {"body_instance":actor.get_instance_id(),"position":point}
	return {"places":places,"unassigned":wait}

static func identity_matches(actor: TacticalUnit, proposal: Dictionary) -> bool:
	return is_instance_valid(actor) and actor.deployed() and not actor.possessed and actor.shelter<0 		and actor.get_instance_id()==proposal.get("body_instance",0) and proposal.get("position") is Vector3 		and proposal.position.is_finite()
