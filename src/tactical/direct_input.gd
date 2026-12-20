extends RefCounted
## Only the foreground field owns the OS pointer. Never change global input
## on behalf of a parked campaign viewport.
var field
var preferences := ConfigFile.new()
var remote := false
var last_pointer := Vector2.INF
var focused := true
var captured := false
var movement := {}
var turn_keys := {}
var blocked_rts_camera := {}
const MOVE_KEYS := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SHIFT]
const RTS_CAMERA_KEYS := [KEY_W,KEY_A,KEY_S,KEY_D,KEY_Q,KEY_E,KEY_SHIFT]
var held := false
var pressed := false
var aiming := false
var aim_button_down := false
var tool := ""
var pending_slot := 0
var pending_actor := 0
var message := ""
var until := 0

func _init(owner) -> void:
	field = owner
	preferences.load("user://display.cfg")

func sync() -> void:
	var active: bool = field.orders.actor!=null and focused and not field.paused and not field.ended and (field.campaign.is_empty() or field.field_control)
	var use_remote: bool = preferences.get_value("controls","remote_pointer",false)
	var mode := Input.MOUSE_MODE_CONFINED_HIDDEN if use_remote else Input.MOUSE_MODE_CAPTURED
	# A focus or window-mode change can release the OS pointer independently.
	if active==captured and (not active or Input.mouse_mode==mode or DisplayServer.get_name()=="headless"):
		return
	# A pointer-mode recapture is a new input epoch too. Never carry
	# held movement or interaction ownership into the recaptured window.
	if active and captured:
		clear_input()
		field.player_steps.stop()
	captured = active
	if active:
		field.get_viewport().gui_release_focus()
		field.get_window().gui_release_focus()
		remote = use_remote
		last_pointer = Vector2.INF
		Input.mouse_mode = mode
		if remote:
			Input.warp_mouse(field.get_window().get_visible_rect().size*.5)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		clear_input()
		field.player_steps.stop()

func clear_input(reset_movement := true) -> void:
	if reset_movement:
		cancel_slot_request()
		if field.live_cottage:
			field.live_cottage.cancel_door_request()
		movement.clear()
		turn_keys.clear()
	held = false
	pressed = false
	aiming = false
	aim_button_down=false
	var u = field.orders.actor
	if u:
		u.trigger = false
		u.sprinting = false
		u.target = null
		u.move_goal = u.position
		if u.kit.fire:
			u.kit.fire.aiming = false

func focus(value: bool) -> void:
	focused = value
	sync()

func hint(text: String) -> void:
	message = text
	until = Time.get_ticks_msec()+1500

func slots(u) -> Dictionary:
	var items := {}
	for index in mini(9,u.kit.spec.arms.size()):
		var id: String = u.kit.spec.arms[index]
		items[index+1] = {"kind":"weapon","index":index,"name":u.Kit.data.weapons[id].name}
	for entry in u.kit.spec.get("equipment",[]):
		var key := int(entry.slot)
		if not items.has(key) and entry.kind=="dressing" and u.medical.dressings>0:
			items[key] = entry
	return items

func cancel_slot_request() -> void:
	pending_slot=0
	pending_actor=0

func select_slot(key: int) -> void:
	var u = field.orders.actor
	if not u:
		return
	var entry: Dictionary = slots(u).get(key,{})
	if entry.is_empty():
		hint("Slot %d empty" % key)
		return
	if u.kit.remaining>0 or u.kit.fire.burst>0:
		if (entry.kind=="weapon" and entry.index==u.kit.slot and tool=="") or key==pending_slot:
			cancel_slot_request()
			hint("Equipment change cancelled")
		else:
			pending_slot=key
			pending_actor=u.get_instance_id()
			hint("Queued: "+str(entry.name))
		return
	cancel_slot_request()
	equip_slot(u,entry)

func equip_slot(u, entry: Dictionary) -> void:
	if entry.kind=="weapon":
		if u.kit.slot!=entry.index:
			if not u.kit.equip(entry.index):
				return
			u.apply_weapon()
		tool = ""
	else:
		tool = entry.kind
	clear_input(false)
	hint(entry.name)

func apply_dressing(u) -> void:
	var patient = null
	for other in field.units:
		if other.team!=u.team or not other.alive or other.carrier or other.exited or other.medical.bleed<=0:
			continue
		if other!=u and (u.position.distance_to(other.position)>5 or not u._clear_line(other,field.obstacles)):
			continue
		if not patient or field.triage.urgency(other)>field.triage.urgency(patient):
			patient = other
	if patient and field.triage.stabilize(u,patient,true):
		hint("Stabilized #%d" % patient.tactical_id)
		tool = ""
		clear_input(false)
	else:
		hint("No bleeding casualty within 5 m")

