extends RefCounted
## Put the existing character controller on the certified floor without
## disabling other collisions. A later pilot owns when to bind and when
## physical clearance allows release. No velocity/position writes here.
var _unit: WeakRef
var _shell: WeakRef
var _body_id := 0
var _mask := 0
var _mode := CharacterBody3D.MOTION_MODE_FLOATING
var _snap := 0.
var _constant_speed := false
var _added_exception := false

func attach(unit: CharacterBody3D, stock: StaticBody3D, layer: int) -> bool:
	if not Engine.is_in_physics_frame() or _body_id!=0 or not is_instance_valid(unit) 			or not is_instance_valid(stock) or not unit.is_inside_tree() or not stock.is_inside_tree() 			or unit.get_world_3d()!=stock.get_world_3d() or layer<=0 or (layer & (layer-1))!=0:
		return false
	_unit = weakref(unit)
	_shell = weakref(stock)
	_body_id = unit.get_instance_id()
	_mask = unit.collision_mask
	_mode = unit.motion_mode
	_snap = unit.floor_snap_length
	_constant_speed = unit.floor_constant_speed
	_added_exception = not unit.get_collision_exceptions().has(stock)
	if _added_exception:
		unit.add_collision_exception_with(stock)
	unit.collision_mask |= layer
	unit.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	unit.floor_snap_length = .16
	unit.floor_constant_speed = true
	return true

func owns(unit: CharacterBody3D) -> bool:
	return is_instance_valid(unit) and unit.get_instance_id()==_body_id

## A live pawn must be rechecked outside before restoration. Do not restore
## masks from another unit, or strip a collision exception we did not add.
## Missing nodes during teardown can be discarded without mutation.
func release(unit: CharacterBody3D, safely_outside: bool) -> bool:
	if not Engine.is_in_physics_frame() or not safely_outside or not owns(unit):
		return false
	var stock := _shell.get_ref() as StaticBody3D
	if _added_exception and is_instance_valid(stock):
		unit.remove_collision_exception_with(stock)
	unit.collision_mask = _mask
	unit.motion_mode = _mode
	unit.floor_snap_length = _snap
	unit.floor_constant_speed = _constant_speed
	_clear()
	return true

func discard_missing() -> bool:
	if _body_id==0 or (_unit and is_instance_valid(_unit.get_ref())):
		return false
	_clear()
	return true

func _clear() -> void:
	_unit = null
	_shell = null
	_body_id = 0
	_added_exception = false
