extends Label
## Isolated first-person surface. It ignores pointer input and never draws in RTS.
const READOUT := preload("res://src/tactical/fp_movement_readout.gd")
var owner_field: Node3D
var unit: TacticalUnit
var movement := READOUT.new()

func _ready() -> void:
	name="FirstPersonMovementReadout"
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	anchor_top=1.
	anchor_bottom=1.
	offset_left=24.
	offset_top=-102.
	offset_bottom=-69.
	add_theme_font_size_override("font_size",19)
	add_theme_color_override("font_color",Color("e1f2ef"))
	add_theme_color_override("font_outline_color",Color("10171e"))
	add_theme_constant_override("outline_size",5)
	hide()

func _process(delta: float) -> void:
	if not is_instance_valid(owner_field) or not is_instance_valid(unit) or not unit.deployed():
		hide()
		movement.reset()
		return
	var direct = owner_field.direct
	if owner_field.orders.actor!=unit or not owner_field.orders.first_person or not direct.captured or owner_field.paused or owner_field.ended or not owner_field.is_visible_in_tree() or not direct.tool.is_empty():
		hide()
		movement.reset()
		return
	var request: Vector3 = unit.move_goal-unit.position
	request.y=0.
	var speed := Vector2(unit.velocity.x,unit.velocity.z).length()
	var caption := movement.sample(unit.kit.posture,unit.kit.walking,request.length_squared()>.35,speed,delta)
	if text!=caption:
		text=caption
	visible=not caption.is_empty()
