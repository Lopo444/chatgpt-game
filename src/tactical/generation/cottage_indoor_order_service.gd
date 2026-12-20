extends "res://src/tactical/generation/indoor_traversal_order.gd".Services
## Exact furnished cottage adapter. Not installed in ordinary battles.
const ORDER := preload("res://src/tactical/generation/indoor_traversal_order.gd")
const COTTAGE := preload("res://src/tactical/generation/cottage_live_profile.gd")
const PORTAL := preload("res://src/tactical/generation/structure_portal_lease.gd")
const CLEAR := preload("res://src/tactical/generation/structure_traversal_clearance.gd")
const BINDING := preload("res://src/tactical/generation/structure_capsule_binding.gd")
const FLAG := "--cottage-indoor-order-review"
var field: Node
var profile: RefCounted
var stock: StaticBody3D
var shell: StaticBody3D
var leaf: Node3D
var unit: TacticalUnit
var capsule: CollisionShape3D
var standing := Vector3.INF
var pose := Transform3D.IDENTITY
var ingress := PackedVector3Array()
var portal := PORTAL.new()
var binding := BINDING.new()
var id := 0
var instance := 0
var token := 0
var held := false

func _init(source: Node, infantry: TacticalUnit) -> void:
	field=source
	unit=infantry
	profile=field.live_cottage
	if not is_instance_valid(profile) or profile.get_script()!=COTTAGE:
		return
	stock=profile.stock
	shell=profile.shell
	leaf=profile.fitted_leaf
	pose=profile.certified_transform
	if not is_instance_valid(unit):
		return
	id=unit.tactical_id
	instance=unit.get_instance_id()
	var shapes := unit.find_children("*","CollisionShape3D",false,false)
	if shapes.size()==1 and shapes[0].shape is CapsuleShape3D:
		capsule=shapes[0]
		standing=capsule.position
		standing.y=capsule.shape.height*.5+2.*CLEAR.QUERY_MARGIN

func slot_count() -> int:
	return 1

func epoch_valid(epoch: int) -> bool:
	return FLAG in OS.get_cmdline_user_args() and is_instance_valid(field) and field.is_inside_tree() \
		and is_instance_valid(profile) and field.live_cottage==profile and profile.get_instance_id()==epoch \
		and not profile.retired and not is_instance_valid(profile.actor) and COTTAGE.use_for(field) \
		and is_instance_valid(stock) and profile.stock==stock and stock.name==COTTAGE.NAME \
		and is_instance_valid(shell) and profile.shell==shell and shell.collision_layer==COTTAGE.LAYER \
		and shell.get_meta("grade_c_furniture_collision",false) and stock.global_transform.is_equal_approx(pose) \
		and shell.global_transform.is_equal_approx(pose) and is_instance_valid(leaf) and profile.fitted_leaf==leaf and leaf.is_open

func actor_valid(slot: int) -> bool:
	return slot==0 and is_instance_valid(unit) and unit.is_inside_tree() and unit.tactical_id==id \
		and unit.get_instance_id()==instance and unit.deployed() and not unit.possessed and unit.team==0 \
		and unit.kind=="infantry" and unit.shelter<0 and is_instance_valid(capsule)

func origin(slot: int) -> Vector3:
	return unit.global_position if actor_valid(slot) else Vector3.INF

