extends RefCounted
## Exact estate RTS tickets. Ownership and capsule binding only; the caller supplies movement.
const FLAG := "--estate-rts-entry-staging"
const PAIR_FLAG := "--estate-review-pair-ticket"
const ESTATE := preload("res://src/tactical/generation/estate_live_entry.gd")
const ROUTES := preload("res://src/tactical/generation/estate_traversal_points.gd")
const CLEARANCE := preload("res://src/tactical/generation/structure_traversal_clearance.gd")
const PORTAL := preload("res://src/tactical/generation/structure_portal_lease.gd")
const ROOM_CAPACITY := preload("res://src/tactical/generation/indoor_route_capacity.gd")
var portal := PORTAL.new()
var ticket: Dictionary = {}
var protected_holds: Array[Dictionary] = []

func stage(field, review_actor: TacticalUnit = null) -> bool:
	if not ticket.is_empty() or not Engine.is_in_physics_frame() or FLAG not in OS.get_cmdline_user_args() \
			or ESTATE.ESTATE_FURNISH_FLAG not in OS.get_cmdline_user_args() or not ESTATE.estate_eligible(field):
		return false
	if review_actor and PAIR_FLAG not in OS.get_cmdline_user_args():
		return false
	if not review_actor and field.selected.size()!=1:
		return false
	var actor := review_actor if review_actor else field.selected[0] as TacticalUnit
	var profile = field.live_cottage
	if not actor or not actor.deployed() or actor.possessed or actor.team!=0 or actor.kind!="infantry" \
			or actor.shelter>=0 or not is_instance_valid(profile) or profile.retired or not is_instance_valid(profile.stock) \
			or not is_instance_valid(profile.shell) or profile.stock.name!=ESTATE.ESTATE_NAME or profile.overlaps_stock(actor) \
			or not profile.stock.global_transform.is_equal_approx(profile.certified_transform) \
			or profile._leaves.size()!=2 or not is_instance_valid(profile._backing) or profile._backing.visible:
		return false
	for leaf in profile._leaves:
		if not is_instance_valid(leaf) or not leaf.is_open:
			return false
	var d: Vector3 = profile.profile_size()
	var p: Vector3 = profile.stock.to_local(actor.global_position)
	if absf(p.x)>.20 or p.z<d.z*.5+.58 or p.z>d.z*.5+(4.95 if review_actor else profile.profile_reach()+.22):
		return false
	var outside: Vector3 = profile.find_yard(actor)
	if not outside.is_finite():
		return false
	var datum := NAN
	var physical_furniture := 0
	for node in profile.shell.get_children():
		if node is CollisionShape3D and node.get_meta("role","")=="floor" and node.shape is BoxShape3D:
			datum=node.position.y+node.shape.size.y*.5
		if node is CollisionShape3D and node.get_meta("role","")=="prop" and not node.disabled:
			physical_furniture += 1
	var shapes := actor.find_children("*","CollisionShape3D",false,false)
	if not is_finite(datum) or shapes.size()!=1 or not shapes[0].shape is CapsuleShape3D:
		return false
	var capsule := shapes[0] as CollisionShape3D
	var room := ESTATE.ROOM.furnish(Vector2(d.x,d.z),ESTATE.SEED,Vector2(profile.stock.position.x,profile.stock.position.z))
	var furnishing := profile.shell.get_node_or_null("GeneratedEstateFurnishings") as MeshInstance3D
	if not furnishing or furnishing.get_meta("validated_plan","")!=room.get("id") or physical_furniture==0:
		return false
	var preflighted: Array[Dictionary] = []
	var world_by_id := {}
	for row: Dictionary in ROUTES.build(room,"estate-69",d,datum,true):
		var route := ROUTES.world_route(row.local_route,profile.stock.global_transform)
		if route.is_empty():
			continue
		var omit: Array[RID] = [actor.get_rid(),profile.stock.get_rid()]
		var space := actor.get_world_3d().direct_space_state
		# The approach floor is the separately certified native ramp, not a
		# straight chord through its slope. Probe occupancy on that approach,
		# and full solid clearance across the threshold and interior.
		var approach := PackedVector3Array([actor.global_position,route[0]])
		if not CLEARANCE.can_traverse(space,approach,capsule.shape,capsule.position,2|4,omit):
			continue
		if not CLEARANCE.can_traverse(space,route,capsule.shape,_standing_offset(capsule),
				actor.collision_mask|ESTATE.LAYER,omit):
			continue
		var local := PackedVector2Array()
		for waypoint_3d: Vector3 in row.local_route:
			local.append(Vector2(waypoint_3d.x,waypoint_3d.z))
		var key: String = row.slot.id
		preflighted.append({"id":key,"route":local})
		world_by_id[key] = route
	var model := ROOM_CAPACITY.new()
	var first := ""
	var first_hold: Dictionary = {}
	var geometry_fit := 0
	var actor_radius := (capsule.shape as CapsuleShape3D).radius
	for owned in protected_holds:
		var id: int = owned.actor_id
		var preserve: Array[Dictionary] = [owned.route_row]
		if id<=0 or id==actor.tactical_id or model.reserve(id,preserve,float(owned.radius)).is_empty():
			return false
	for index in range(preflighted.size()):
		var synthetic_id := 1000001+index
		var safe_place := model.reserve(synthetic_id,preflighted,actor_radius)
		if safe_place.is_empty():
			break
		if first.is_empty():
			first = safe_place.id
			first_hold = safe_place
		geometry_fit += 1
	if first.is_empty():
		return false
	var token := portal.enqueue(actor.tactical_id,actor.get_instance_id(),PORTAL.Direction.ENTER)
	if token<=0:
		return false
	ticket={"token":token,"actor_id":actor.tactical_id,"instance":actor.get_instance_id(),
		"site":weakref(profile.stock),"route":world_by_id[first],"recovery":outside,"geometry_fit":geometry_fit,
		"protected_hold":{"actor_id":actor.tactical_id,"route_row":first_hold,"radius":actor_radius}}
	return true

