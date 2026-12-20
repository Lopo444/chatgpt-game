extends SceneTree
## Regular generated Quick battlefield, actual weather, terrain and effects node.
var fail := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	if not value:
		printerr(message)
		fail += 1

func run() -> void:
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	field.map_size = "local"
	field.map_seed = 81214
	field.map_biome = "temperate"
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	await process_frame
	var land = field.battlefield_generator.landscape
	var terrain: TacticalTerrainServices = field.terrain_services
	var fx = field.effects
	var view: Camera3D = root.get_camera_3d()
	var witnesses := {}
	for x in range(-200,201,4):
		for z in range(-200,201,4):
			var p := Vector3(x,0,z)
			var surface := terrain.rain_surface(p)
			if not witnesses.has(surface):
				p.y = terrain.surface_height(p)+.30
				witnesses[surface] = p
		if witnesses.size()==3:
			break
	check(witnesses.has(TacticalTerrainServices.RainSurface.SOFT) and witnesses.has(TacticalTerrainServices.RainSurface.HARD),
		"Normal generated land exposes soft ground and roads")
	if fail:
		field.free()
		quit(1)
		return
	var ground: Vector3 = witnesses[TacticalTerrainServices.RainSurface.SOFT]
	var hard: Vector3 = witnesses[TacticalTerrainServices.RainSurface.HARD]
	var expected := "snow" if land.snow>.3 else ("damp" if land.wet>.3 else "dry")
	var count := 2 if land.preset!="performance" and expected!="damp" else 1
	var cap := 6 if land.preset=="performance" else (18 if land.preset=="high" else 12)
	view.global_position = ground+Vector3.UP*9
	fx.dust(ground,Vector3.FORWARD)
	check(fx.active_trails==count and fx.live[0].profile==expected,"Correct weather profile and near density")
	if count==2:
		var base: Dictionary = fx.live[0]
		var veil: Dictionary = fx.live[1]
		check(not base.veil and veil.veil and veil.life>base.life and veil.opacity<base.opacity,
			"Near dry wakes layer a shorter ground burst below a faint lasting veil")
		check(veil.node.position.y>base.node.position.y and veil.node.position.z>base.node.position.z,
			"Secondary wake sits above and behind travel")
	var effect = fx.live[0]
	check(effect.node.scale.y < effect.node.scale.x*.57 and effect.node.global_position.y>terrain.surface_height(ground),"Flat plume sits just above rendered grade")
	check(effect.node.material_override.albedo_color.a==0.,"Soft intro begins transparent")
	var width: float = effect.node.scale.x
	fx.advance(.12)
	check(effect.node.scale.x>width and effect.node.material_override.albedo_color.a>0.,"Trail expands and eases in")
	for i in 96:
		fx.dust(ground,Vector3.FORWARD)
	check(fx.active_trails==cap and fx.live.size()==cap,"Weather wake cap matches preset")
	fx.advance(2.)
	check(fx.active_trails==0 and fx.pool.size()==cap,"Weather wake expires into existing pool")
	view.global_position=hard+Vector3.UP*8
	fx.dust(hard,Vector3.RIGHT)
	check(fx.live[0].profile==("wet_road" if land.wet>.3 else "grit"),"Generated road avoids a dry soil bloom")
	fx.advance(2.)
	view.global_position=ground+Vector3.UP*400
	fx.dust(ground,Vector3.FORWARD)
	check(fx.active_trails==0,"Far-camera rejection")
	view.global_position=ground+Vector3.UP*65
	fx.dust(ground,Vector3.FORWARD)
	check(fx.active_trails==(0 if land.preset=="performance" else 1),"Distant quality tier uses one veil or none")
	fx.advance(2.)
	view.global_position=ground+Vector3.UP*9
	fx.dust(ground+Vector3.UP*2.,Vector3.FORWARD)
	check(fx.active_trails==0,"Raised bridge/deck guard avoids burying a wake in underlying ground")
	if witnesses.has(TacticalTerrainServices.RainSurface.WATER):
		var water: Vector3 = witnesses[TacticalTerrainServices.RainSurface.WATER]
		view.global_position = water+Vector3.UP*9
		fx.dust(water,Vector3.RIGHT)
		check(fx.active_trails==0,"Water never raises dust")
	view.global_position=ground+Vector3.UP*9
	for i in fx.TRAIL_SHARING_LIMIT:
		fx.emit_piece(fx.chip,ground+Vector3.UP,Color.WHITE,.02,Vector3.UP,.25)
	var first = fx.live[0].node
	fx.dust(ground,Vector3.FORWARD)
	check(fx.active_trails==0 and fx.live.size()==fx.TRAIL_SHARING_LIMIT and fx.live[0].node==first,
		"Motion wakes do not evict older effects under shared pressure")
	fx.advance(2.)

	# Normal Quick deployment with an ordinary move order. The exact running
	# field loop, not a mocked wake emitter, must produce at least one sprite.
	var selected_vehicle: TacticalUnit = null
	for unit in field.units:
		if unit.team==0 and unit.kind=="vehicle" and unit.deployed():
			selected_vehicle = unit
			break
	check(selected_vehicle != null,"Quick battle actually deploys a moving formation")
	if selected_vehicle:
		var origin := selected_vehicle.global_position
		var goal := origin
		var best := -1.
		for heading in 16:
			var axis := Vector2.from_angle(float(heading)*TAU/16.)
			var candidate := origin+Vector3(axis.x,0,axis.y)*19.
			var score := 0.
			for obstacle in field.obstacles:
				var relative: Vector3 = obstacle.position-candidate
				if relative.length_squared()<64.:
					score -= 20.
			for j in range(1,5):
				score += 1. if not terrain.blocks_movement(origin.lerp(candidate,j*.2)) else -10.
			if score>best:
				goal=candidate
				best=score
		goal.y = terrain.elevation_at(goal)
		view.global_position=origin+Vector3.UP*13.
		field.paused=false
		selected_vehicle.order_move([origin,goal])
		var witnessed := false
		for tick in 70:
			field._step_field(.05)
			if fx.active_trails>0:
				witnessed=true
				break
		check(witnessed,"Actual normal vehicle update produces a bounded ground wake")

	print("Regular ground wakes: ",land.preset,"/",land.sky_state," ",expected," cap=",cap,
		" water_witness=",witnesses.has(TacticalTerrainServices.RainSurface.WATER)," failures=",fail)
	field.free()
	quit(int(fail>0))
