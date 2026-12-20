extends "res://src/tactical/generation/estate_rts_review_button.gd"
## One disposable estate, two reviewed actors, one motion writer.
enum Step { IDLE, ENTER, HOLD, LEAVE, BACKTRACK }
var members: Array[TacticalUnit] = []
var entries: Array = []
var origins := PackedVector3Array()
var step := Step.IDLE
var index := 0
var start_requested := false
var stop_requested := false
var cancelled := false
var done := false

func _ready() -> void:
	layer=8
	var controls := VBoxContainer.new()
	controls.position=Vector2(24.,147.)
	add_child(controls)
	action=Button.new()
	action.text="Enter estate with two units"
	controls.add_child(action)
	action.pressed.connect(_start_or_retry)
	return_button=Button.new()
	return_button.text="Return both units outside"
	return_button.disabled=true
	controls.add_child(return_button)
	return_button.pressed.connect(_queue_return)
	notice=Label.new()
	notice.add_theme_color_override("font_shadow_color",Color.BLACK)
	notice.text="Open the front door, then pause in RTS."
	controls.add_child(notice)
	set_physics_process(false)

func _start_or_retry() -> void:
	if done or step==Step.HOLD:
		return
	if step==Step.IDLE:
		start_requested=true
	else:
		step_budget=900
		action.disabled=true
	set_physics_process(true)

func _queue_return() -> void:
	if step!=Step.ENTER and step!=Step.HOLD:
		return
	stop_requested=true
	step_budget=900
	set_physics_process(true)

func _safe_site() -> bool:
	if not is_instance_valid(field) or not is_instance_valid(field.host) or field.host.manager.get_script()!=GAME \
			or not field.paused or not field.host.manager.is_paused() or field.orders.actor \
			or not ESTATE.estate_eligible(field) or members.size()!=2 or members[0]==members[1]:
		return false
	for unit in members:
		if not is_instance_valid(unit) or not unit.deployed() or unit.possessed or unit.team!=0 \
				or unit.kind!="infantry" or unit.shelter>=0:
			return false
	var profile = field.live_cottage
	if not is_instance_valid(profile) or profile.retired or not is_instance_valid(profile.stock) \
			or not is_instance_valid(profile.shell) or not is_instance_valid(profile._backing) \
			or not profile.stock.global_transform.is_equal_approx(profile.certified_transform) \
			or not profile.shell.global_transform.is_equal_approx(profile.certified_transform) \
			or profile._backing.visible or profile._backing.collision_layer!=0 or profile._leaves.size()!=2:
		return false
	for leaf in profile._leaves:
		if not is_instance_valid(leaf) or not leaf.is_open:
			return false
	return true

func _start_pair() -> void:
	if not _safe_site() or field.has_meta(LOCK):
		notice.text="Open the front door, leave direct control and pause the estate review."
		set_physics_process(false)
		return
	var profile = field.live_cottage
	var front: float = profile.profile_size().z*.5
	var lead: Vector3 = profile.stock.to_local(members[0].global_position)
	var rear: Vector3 = profile.stock.to_local(members[1].global_position)
	if absf(lead.x)>.15 or absf(rear.x)>.15 or lead.z<front+1.05 or lead.z>front+1.40 \
			or rear.z<lead.z+1.35 or rear.z>front+4.95:
		notice.text="Move the lead unit to the center of the entry ramp. Leave the rear unit in the yard."
		set_physics_process(false)
		return
	var first := STAGING.new()
	var second := STAGING.new()
	second.portal=first.portal
	entries=[first,second]
	origins=PackedVector3Array([members[0].global_position,members[1].global_position])
	index=0
	if not _enter_current():
		notice.text="Entry refused: the lead unit or doorway is blocked."
		set_physics_process(false)
		return
	_lock_controls()
	action.disabled=true
	return_button.disabled=false
	notice.text="Lead unit entering. The rear unit waits outside."

func _enter_current() -> bool:
	var entry = entries[index]
	var unit := members[index]
	if not entry.stage(field,unit):
		return false
	if not entry.consume(field,unit,true):
		entry.cancel()
		return false
	path=entry.ticket.route.duplicate()
	waypoint=0
	step_budget=900
	step=Step.ENTER
	return true

func _leave_current() -> bool:
	var entry = entries[index]
	if not entry.begin_exit(field,members[index]):
		return false
	path=entry.ticket.route.duplicate()
	path.reverse()
	path.append(origins[index])
	waypoint=0
	step_budget=900
	return true

func _physics_process(_dt: float) -> void:
	if step==Step.IDLE:
		if start_requested:
			start_requested=false
			_start_pair()
		return
	if not _safe_site():
		_blocked("Review stopped at an unsafe doorway. Close this isolated review if the site cannot recover.")
		return
	var entry = entries[index]
	var unit := members[index]
	if stop_requested:
		stop_requested=false
		return_button.disabled=true
		action.disabled=true
		if step==Step.HOLD:
			step=Step.LEAVE
			path.clear()
			notice.text="Returning both units, one at a time."
		elif step==Step.ENTER:
			cancelled=true
			var reverse := PackedVector3Array()
			for i in range(waypoint-1,-1,-1):
				reverse.append(path[i])
			reverse.append(origins[index])
			path=reverse
			waypoint=0
			step=Step.BACKTRACK
			notice.text="Cancelling entry. Returning along the checked route."
	if step==Step.HOLD:
		return
	if step==Step.LEAVE and path.is_empty() and not _leave_current():
		_blocked("Exit is blocked. Retry when the doorway is clear.")
		return
	if waypoint>=path.size():
		unit.velocity=Vector3.ZERO
		if step==Step.ENTER:
			if not entry.finish_inside(unit):
				_blocked("The interior position could not be confirmed.")
				return
			if index==0:
				entries[1].protected_holds.append(entry.ticket.protected_hold)
				index=1
				if _enter_current():
					notice.text="Lead unit holding inside. Rear unit entering."
					return
				index=0
				cancelled=true
				step=Step.LEAVE
				path.clear()
				return_button.disabled=true
				notice.text="Rear unit could not enter. Returning the lead unit outside."
				return
			step=Step.HOLD
			saw_inside=true
			notice.text="Both units are inside in separate positions. Return them when ready."
			set_physics_process(false)
			return
		var released: bool = entry.finish_ingress_return(field,unit) if step==Step.BACKTRACK else entry.finish_exit(field,unit)
		if not released:
			_blocked("Exterior clearance is not confirmed. The review remains locked.")
			return
		unit.move_goal=unit.position
		if index==1:
			index=0
			step=Step.LEAVE
			path.clear()
			return
		_finish_pair()
		return
	if step_budget<=0:
		_blocked("Route blocked or timed out. Retry to resume the checked route.")
		return
	step_budget-=1
	var direction := path[waypoint]-unit.global_position
	direction.y=0.
	if direction.length()<.015:
		waypoint+=1
		return
	unit.velocity=direction.limit_length(.04)*Engine.physics_ticks_per_second+Vector3.DOWN*1.5
	unit.move_and_slide()

func _blocked(message: String) -> void:
	if members.size()==2 and is_instance_valid(members[index]):
		members[index].velocity=Vector3.ZERO
	action.text="Retry checked route"
	action.disabled=false
	notice.text=message
	set_physics_process(false)

func _finish_pair() -> void:
	_unlock_controls()
	step=Step.IDLE
	done=true
	action.disabled=true
	action.text="Estate review finished"
	return_button.disabled=true
	notice.text="Entry cancelled. Both units are safely outside." if cancelled else "Review complete. Both units are safely outside."
	set_physics_process(false)
