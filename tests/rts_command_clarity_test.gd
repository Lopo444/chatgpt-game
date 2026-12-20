extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const CLARITY := preload("res://src/ui/rts_command_clarity.gd")
var faults := 0

func _initialize() -> void:
	run.call_deferred()

func check(done: bool, message: String) -> void:
	if not done:
		faults+=1
		printerr(message)

func run() -> void:
	root.size=Vector2i(1280,720)
	var field = FIELD.instantiate()
	field.map_size="small"
	field.map_seed=81210
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	await process_frame
	var friends: Array = field.units.filter(func(u): return u.team==0 and u.kind=="infantry" and u.deployed())
	check(friends.size()>=2,"Need two real friendly units")
	if friends.size()<2:
		quit(1)
		return
	var hud = field.hud
	var option := CLARITY.FLAG in OS.get_cmdline_user_args()
	check(is_instance_valid(hud.command_clarity) and hud.show_move_endpoints==option,"Receipts are default; individual endpoint glyphs are opt-in")
	hud.select_group([friends[0]])
	var start: Vector3 = friends[0].position
	field.camera.global_position=start+Vector3(0,36,0)
	field.camera.look_at(start,Vector3.FORWARD)
	var valid := Vector2.INF
	for offset in [Vector3(12,0,0),Vector3(-12,0,0),Vector3(0,0,-12),Vector3(0,0,12)]:
		var p: Vector3 = start+offset
		p.y=field.terrain_height_at(p)
		var screen: Vector2 = field.camera.unproject_position(p)
		var target: Vector3 = field._ground_at(screen)
		if target.is_finite() and field.navigation.route(start,target,"infantry").size()>0:
			valid=screen
			break
	check(valid.is_finite(),"Find generated ground with an actual route")
	if not valid.is_finite():
		quit(1)
		return
	right_click(field,valid)
	hud.refresh(1.)
	check(friends[0].path_index<friends[0].path.size(),"Actual RTS input installs the route")
	var moving = friends[0]
	var waiting = friends[1]
	check(CLARITY.unit_state(moving)==CLARITY.State.READY,"Installed path is not proof of actual movement")
	moving.velocity=Vector3(.5,0,0)
	waiting.task="Advance"
	waiting.auto_route={"reason":"budget_wait"}
	check(CLARITY.unit_state(moving)==CLARITY.State.MOVING and CLARITY.unit_state(waiting)==CLARITY.State.WAIT_ROUTE,"Physical movement and queued route are distinct")
	moving.set_meta("squad_traffic_waiting",true)
	check(CLARITY.unit_state(moving)==CLARITY.State.WAIT_PASSAGE and CLARITY.status_detail(moving)=="Waiting for passage","Traffic is not an unreachable route")
	check(CLARITY.ownership(moving,field.orders)=="Player order","Route receipt shows player authorship")
	hud.select_group([moving,waiting])
	hud.refresh(1.)
	check(hud.feedback.tooltip_text.contains("passage wait") and hud.feedback.tooltip_text.contains("route wait"),"Status survives a temporary receipt and is available without opt-in")
	var font: Font=hud.feedback.get_theme_font("font")
	var parts:=PackedStringArray(["3 passage wait","2 route wait","2 moving","1 ready","1 holding","1 inside","1 out of ammo"])
	var width:=font.get_string_size("3 passage wait  /  +6 more",HORIZONTAL_ALIGNMENT_LEFT,-1,12).x+1.
	var short:=CLARITY.compact_line(parts,font,12,width)
	check(font.get_string_size(short,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x<=width and short.contains("+6 more"),"Narrow status keeps urgent state and a bounded overflow hint")
	var enemy = field.units.filter(func(u): return u.team==1 and u.deployed())[0]
	check(CLARITY.selection_parts([enemy]).is_empty() and not CLARITY.roster_hint(enemy).contains(enemy.kit.spec.name),"Enemy order cannot leak through summary or hover")
	moving.remove_meta("squad_traffic_waiting")
	waiting.auto_route.clear()
	# Keep the test's original accepted receipt intact until its assertion.
	hud.select_group([moving])
	if option:
		field.camera.look_at(start,Vector3.FORWARD)
		right_click(field,valid)
		moving.velocity=Vector3(.5,0,0)
		hud.refresh(1.)
	if not option:
		check(hud.command_clarity.destinations.is_empty() and not is_instance_valid(field.clarity_marker),
			"Selection clears the stock marker, and optional endpoint glyphs remain disabled")
		field.free()
		print("RTS command clarity: flag off, failures=",faults)
		quit(int(faults!=0))
		return
	check(hud.feedback.text=="Move assigned to 1" and is_instance_valid(field.clarity_marker),"Receipt follows confirmed route, not mouse input alone")
	var destinations: PackedVector3Array=hud.command_clarity.destinations
	var actual: Vector3=friends[0].path.back()
	check(destinations.size()==1 and Vector2(destinations[0].x,destinations[0].z)==Vector2(actual.x,actual.z),"Marker wasn't the actual accepted path endpoint.")
	var old_route: Array=moving.path.duplicate()
	var old_goal: Vector3=moving.move_goal
	field.camera.look_at(field.camera.position+Vector3.UP,Vector3.FORWARD)
	right_click(field,Vector2(root.size)*.5)
	hud.refresh(1.)
	check(hud.feedback.text=="No ground  /  1 kept route" and not is_instance_valid(field.clarity_marker),"A rejected ground click cannot show an accepted marker")
	check(hud.command_clarity.destinations.is_empty(),"A rejected order kept previous destination glyphs.")
	check(moving.path==old_route and moving.move_goal==old_goal,"Rejected replacement did not retain the actual prior route.")
	field.camera.look_at(start,Vector3.FORWARD)
	right_click(field,valid)
	hud.refresh(1.)
	check(hud.feedback.text=="Move assigned to 1" and not hud.feedback.tooltip_text.contains("No battlefield destination"),
		"New success must erase the previous rejection from the tooltip.")
	hud.select_group([friends[0],friends[1]])
	hud.refresh(1.)
	check(hud.feedback.text=="1 moving  /  1 holding","Group summary shows both active and idle actors")
	var reserve: Array = friends[1].kit.rounds()
	var saved_rounds := reserve.duplicate()
	reserve[0]=0
	reserve[1]=0
	friends[1].auto_route={"reason":"goal_blocked"}
	hud.refresh(1.)
	check(hud.feedback.text=="1 route wait  /  1 moving  /  1 out of ammo","Selected group hides unavailable units.")
	check(CLARITY.roster_hint(friends[1]).contains("route blocked"),"Blocked AI reason not exposed in its roster item.")
	reserve[0]=saved_rounds[0]
	reserve[1]=saved_rounds[1]
	friends[1].auto_route.clear()
	var card: Button = hud.roster.get_child(0)
	hud.hover.begin(card)
	hud.hover._process(.35)
	check(hud.hover.visible and hud.hover.description.text.contains("Moving to grid"),"Actual roster hover identifies its actor's current order")
	hud.publish_move_receipt(1,1)
	hud.refresh(1.)
	check(hud.feedback.text=="1 assigned  /  1 no new route","Partial receipt shows accepted versus rejected")
	hud.select_all(friends[1])
	hud.select_group([friends[0],friends[1]])
	hud.refresh(1.)
	check(not hud.feedback.text.contains("assigned"),"Rapid selection changes do not resurrect a stale receipt")
	hud.publish_move_receipt(2,0)
	hud.refresh(1.)
	field.direct.focus(false)
	hud.refresh(1.)
	check(not hud.feedback.text.contains("assigned"),"Losing focus discards the pending receipt")
	hud.publish_move_receipt(2,0)
	var expired: String = hud.command_clarity.visible_receipt(field.selected,Time.get_ticks_msec()+CLARITY.SHOW_MS)
	check(expired.is_empty(),"Receipts expire independently of paused tactical time")
	waiting.auto_route={"reason":"goal_blocked"}
	hud.stop_units()
	moving.velocity=Vector3.ZERO
	hud.refresh(1.)
	check(hud.feedback.text=="2 holding","Existing Stop order updates whole cohort even with an older route record")
	field.free()
	await process_frame
	print("RTS command clarity: flag on, failures=",faults)
	quit(int(faults!=0))

func right_click(field, at: Vector2) -> void:
	var request := InputEventMouseButton.new()
	request.position=at
	request.button_index=MOUSE_BUTTON_RIGHT
	request.pressed=true
	field._unhandled_input(request)