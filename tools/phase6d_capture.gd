extends SceneTree
## Local graphical regression. Staged positions and casualties, real campaign
## rosters, orders, projectiles, treatment, cameras and save/load.
const ID := "formation_usa_mobile"
var f
var game: GameManager
var prefix := "phase6d_"

func _initialize() -> void:
	run.call_deferred()

func attach() -> void:
	f = game.battle_host.field
	game.battle_host.set_physics_process(false)
	f.set_physics_process(false)
	f.set_process(false)
	f.paused = false
	f.neighborhood.rebuild(f.units)

func place(u, p: Vector3) -> void:
	p.y = f.terrain_height_at(p)+.08
	u.position = p
	u.move_goal = p
	u.path.clear()
	u.target = null
	u.autonomy = 0
	u.velocity = Vector3.ZERO

func frame(label: String,p: Vector3,offset: Vector3) -> void:
	f.camera.global_position = p+offset
	f.camera.look_at(p+Vector3.UP)
	f.hud.refresh(1.)
	for i in 4:
		await RenderingServer.frame_post_draw
	var pic := root.get_texture().get_image()
	var path := "res://tools/reports/".path_join(prefix+label)
	assert(pic.save_png(path+".png")==OK)
	pic.resize(800,450,Image.INTERPOLATE_LANCZOS)
	pic.save_png(path+"_small.png")
	print(label," ",f.time_elapsed," reports=",f.intel.contacts[0].size())

func spot(a,b) -> void:
	f.neighborhood.rebuild(f.units)
	a.vicinity = f.neighborhood
	assert(f.intel.detect(f,a,b,f.obstacles))
	b.show()

func clear_lane() -> Vector3:
	for x in range(-40,41,5):
		for z in range(-30,31,5):
			var p := Vector3(x,0,z)
			if f.obstacles.all(func(o): return o.position.distance_to(p)>o.radius+13.):
				return p
	return Vector3.ZERO