func begin_move(slot: int, phase: ORDER.Phase) -> ORDER.Admission:
	if not Engine.is_in_physics_frame() or not actor_valid(slot) or not epoch_valid(profile.get_instance_id()):
		return ORDER.Admission.REFUSED
	var local := stock.to_local(unit.global_position)
	var front := COTTAGE.LOT.z*.5
	var omit: Array[RID] = [unit.get_rid(),stock.get_rid()]
	var space := unit.get_world_3d().direct_space_state
	if phase==ORDER.Phase.ENTER:
		if held or token!=0 or absf(local.x)>.15 or local.z<front+.9 or local.z>front+4.15:
			return ORDER.Admission.REFUSED
		var top := NAN
		for child in shell.get_children():
			if child is CollisionShape3D and child.get_meta("role","")=="floor" and child.shape is BoxShape3D:
				top=child.position.y+child.shape.size.y*.5
		if not is_finite(top):
			return ORDER.Admission.REFUSED
		var trial := PackedVector3Array([stock.to_global(Vector3(0.,top,front+.12)),
			stock.to_global(Vector3(0.,top,front-.48)),stock.to_global(Vector3(0.,top,front-1.28))])
		if not CLEAR.can_traverse(space,PackedVector3Array([unit.global_position,trial[0]]),capsule.shape,capsule.position,2|4,omit) \
			or not CLEAR.can_traverse(space,trial,capsule.shape,standing,unit.collision_mask|COTTAGE.LAYER,omit):
			return ORDER.Admission.REFUSED
		token=portal.enqueue(id,instance,PORTAL.Direction.ENTER)
		if not portal.try_acquire(token,id,instance,true,true):
			if token>0:
				portal.release(token,id,instance)
			token=0
			return ORDER.Admission.REFUSED
		if not binding.attach(unit,stock,COTTAGE.LAYER):
			portal.release(token,id,instance,true)
			token=0
			return ORDER.Admission.FAULT
		ingress=trial
		return ORDER.Admission.CLAIMED
	if phase!=ORDER.Phase.LEAVE or not held or token!=0 or not binding.owns(unit) \
		or unit.global_position.distance_to(ingress[-1])>.24:
		return ORDER.Admission.REFUSED
	var outward := ingress.duplicate()
	outward.reverse()
	if not CLEAR.can_traverse(space,outward,capsule.shape,standing,unit.collision_mask,omit):
		return ORDER.Admission.REFUSED
	token=portal.enqueue(id,instance,PORTAL.Direction.EXIT)
	if not portal.try_acquire(token,id,instance,true,true):
		if token>0:
			portal.release(token,id,instance)
		token=0
		return ORDER.Admission.REFUSED
	return ORDER.Admission.CLAIMED

func owns_move(slot: int, phase: ORDER.Phase) -> bool:
	return actor_valid(slot) and binding.owns(unit) and portal.is_owned(token,id,instance) \
		and held==(phase==ORDER.Phase.LEAVE)

func route(slot: int) -> PackedVector3Array:
	return ingress.duplicate() if actor_valid(slot) else PackedVector3Array()

func finish_move(slot: int, phase: ORDER.Phase) -> bool:
	if not Engine.is_in_physics_frame() or not epoch_valid(profile.get_instance_id()) or not owns_move(slot,phase):
		return false
	if phase==ORDER.Phase.ENTER:
		if not profile.overlaps_stock(unit) or unit.global_position.distance_to(ingress[-1])>.24:
			return false
		held=true
	elif profile.overlaps_stock(unit) or not binding.release(unit,true):
		return false
	else:
		held=false
		unit.move_goal=unit.position
	if not portal.release(token,id,instance,true):
		return false
	token=0
	return true

func move_step(slot: int, target: Vector3, max_distance: float, tolerance: float) -> ORDER.Motion:
	if not Engine.is_in_physics_frame() or not actor_valid(slot) or not binding.owns(unit) or not portal.is_owned(token,id,instance):
		return ORDER.Motion.BLOCKED
	var direction := target-unit.global_position
	direction.y=0.
	if direction.length()<tolerance:
		return ORDER.Motion.REACHED
	unit.velocity=direction.limit_length(max_distance)*Engine.physics_ticks_per_second+Vector3.DOWN*1.5
	unit.move_and_slide()
	return ORDER.Motion.ADVANCED

func stop(slot: int) -> void:
	if actor_valid(slot):
		unit.velocity=Vector3.ZERO