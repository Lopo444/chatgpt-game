extends "res://src/tactical/generation/estate_rts_review_button.gd"
## Uses the shared order without importing any estate routes into the cottage.
const ORDER := preload("res://src/tactical/generation/indoor_traversal_order.gd")
const SERVICE := preload("res://src/tactical/generation/cottage_indoor_order_service.gd")
var infantry: TacticalUnit
var controller := ORDER.new()
var cottage: SERVICE
var start_requested := false
var finished := false

func _ready() -> void:
	layer=8
	var controls := VBoxContainer.new()
	controls.position=Vector2(24.,147.)
	add_child(controls)
	action=Button.new()
	action.text="Enter furnished cottage"
	controls.add_child(action)
	action.pressed.connect(_request)
	return_button=Button.new()
	return_button.text="Return outside"
	return_button.disabled=true
	controls.add_child(return_button)
	return_button.pressed.connect(_request_exit)
	notice=Label.new()
	notice.add_theme_color_override("font_shadow_color",Color.BLACK)
	notice.text="Pause in RTS with the cottage door open."
	controls.add_child(notice)
	set_physics_process(false)

func _request() -> void:
	if finished:
		return
	if controller.phase==ORDER.Phase.IDLE:
		start_requested=true
	elif not controller.retry():
		return
	action.disabled=true
	set_physics_process(true)

func _request_exit() -> void:
	if controller.request_return():
		return_button.disabled=true
		set_physics_process(true)

func _physics_process(_delta: float) -> void:
	if start_requested:
		start_requested=false
		if not field.paused or not field.host.manager.is_paused() or field.orders.actor \
			or field.has_meta(LOCK) or not is_instance_valid(infantry) or not is_instance_valid(field.live_cottage):
			_refuse("Pause in RTS before entering the cottage.")
			return
		cottage=SERVICE.new(field,infantry)
		var outcome := controller.start(cottage,field.live_cottage.get_instance_id())
		if outcome==ORDER.Result.REFUSED:
			_refuse("Entry refused. Keep the door open and the unit centered outside.")
			return
		_lock_controls()
		return_button.disabled=false
		notice.text="Walking through the checked cottage doorway."
		return
	if not field.paused or not field.host.manager.is_paused() or not field.has_meta(LOCK) or field.orders.actor:
		controller.suspend()
		_block("Review suspended. Close this isolated preview if it cannot recover.")
		return
	var outcome := controller.tick()
	if controller.done:
		finished=true
		_unlock_controls()
		action.disabled=true
		return_button.disabled=true
		notice.text="Unit is safely outside." if not controller.cancelled else "Entry cancelled. Unit is safely outside."
		set_physics_process(false)
	elif controller.blocked:
		_block("Cottage route blocked. Retry only when the doorway is clear.")
	elif outcome==ORDER.Result.HOLDING:
		notice.text="Unit is inside the furnished cottage. Return outside when ready."
		set_physics_process(false)
	elif outcome==ORDER.Result.BACKTRACKING or outcome==ORDER.Result.RETURNING:
		notice.text="Walking back through the cottage doorway."

func _refuse(message: String) -> void:
	notice.text=message
	action.disabled=false
	set_physics_process(false)

func _block(message: String) -> void:
	notice.text=message
	action.text="Retry checked route"
	action.disabled=false
	set_physics_process(false)

func _exit_tree() -> void:
	controller.suspend()