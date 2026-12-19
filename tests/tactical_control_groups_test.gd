extends SceneTree
## Run in headless mode and with the rendered tactical HUD.
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func key(number: int, ctrl := false, shift := false, echo := false) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_0 + number
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	event.pressed = true
	event.echo = echo
	return event

func run() -> void:
	root.size = Vector2i(1280,720)
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "small"
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	await process_frame
	var leader: TacticalUnit = field.units[0]
	var mate: TacticalUnit = field.units[2]
	var other: TacticalUnit = field.units[4]
	var goal := mate.position + Vector3(4,0,0)
	mate.order_move([goal],false)
	var route := mate.path.duplicate()

	field.hud.select_group([leader,mate])
	field._unhandled_input(key(1,true))
	check(field.hud.control_groups.get(1) == [leader,mate],"Ctrl + 1 remembers the selection and its order")
	check(not field.hud.group_buttons[0].disabled,"Assigned button is visible and available")
	field.hud.select_group([other])
	field._unhandled_input(key(9,true))
	check(field.hud.control_groups.get(9) == [other],"Slots are independent up to 9")
	field._unhandled_input(key(1))
	check(field.selected == [other],"Unmodified number keeps its existing behavior")
	field._unhandled_input(key(1,false,true))
	check(field.selected == [leader,mate] and mate.path == route,"Shift + 1 selects without issuing orders")

	field.hud.select_group([])
	field._unhandled_input(key(1,true))
	check(field.hud.control_groups.get(1) == [leader,mate],"Empty selection does not replace a saved group")
	field.hud.group_buttons[0].pressed.emit()
	check(field.selected == [leader,mate],"Clicking the numbered button recalls the group")
	field._unhandled_input(key(3,false,true))
	check(field.selected == [leader,mate],"An empty slot doesn't clear the current selection")
	field.hud.select_group([other])
	field._unhandled_input(key(1,false,true,true))
	check(field.selected == [other],"Holding the recall shortcut doesn't repeat")
	field._unhandled_input(key(1,true,true))
	check(field.hud.control_groups.get(1) == [leader,mate],"Ambiguous modifiers don't overwrite a group")

	mate.medical.state = "down"
	field._unhandled_input(key(1,false,true))
	check(field.selected == [leader] and not mate.selected,"Only available members are selected")
	mate.medical.state = "fit"
	field._unhandled_input(key(1,false,true))
	check(field.selected == [leader,mate],"Recovered members remain assigned")
	mate.take_hit(mate.hp,Vector3.ZERO,false,false)
	field._unhandled_input(key(1,false,true))
	check(field.selected == [leader] and not mate.selected,"Lost members cannot be recalled")

	field.direct.focused = true
	field.orders.command(KEY_V)
	field.hud.refresh(1.)
	check(field.orders.actor == leader and not field.hud.group_strip.get_parent().visible,"Groups are hidden in direct control")
	var resume := InputEventKey.new()
	resume.keycode = KEY_SPACE
	resume.pressed = true
	check(field.paused and field.direct.handle(resume) and not field.paused,"Direct control keeps planning paused until Space")
	check(field.direct.handle(key(2)) and leader.kit.slot == 1,"First-person number still selects equipment after resuming")
	field.hud.recall_control_group(9)
	check(field.selected == [leader],"Groups cannot change selection in direct control")
	field.direct.handle(key_v())
	field.hud.refresh(1.)
	check(field.hud.group_strip.get_parent().visible and field.hud.control_groups.size() == 2,"Local groups survive return to RTS")
	if DisplayServer.get_name() != "headless" and "--capture-groups" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("user://tactical_groups.png") == OK,"Saved HUD screenshot")
	field.free()
	if not failed:
		print("Tactical control groups passed.")
	quit(int(failed))

func key_v() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_V
	event.pressed = true
	return event
