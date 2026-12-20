extends "res://tests/live_estate_native_controller_test.gd"

const CLEAR := preload("res://src/tactical/generation/structure_traversal_clearance.gd")
const POINTS := preload("res://src/tactical/generation/estate_traversal_points.gd")
const ROOM_CAPACITY := preload("res://src/tactical/generation/indoor_route_capacity.gd")

func check_estate_hits(field, trial, opened: bool) -> void:
	super.check_estate_hits(field,trial,opened)
	var top := NAN
	var table: CollisionShape3D
	for node in trial.shell.get_children():
		if node is CollisionShape3D:
			if node.get_meta("role","")=="floor":
				top = node.position.y+node.shape.size.y*.5
			if str(node.get_meta("id","")).ends_with(":table:top"):
				table = node
	var capsule_node: CollisionShape3D
	for node in actor.get_children():
		if node is CollisionShape3D and node.shape is CapsuleShape3D:
			capsule_node = node
			break
	check(is_finite(top) and is_instance_valid(table) and is_instance_valid(capsule_node),
		"Uses real estate furnishing, floor datum, and the walking unit's real capsule")
	if not is_finite(top) or not table or not capsule_node:
		return
	var front: float = trial.profile_size().z*.5
	var pose: Transform3D = trial.stock.global_transform
	var capsule := capsule_node.shape as CapsuleShape3D
	var offset := capsule_node.position
	var mask: int = 1|2|4|ESTATE.LAYER
	var omit: Array[RID] = [trial.stock.get_rid(),actor.get_rid()]
	var space: PhysicsDirectSpaceState3D = trial.shell.get_world_3d().direct_space_state
	var sill := PackedVector3Array([pose*Vector3(0,top,front+.13),pose*Vector3(0,top,front-.70)])
	var sill_clear := CLEAR.can_traverse(space,sill,capsule,offset,mask,omit)
	check(sill_clear==opened,"RTS capsule query follows actual estate leaf state")
	print("Estate RTS preflight door_open=",opened," swept_center=",sill_clear)
	if not opened:
		return
	var p: Vector3 = table.position
	var into_table := PackedVector3Array([pose*Vector3(0,top,p.z),pose*Vector3(p.x,top,p.z)])
	check(not CLEAR.can_traverse(space,into_table,capsule,offset,mask,omit),"Physical furniture blocks the proposed route")
	var size: Vector3 = trial.profile_size()
	var lot := Vector2(trial.stock.position.x,trial.stock.position.z)
	var layout := ESTATE.ROOM.furnish(Vector2(size.x,size.z),ESTATE.SEED,lot)
	var rows := POINTS.build(layout,"estate-69",size,top,true)
	check(POINTS.build(layout,"estate-69",size,top,false).is_empty(),"Unregistered plans yield no traversal descriptor")
	var clear := 0
	var provisioned: Array[Dictionary] = []
	for row in rows:
		var route := POINTS.world_route(row.local_route,pose)
		if CLEAR.can_traverse(space,route,capsule,offset,mask,omit):
			route.reverse()
			if CLEAR.can_traverse(space,route,capsule,offset,mask,omit):
				clear += 1
				var local := PackedVector2Array()
				for waypoint_3d: Vector3 in row.local_route:
					local.append(Vector2(waypoint_3d.x,waypoint_3d.z))
				provisioned.append({"id":row.slot.id,"route":local})
	check(clear>0,"At least one authored candidate is reachable in both directions on the real fitted estate")
	print("Estate RTS preflight bidirectional_candidates=",clear," of ",rows.size())
	var occupancy := ROOM_CAPACITY.new()
	var squad: Array[Dictionary] = []
	for attempt in range(1,6):
		squad.append({"actor_id":attempt,"routes":provisioned,"radius":capsule.radius})
	var allocation := occupancy.reserve_group(squad)
	check(allocation.assigned.size()>=2,"At least two independent estate positions leave every booked exit clear")
	check(allocation.assigned.size()+allocation.waiting.size()==squad.size(),"Overflow remains queued outside the audited room")
	if not allocation.assigned.is_empty():
		check(occupancy.release(1) and not occupancy.reserve(99,provisioned,capsule.radius).is_empty(),
			"Leaving the estate makes room on a certified path")
	var waiting_feet := PackedVector3Array()
	for waiting_id in allocation.waiting:
		var spot: Vector3 = trial.find_yard(actor,waiting_feet,true)
		if not spot.is_finite():
			continue
		var stage_local: Vector3 = trial.stock.to_local(spot)
		check(absf(stage_local.x)>1.26 and stage_local.z>front+2.8,"Overflow waits away from the shared door aisle")
		waiting_feet.append(spot)
	check(waiting_feet.size()==allocation.waiting.size(),"Overflow has independently clear outdoor standing positions")
	if waiting_feet.size()>1:
		check(waiting_feet[0].distance_to(waiting_feet[1])>1.13,"Outdoor waiting positions do not overlap")
	print("Estate safe overflow stages=",waiting_feet.size())
	var actual: Array[TacticalUnit] = []
	for pawn: TacticalUnit in field.units:
		if pawn!=actor and pawn.team==0 and pawn.kind=="infantry" and pawn.deployed() and pawn.shelter<0:
			actual.append(pawn)
			if actual.size()==allocation.waiting.size():
				break
	check(actual.size()==allocation.waiting.size(),"One actual available actor per overflowing position")
	if actual.size()==allocation.waiting.size() and not actual.is_empty():
		var first_pose := actual[0].global_transform
		var plan := preload("res://src/tactical/generation/estate_overflow_staging.gd")
		var staged := plan.propose(trial,actual)
		actual.reverse()
		var reverse := plan.propose(trial,actual)
		check(staged==reverse and staged.get("places",{}).size()==actual.size(),
			"World-space staging matches across selection order")
		var original := actual[-1]
		if not staged.get("places",{}).is_empty() and staged.places.has(original.tactical_id):
			var proposal: Dictionary = staged.places[original.tactical_id]
			check(plan.identity_matches(original,proposal) and not plan.identity_matches(actual[0],proposal)
				and original.global_transform==first_pose,"Proposal identity is strict and does not move a pawn")
		print("Estate actor-bound overflow places=",staged.get("places",{}).size())
	print("Estate squad room fit: assigned=",allocation.assigned.size()," queued=",allocation.waiting.size(),
		" from ",provisioned.size()," preflighted routes")