func protect_rts_handoff() -> void:
	# The engine tracks hardware keys even if their input events were
	# handled in FPS. Keys held at handoff still belong to the old view.
	for key: Key in RTS_CAMERA_KEYS:
		if movement.get(key,false) or turn_keys.has(key) or Input.is_key_pressed(key):
			blocked_rts_camera[key]=true

func allows_rts_camera_key(key: Key) -> bool:
	return not blocked_rts_camera.has(key)

func turn_axis() -> float:
	if not captured:
		return 0.
	return float(int(turn_keys.get(KEY_Q,false))-int(turn_keys.get(KEY_E,false)))

func handle_turn_key(event: InputEventKey, actor: TacticalUnit) -> void:
	var key := event.keycode
	if not event.pressed:
		turn_keys.erase(key)
		return
	if event.echo or turn_keys.has(key):
		return
	# A successful contextual E request owns the entire press through
	# release; it cannot also contribute to the continuous turn axis.
	var contextual := false
	if key==KEY_E and field.live_cottage:
		contextual=field.live_cottage.request_door(actor)
	turn_keys[key]=not contextual

func handle(event: InputEvent) -> bool:
	var u = field.orders.actor
	if event is InputEventKey and event.keycode in RTS_CAMERA_KEYS:
		if not event.pressed or (not u and focused and not event.echo):
			blocked_rts_camera.erase(event.keycode)
	if not u or not focused:
		return false
	if event is InputEventKey:
		if captured and event.keycode in MOVE_KEYS:
			if not event.pressed:
				movement.erase(event.keycode)
			elif not event.echo:
				movement[event.keycode]=true
			return true
		if captured and event.keycode in [KEY_Q,KEY_E]:
			handle_turn_key(event,u)
			return true
		if event.pressed and not event.echo:
			var key: Key = event.keycode
			if key==KEY_ESCAPE:
				return false
			if key==KEY_SPACE and field.campaign.is_empty():
				if field.host:
					field.host.manager.set_paused(not field.paused)
				else:
					field.paused = not field.paused
				sync()
			elif key==KEY_V:
				field.orders.leave(true)
			elif captured:
				field.orders.command(key)
		return true
	if not captured:
		return false
	if event is InputEventMouseMotion:
		if remote:
			# Absolute desktop streams can deliver clicks but no raw captured motion.
			if last_pointer.is_finite():
				field.orders.look(event.position-last_pointer)
			last_pointer = event.position
		else:
			field.orders.look(event.screen_relative if event.screen_relative!=Vector2.ZERO else event.relative)
		return true
	if event is InputEventMouseButton:
		if event.button_index==MOUSE_BUTTON_LEFT:
			held = event.pressed
			pressed = pressed or held
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			if preferences.get_value("controls","toggle_ads",false):
				if event.pressed and not aim_button_down:
					aiming = not aiming
			else:
				aiming = event.pressed
			aim_button_down=event.pressed
		return true
	return false

func poll() -> void:
	sync()
	if not captured:
		return
	var u = field.orders.actor
	if pending_slot:
		if pending_actor!=u.get_instance_id() or not u.alive:
			cancel_slot_request()
		elif not held and not pressed and u.kit.remaining<=0. and u.kit.fire.burst==0:
			var key := pending_slot
			cancel_slot_request()
			var entry: Dictionary = slots(u).get(key,{})
			if not entry.is_empty():
				equip_slot(u,entry)
			else:
				hint("Queued equipment unavailable")
	var axis := Vector2(int(movement.get(KEY_D,false))-int(movement.get(KEY_A,false)),int(movement.get(KEY_S,false))-int(movement.get(KEY_W,false)))
	var fire := (pressed or held) and tool==""
	if u.kit.fire:
		if tool=="dressing" and pressed:
			apply_dressing(u)
		u.kit.fire.aiming = aiming and tool=="" and u.kit.remaining<=0
		u.sprinting = movement.get(KEY_SHIFT,false) and axis.y<0 and not fire and not u.kit.fire.aiming and u.kit.posture==0 and not u.kit.walking and u.kit.remaining<=0 and u.medical.zone!="leg"
	field.orders.drive(axis,field.get_viewport().get_visible_rect().size*.5,fire)
	pressed = false
