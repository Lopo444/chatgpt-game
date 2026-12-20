extends CanvasLayer
## Isolated Estate review button. A staged ticket never moves or binds a unit.
const STAGING := preload("res://src/tactical/generation/estate_rts_entry_staging.gd")
const ESTATE := preload("res://src/tactical/generation/estate_live_entry.gd")
var field: Node
var bridge := STAGING.new()
var queued_actor: WeakRef
var cancel_queued := false
var action: Button
var notice: Label
const STAGING_MARKER := preload("res://src/tactical/generation/estate_review_staging_marker.gd")
var staging_marker: MeshInstance3D
const WALK_FLAG := "--estate-review-walk-ticket"
const LOCK := &"estate_review_rts_motion"
const GAME := preload("res://tools/estate_review_game_manager.gd")
var walk: Button
var return_button: Button
var returning := false
var return_queued := false
var walk_queued := false
var running: TacticalUnit
var path := PackedVector3Array()
var waypoint := 0
var step_budget := 0
var start := Vector3.INF
var input_was := true
var host_input_was := true
var physics_was := true
var unhandled_was := true
var hud_mode := Node.PROCESS_MODE_INHERIT
var saw_inside := false
var host_buttons := {}
var pause_menus := {}

static func install(owner: Node) -> CanvasLayer:
	if not is_instance_valid(owner) or not owner.is_inside_tree() or owner.has_node("EstateRTSStageReview") \
			or STAGING.FLAG not in OS.get_cmdline_user_args() or not ESTATE.estate_eligible(owner):
		return null
	var panel := CanvasLayer.new()
	panel.set_script(load("res://src/tactical/generation/estate_rts_review_button.gd"))
	panel.name="EstateRTSStageReview"
	panel.field=owner
	owner.add_child(panel)
	return panel

func _ready() -> void:
	layer=8
	var container := VBoxContainer.new()
	container.position=Vector2(24.,147.)
	add_child(container)
	action=Button.new()
	action.text="Review: stage estate entry"
	container.add_child(action)
	action.pressed.connect(_pressed)
	if WALK_FLAG in OS.get_cmdline_user_args():
		walk=Button.new()
		walk.text="Review: walk in and out (paused)"
		container.add_child(walk)
		walk.pressed.connect(_walk_pressed)
		return_button=Button.new()
		return_button.text="Review: return to start"
		return_button.disabled=true
		container.add_child(return_button)
		return_button.pressed.connect(_return_pressed)
	notice=Label.new()
	notice.add_theme_color_override("font_shadow_color",Color.BLACK)
	container.add_child(notice)
	set_physics_process(false)

func _pressed() -> void:
	if running or walk_queued or queued_actor or cancel_queued:
		return
	if not bridge.ticket.is_empty():
		cancel_queued=true
	elif field.orders.actor or field.selected.size()!=1:
		notice.text="Select one infantry unit outside the open estate."
		return
	else:
		queued_actor=weakref(field.selected[0])
	set_physics_process(true)

func _physics_process(_dt: float) -> void:
	if running:
		_step_walk()
		return
	set_physics_process(false)
	if walk_queued:
		walk_queued=false
		_start_walk()
		return
	if cancel_queued:
		cancel_queued=false
		if bridge.cancel():
			action.text="Review: stage estate entry"
			notice.text="Entry ticket cancelled."
		return
	if not queued_actor:
		return
	var actor: Object=queued_actor.get_ref()
	queued_actor=null
	if not is_instance_valid(actor) or field.orders.actor or field.selected.size()!=1 \
			or field.selected[0]!=actor:
		notice.text="Entry not staged: select one infantry first."
		return
	_refresh_staging_marker(actor as TacticalUnit)
	if not bridge.stage(field):
		notice.text="Entry not staged: place one infantry on the cyan marker at the open door." if is_instance_valid(staging_marker) and staging_marker.visible else "Entry not staged: select one ready infantry at the clear, open estate door."
		return
	action.text="Review: cancel staged entry"
	notice.text="Entry ticket ready. Assessed room fit: %d. This review moves one unit." % int(bridge.ticket.geometry_fit)
	if walk: notice.text += " Use the paused walk button."


func _refresh_staging_marker(actor: TacticalUnit) -> void:
	var at := STAGING_MARKER.certified_point(field.live_cottage,actor)
	if not at.is_finite():
		if is_instance_valid(staging_marker):
			staging_marker.hide()
		return
	if not is_instance_valid(staging_marker):
		staging_marker = STAGING_MARKER.create()
		field.add_child(staging_marker)
	staging_marker.global_position = at
	staging_marker.show()

func _exit_tree() -> void:
	if is_instance_valid(staging_marker):
		staging_marker.queue_free()

func _walk_pressed() -> void:
	if running:
		step_budget=650
		notice.text="Retrying the current safe route."
		set_physics_process(true)
		return
	walk_queued=true
	set_physics_process(true)