func run() -> void:
	root.borderless = true
	root.size = Vector2i(1920,1080)
	if "vulkan" in OS.get_cmdline_user_args():
		prefix += "vk_"
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	game = main.get_node("GameManager")
	game.save_system = SaveSystem.new("user://phase6d_capture")
	game.set_process(false)
	game.start_new_game("usa")
	await process_frame
	await process_frame
	assert(game.order_formation(ID,Vector2(-121.49,38.58)))
	assert(game.negotiate("gbr","war"))
	var s := game.game_state
	GameState.Forces.settle(s.formations.formation_gbr_mobile,game.formation_location(ID),s.simulation_unix_time)
	assert(game.intercept(ID))
	var key: String = game.battle_host.key
	var wave := GameState.Mobilization.create(s,"mechanized")
	var site := GameState.Forces.xy(s.battles[key].site)
	assert(game.order_formation(wave,site-Vector2(.06,0)))
	assert(game.reinforce(key,wave))
	s.advance_simulation(int(s.formations[wave].arrival)-s.simulation_unix_time)
	assert(game.deploy_support(key,0,wave) or game.deploy_support(key,1,wave))
	attach()
	var infantry = f.units.filter(func(u): return u.team==0 and u.kind=="infantry")
	var red = f.units.filter(func(u): return u.team==1 and u.kind=="infantry")
	var tank = f.units.filter(func(u): return u.team==0 and u.kind=="vehicle")[0]
	var enemy = f.units.filter(func(u): return u.team==1 and u.kind=="vehicle")[0]
	var gun = f.units.filter(func(u): return u.kit.item=="dragoon")[0]
	for u in f.units:
		u.stance = 0
	var p := clear_lane()
	print("Lane ",p," units ",f.units.size())
	var a = infantry[0]
	var b = red[0]
	for i in 4:
		place(infantry[i],p+Vector3(i*2-4,0,6))
	place(b,p+Vector3(0,0,-8))
	f.hud.select_all(a)
	f.orders.command(KEY_T)
	f.tactics.set_mode(f,2)
	for u in f.selected:
		u.intent = p+Vector3(6,0,-8)
	for i in 4:
		f.tactics.advance(f)
	var initial: Vector3 = a.position
	for i in 55:
		f._step_field(1./60)
		f._clean_tracers(1./60)
	assert(initial.distance_to(a.position)>1.)
	print("Squad ",initial," -> ",a.position)
	await frame("squad",a.position,Vector3(6,15,14))
	place(a,p)
	place(b,p+Vector3(0,0,-6))
	spot(a,b)
	assert(f.intel.observed(0,b))
	f.intel.hear(f,b)
	await frame("observed",a.position,Vector3(4,7,9))
	f.damage.add_smoke(f,a.position.lerp(b.position,.5),2.5,4.)
	f.damage.present(f)
	f.effects.advance(.12)
	for i in 3:
		f.intel.next = 0
		f.intel.advance(f)
	assert(not f.intel.observed(0,b) and not b.visible)
	await frame("screened",a.position,Vector3(4,7,9))
	f.time_elapsed += 5.
	f.intel.decay(f.time_elapsed)
	f.effects.advance(5.)
	place(infantry[1],a.position+Vector3.RIGHT*2)
	var casualty = infantry[1]
	f.triage.wound(f,casualty,casualty.max_hp*.88,Vector3.ZERO,"leg",false)
	assert(casualty.medical.state=="down")
	assert(f.triage.stabilize(a,casualty))
	f.triage.advance(f)
	f.hud.select_all(a)
	await frame("treatment",a.position+Vector3.RIGHT,Vector3(3,3,5))
	place(enemy,p+Vector3(7,0,-6))
	place(tank,p+Vector3(7,0,6))
	spot(tank,enemy)
	f.hud.select_all(tank)
	enemy.kit.facing = 0.
	tank.kit.facing = 0.
	enemy.kit.vehicle.aim(enemy.kit,enemy.position,tank.position+Vector3.UP*1.5,12.)
	enemy.base_accuracy = 12
	enemy.cooldown_left = 0.
	enemy._fire(tank,f)
	f.ballistics.advance(f,.3)
	f._clean_tracers(.3)
	f.effects.advance(.08)
	print("Impact ",f.ballistics.last," HP ",tank.hp," / ",tank.max_hp)
	assert(tank.hp<tank.max_hp)
	await frame("impact",tank.position,Vector3(6,4,7))
	var wall := -1
	for i in f.obstacles.size():
		if f.obstacles[i].has("garrison") and not f.obstacles[i].destroyed:
			wall = i
			break
	assert(wall>=0)
	var house = f.obstacles[wall]
	var center: Vector3 = house.position
	place(a,center+Vector3.BACK*(house.radius+5.))
	f.neighborhood.rebuild(f.units)
	a.cooldown_left = 0.
	a.fire_at_point(center+Vector3.UP,f,f.obstacles)
	f.ballistics.advance(f,.2)
	f._clean_tracers(.2)
	f.effects.advance(.07)
	print("Cover ",f.ballistics.last)
	assert(f.ballistics.last.wall==wall)
	f.hud.select_all(a)
	await frame("cover",center,Vector3(8,10,13))
	f.damage_structure(wall,100)
	place(a,p)
	place(b,p+Vector3(0,0,-8))
	spot(a,b)
	place(gun,p+Vector3(0,0,14))
	f.hud.select_all(gun)
	gun.cooldown_left = 0.
	assert(f.ballistics.mission(f,gun,b.position,false))
	f.ballistics.advance(f,6.)
	f.damage.present(f)
	f.effects.advance(.1)
	assert(f.damage.craters.size()>0)
	await frame("artillery",b.position,Vector3(-6,6,8))
	var scout_id: int = tank.tactical_id
	var subject_id: int = enemy.tactical_id
	assert(game.save_game(1) and game.load_game(1))
	game.enter_battle(key)
	attach()
	assert(f.obstacles[wall].destroyed and f.damage.craters.size()>0)
	await frame("reloaded",center,Vector3(8,10,13))
	f.time_elapsed += 16.
	f.intel.decay(f.time_elapsed)
	for u in f.units:
		if u.team==1:
			for pool in u.kit.pools.values():
				pool.fill(0)
			u.cargo = 0
		else:
			u.cooldown_left = 30.
	for i in 3:
		f.operation.assess(f,1)
	assert(f.operation.retreat[1])
	enemy = f.units[subject_id-1]
	var before: Vector3 = enemy.position
	f.intel.next = 0.
	f.intel.advance(f)
	spot(f.units[scout_id-1],enemy)
	await frame("withdraw_start",before,Vector3(9,11,16))
	for i in 115:
		f._step_field(1./60)
		f._clean_tracers(1./60)
	print("Exit ",before," -> ",enemy.position," ",enemy.task," visible ",enemy.visible)
	assert(enemy.position.z<before.z and enemy.visible)
	await frame("withdraw",before,Vector3(9,11,16))
	main.free()
	print("Field captures passed")
	quit()