func cancel() -> bool:
	if phase!=0 or ticket.is_empty() or not portal.release(ticket.token,ticket.actor_id,ticket.instance):
		return false
	ticket.clear()
	return true

var binding := preload("res://src/tactical/generation/structure_capsule_binding.gd").new()
var phase := 0 # 0 waiting, 1 ingress, 2 indoor, 3 egress.

func consume(field, actor: TacticalUnit, use_review_actor := false) -> bool:
	if phase!=0 or ticket.is_empty() or not _matches(actor):
		return false
	# Rebuild admission from the live scene, never trust stored physics results.
	var observed = get_script().new()
	observed.protected_holds.assign(protected_holds)
	if not observed.stage(field,actor if use_review_actor else null) or observed.ticket.instance!=ticket.instance \
			or observed.ticket.site.get_ref()!=ticket.site.get_ref() or observed.ticket.route!=ticket.route:
		return false
	if not portal.try_acquire(ticket.token,ticket.actor_id,ticket.instance,true,true):
		return false
	if not binding.attach(actor,ticket.site.get_ref(),ESTATE.LAYER):
		portal.release(ticket.token,ticket.actor_id,ticket.instance,true)
		ticket.clear()
		return false
	phase=1
	return true

func finish_inside(actor: TacticalUnit) -> bool:
	if phase!=1 or not _matches(actor) or not binding.owns(actor):
		return false
	var path: PackedVector3Array = ticket.route
	if actor.global_position.distance_to(path[-1])>.24 or not portal.release(ticket.token,ticket.actor_id,ticket.instance,true):
		return false
	phase=2
	return true

func begin_exit(field, actor: TacticalUnit) -> bool:
	if phase!=2 or not _matches(actor) or not binding.owns(actor) or not Engine.is_in_physics_frame() \
			or not ESTATE.estate_eligible(field):
		return false
	var profile = field.live_cottage
	if not is_instance_valid(profile) or profile.stock!=ticket.site.get_ref() or profile.retired \
			or not profile.stock.global_transform.is_equal_approx(profile.certified_transform) \
			or not is_instance_valid(profile._backing) or profile._backing.visible \
			or profile._backing.collision_layer!=0 or profile._leaves.size()!=2 or not profile.find_yard(actor).is_finite():
		return false
	for leaf in profile._leaves:
		if not is_instance_valid(leaf) or not leaf.is_open:
			return false
	var route: PackedVector3Array = ticket.route.duplicate()
	route.reverse()
	if actor.global_position.distance_to(route[0])>.24:
		return false
	var shapes := actor.find_children("*","CollisionShape3D",false,false)
	if shapes.size()!=1 or not shapes[0].shape is CapsuleShape3D:
		return false
	var omit: Array[RID] = [actor.get_rid(),profile.stock.get_rid()]
	if not CLEARANCE.can_traverse(actor.get_world_3d().direct_space_state,route,shapes[0].shape,_standing_offset(shapes[0]),
			actor.collision_mask,omit):
		return false
	var token := portal.enqueue(ticket.actor_id,ticket.instance,PORTAL.Direction.EXIT)
	if token<=0 or not portal.try_acquire(token,ticket.actor_id,ticket.instance,true,true):
		return false
	ticket.token=token
	phase=3
	return true

func finish_exit(field, actor: TacticalUnit) -> bool:
	if phase!=3 or not _matches(actor) or not Engine.is_in_physics_frame():
		return false
	var profile = field.live_cottage
	if not is_instance_valid(profile) or profile.stock!=ticket.site.get_ref() or profile.overlaps_stock(actor) \
			or profile.stock.to_local(actor.global_position).z<=profile.profile_size().z*.5+.57 \
			or not portal.is_owned(ticket.token,ticket.actor_id,ticket.instance) or not binding.release(actor,true):
		return false
	portal.release(ticket.token,ticket.actor_id,ticket.instance,true)
	ticket.clear()
	phase=0
	return true

func _matches(actor: TacticalUnit) -> bool:
	return is_instance_valid(actor) and actor.tactical_id==ticket.actor_id and actor.get_instance_id()==ticket.instance \
		and actor.deployed() and not actor.possessed and actor.shelter<0 and is_instance_valid(ticket.site.get_ref())

## Cancel only the owned ingress after the caller has physically walked back.
func finish_ingress_return(field, actor: TacticalUnit) -> bool:
	if phase!=1 or not _matches(actor) or not Engine.is_in_physics_frame() or not ESTATE.estate_eligible(field):
		return false
	var profile = field.live_cottage
	if not is_instance_valid(profile) or profile.retired or profile.stock!=ticket.site.get_ref() \
			or not is_instance_valid(profile.shell) or profile.overlaps_stock(actor) \
			or profile.stock.to_local(actor.global_position).z<=profile.profile_size().z*.5+.57 \
			or not portal.is_owned(ticket.token,ticket.actor_id,ticket.instance) or not binding.release(actor,true):
		return false
	portal.release(ticket.token,ticket.actor_id,ticket.instance,true)
	ticket.clear()
	phase=0
	return true


static func _standing_offset(node: CollisionShape3D) -> Vector3:
	var center := node.position
	# Routes contain surface coordinates, not the position of the actor's
	# pivot. Sweep from just above the floor rather than adding pivot lift.
	center.y = (node.shape as CapsuleShape3D).height*.5+2.*CLEARANCE.QUERY_MARGIN
	return center