func _start_walk() -> void:
	var host = field.host
	if not walk or bridge.ticket.is_empty() or not field.paused or not is_instance_valid(host) \
			or host.manager.get_script()!=GAME or not host.manager.is_paused() or field.has_meta(LOCK) \
			or field.orders.actor or field.selected.size()!=1:
		notice.text="Walk refused: pause the estate review and stage one free infantry."
		return
	var actor := field.selected[0] as TacticalUnit
	if not actor or not bridge.consume(field,actor):
		notice.text="Walk refused: the staged route or doorway is no longer clear."
		return
	running=actor
	_lock_controls()
	start=actor.global_position
	path=bridge.ticket.route.duplicate()
	waypoint=0
	step_budget=650
	saw_inside=false
	returning=false
	return_button.disabled=false
	action.disabled=true
	if is_instance_valid(staging_marker):
		staging_marker.hide()
	notice.text="Review walking in and back out. Save and load are unavailable."
	set_physics_process(true)

func _lock_controls() -> void:
	var host = field.host
	field.set_meta(LOCK,true)
	input_was=field.is_processing_input()
	host_input_was=host.is_processing_input()
	physics_was=field.is_physics_processing()
	unhandled_was=field.is_processing_unhandled_input()
	hud_mode=field.hud.process_mode
	field.hud.process_mode=Node.PROCESS_MODE_DISABLED
	field.set_process_unhandled_input(false)
	field.set_process_input(false)
	host.set_process_input(false)
	field.set_physics_process(false)
	for control in host.get_children():
		if control is Button:
			host_buttons[control]=control.disabled
			control.disabled=true
	for menu in get_tree().root.find_children("SessionMenu","CanvasLayer",true,false):
		if menu.get("game")==host.manager:
			pause_menus[menu]=menu.is_processing_input()
			menu.set_process_input(false)


func _step_walk() -> void:
	var profile = field.live_cottage
	if not is_instance_valid(profile) or profile.retired or not is_instance_valid(profile.shell) \
			or not is_instance_valid(profile.stock) or not profile.stock.global_transform.is_equal_approx(profile.certified_transform) \
			or not profile.shell.global_transform.is_equal_approx(profile.certified_transform) \
			or not field.paused or field.orders.actor or not running.deployed():
		_hold_walk("Review interrupted; movement and release are locked.")
		return
	if not is_instance_valid(profile._backing) or profile._backing.collision_layer!=0 \
			or profile._leaves.size()!=2:
		_hold_walk("Doorway is unsafe; movement and release remain locked.")
		return
	for leaf in profile._leaves:
		if not is_instance_valid(leaf) or not leaf.is_open:
			_hold_walk("Doorway is unsafe; movement and release remain locked.")
			return
	if return_queued:
		return_queued=false
		if bridge.phase==1 and not returning:
			var reverse := PackedVector3Array()
			for i in range(waypoint-1,-1,-1):
				reverse.append(path[i])
			reverse.append(start)
			path=reverse
			waypoint=0
			step_budget=650
			returning=true
			return_button.disabled=true
			notice.text="Returning along the traversed route. Save and load remain unavailable."
	if step_budget<=0:
		_hold_walk("Route blocked; retry when the doorway is clear.")
		return
	step_budget-=1
	if waypoint>=path.size():
		if returning:
			if not bridge.finish_ingress_return(field,running):
				_hold_walk("Exterior clearance not confirmed; collision is still bound.")
				return
			_finish_walk("Review cancelled safely. Unit returned to start.")
			return
		if bridge.phase==1:
			if not bridge.finish_inside(running):
				_hold_walk("Interior hold was not reached.")
				return
			saw_inside=true
			return_button.disabled=true
		if bridge.phase==2:
			if not bridge.begin_exit(field,running):
				_hold_walk("Exit is blocked; retry when it is clear.")
				return
			path=bridge.ticket.route.duplicate()
			path.reverse()
			path.append(start)
			waypoint=0
			return
		if bridge.phase==3:
			if not bridge.finish_exit(field,running):
				_hold_walk("Exterior clearance not confirmed; collision is still bound.")
				return
			_finish_walk("Review walk complete. Unit returned outside.")
		return
	var direction := path[waypoint]-running.global_position
	direction.y=0.
	if direction.length()<.08:
		waypoint+=1
		return
	running.velocity=direction.limit_length(.038)*Engine.physics_ticks_per_second+Vector3.DOWN*1.5
	running.move_and_slide()

func _hold_walk(message: String) -> void:
	running.velocity=Vector3.ZERO
	notice.text=message
	set_physics_process(false)


func _return_pressed() -> void:
	if running and bridge.phase==1 and not returning:
		return_queued=true
		set_physics_process(true)

func _finish_walk(message: String) -> void:
	running.velocity=Vector3.ZERO
	running.move_goal=running.position
	running=null
	_unlock_controls()
	action.disabled=false
	action.text="Review: stage estate entry"
	notice.text=message
	return_button.disabled=true
	set_physics_process(false)


func _unlock_controls() -> void:
	field.remove_meta(LOCK)
	field.hud.process_mode=hud_mode
	field.set_process_unhandled_input(unhandled_was)
	field.set_process_input(input_was)
	field.host.set_process_input(host_input_was)
	field.set_physics_process(physics_was)
	for control in host_buttons:
		if is_instance_valid(control):
			control.disabled=host_buttons[control]
	host_buttons.clear()
	for menu in pause_menus:
		if is_instance_valid(menu):
			menu.set_process_input(pause_menus[menu])
	pause_menus.clear()
