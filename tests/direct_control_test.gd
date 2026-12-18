extends SceneTree
var f
var game: GameManager
var graphics := DisplayServer.get_name()!="headless"
var prefix := "control61_"

func _initialize():
	run.call_deferred()

func key(k: Key) -> void:
	press(k,true)
	press(k,false)

func press(k: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.pressed = down
	root.push_input(e,true)

func button(index: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.position = root.get_visible_rect().size*.5
	e.button_index = index
	e.pressed = down
	root.push_input(e,true)

func check_mouse(active: bool) -> void:
	assert(f.direct.captured==active)
	if graphics:
		assert(Input.mouse_mode==(Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE))

func capture(label: String) -> void:
	if not graphics:
		return
	f.hud.refresh(1.)
	for frame in 5:
		await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	var path := "res://tools/reports/".path_join(prefix+label)
	assert(pic.save_png(path+".png")==OK)
	pic.resize(800,450,Image.INTERPOLATE_LANCZOS)
	pic.save_png(path+"_small.png")
	print(label," mode ",Input.mouse_mode)

func run() -> void:
	if graphics:
		root.borderless = true
		root.size = Vector2i(1920,1080)
	if OS.get_environment("FIELD_PORTABLE")=="1":
		prefix += "portable_"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	game = main.get_node("GameManager")
	game.save_system = SaveSystem.new("user://phase61_controls")
	game.set_process(false)
	game.start_new_game("usa")
	await process_frame
	await process_frame
	var id := "formation_usa_mobile"
	assert(game.order_formation(id,Vector2(-121.49,38.58)) and game.negotiate("gbr","war"))
	GameState.Forces.settle(game.game_state.formations.formation_gbr_mobile,game.formation_location(id),game.game_state.simulation_unix_time)
	assert(game.intercept(id))
	var host = game.battle_host
	f = host.field
	f.set_process(false)
	f.set_physics_process(false)
	await process_frame
	assert(f.battlefield_half==1000 and f.campaign.map_size=="sector")
	var u = f.units[0]
	var tank = f.units[5]
	var o = f.orders
	f.hud.select_all(u)
	o.command(KEY_T)
	for i in 35:
		f._step_field(1./60)
	assert(f.intel.contacts[0].is_empty())
	await capture("orders")
	var before: Transform3D = f.camera.global_transform
	f.camera.position = Vector3(0,1850,40)
	f.camera.look_at(Vector3.ZERO)
	await capture("sector")
	f.camera.global_transform = before
	f.hud.select_all(u)
	var session = main.get_node("SessionMenu")
	game.set_paused(true)
	var prior = u.kit.snapshot()
	key(KEY_V)
	assert(o.actor==u and o.first_person and not u.visible and prior==u.kit.snapshot())
	check_mouse(true)
	assert(not f.paused and not game.is_paused())
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(13,19)
	var yaw: float = o.yaw
	root.push_input(motion,true)
	assert(yaw!=o.yaw)
	var facing: Basis = f.camera.global_basis
	var pitch: float = o.pitch
	motion.screen_relative = Vector2(42,-27)
	root.push_input(motion,true)
	o.camera_step(.016)
	assert(o.pitch!=pitch and not facing.is_equal_approx(f.camera.global_basis))
	motion.screen_relative = Vector2.ZERO
	key(KEY_I)
	assert(o.first_person)
	o.camera_step(.5)
	await capture("rifle")
	press(KEY_W,true)
	press(KEY_SHIFT,true)
	o.poll()
	assert(u.sprinting and u.move_goal.distance_to(u.position)>3.)
	button(MOUSE_BUTTON_RIGHT,true)
	o.poll()
	o.camera_step(.4)
	assert(not u.sprinting and u.kit.fire.aiming and f.camera.fov<o.normal_fov)
	await capture("aim")
	press(KEY_W,false)
	press(KEY_SHIFT,false)
	button(MOUSE_BUTTON_RIGHT,false)
	var shots: int = u.shots_fired
	var ammo: int = u.kit.rounds()[0]
	button(MOUSE_BUTTON_LEFT,true)
	for i in 22:
		f._step_field(1./60)
	button(MOUSE_BUTTON_LEFT,false)
	f._step_field(1./60)
	assert(u.shots_fired==shots+1 and u.kit.rounds()[0]==ammo-1 and not u.kit.fire.aiming)
	key(KEY_M)
	var mode: String = u.kit.fire.mode(u.kit)
	assert(mode!="semi")
	key(KEY_R)
	var reload_time: float = u.kit.remaining
	key(KEY_2)
	assert(reload_time>0 and u.kit.slot==0 and reload_time==u.kit.remaining)
	u.kit.advance(3.)
	var pools = u.kit.pools.duplicate(true)
	key(KEY_2)
	assert(u.kit.slot==1)
	o.camera_step(.5)
	o.camera_step(.5)
	await capture("pistol")
	for k in range(KEY_4,KEY_9+1):
		key(k)
		assert(u.kit.slot==1 and not f.direct.tool)
	key(KEY_3)
	assert(f.direct.tool=="dressing")
	button(MOUSE_BUTTON_LEFT,true)
	o.poll()
	button(MOUSE_BUTTON_LEFT,false)
	assert(not u.trigger and u.medical.dressings==1)
	u.medical.bleed = .1
	button(MOUSE_BUTTON_LEFT,true)
	o.poll()
	button(MOUSE_BUTTON_LEFT,false)
	assert(u.medical.bleed==0 and u.medical.dressings==0 and not f.direct.slots(u).has(3))
	key(KEY_1)
	assert(u.kit.slot==0 and u.kit.pools==pools and u.kit.fire.mode(u.kit)==mode)
	key(KEY_CTRL)
	assert(u.kit.posture==1)
	key(KEY_Z)
	assert(u.kit.posture==2)
	key(KEY_Z)
	assert(u.kit.posture==0)
	key(KEY_ESCAPE)
	assert(f.paused and session.visible and paused)
	check_mouse(false)
	button(MOUSE_BUTTON_LEFT,true)
	button(MOUSE_BUTTON_LEFT,false)
	key(KEY_ESCAPE)
	assert(not session.visible and not paused)
	check_mouse(true)
	o.poll()
	assert(not u.trigger)
	root.focus_exited.emit()
	check_mouse(false)
	root.focus_entered.emit()
	check_mouse(true)
	key(KEY_V)
	check_mouse(false)
	assert(o.actor==null and u.visible and u.kit.pools==pools)
	f.hud.select_all(tank)
	key(KEY_V)
	check_mouse(true)
	assert(o.actor==tank and not o.first_person and tank.visible)
	o.pitch = -.19
	o.camera_step(.1)
	await capture("vehicle")
	o.pitch = .07
	root.push_input(motion,true)
	o.camera_step(.1)
	var previous: int = tank.shots_fired
	button(MOUSE_BUTTON_LEFT,true)
	for frame in 90:
		f._step_field(1./60)
	button(MOUSE_BUTTON_LEFT,false)
	assert(tank.shots_fired==previous+1 and tank.kit.vehicle.ready)
	key(KEY_V)
	check_mouse(false)
	f.hud.select_all(tank)
	key(KEY_V)
	tank.take_hit(tank.hp)
	check_mouse(false)
	f.hud.select_all(u)
	key(KEY_V)
	u.take_hit(u.hp)
	check_mouse(false)
	f.hud.select_all(f.units[1])
	key(KEY_V)
	check_mouse(true)
	key(KEY_ESCAPE)
	var loadout = u.kit.snapshot()
	session.to_map()
	check_mouse(false)
	assert(not host.visible and main.get_node("MainUI").map_view.is_visible_in_tree())
	key(KEY_ESCAPE)
	assert(session.visible)
	session.to_field(host.key)
	assert(host.visible and host.field==f and not f.orders.actor and u.kit.snapshot()==loadout)
	host.focus_battle(false)
	assert(game.save_game(1) and game.load_game(1))
	var restored = game.battle_hosts[game.game_state.active_battle_refs[0]].field
	assert(restored.battlefield_half==1000 and not restored.units[0].alive and not restored.orders.actor)
	# Let the retired viewport and its GPU resources finish deferred disposal.
	await process_frame
	await process_frame
	main.queue_free()
	await process_frame
	await process_frame
	print("Direct control tests passed.")
	quit()
