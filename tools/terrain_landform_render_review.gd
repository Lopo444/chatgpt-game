extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const Seeds := [[81210,"small","temperate"],[81214,"local","temperate"],[81213,"huge","forest"]]
var output := "user://terrain_landform_comparison"
var results: Array = []

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name()=="headless" or "--terrain-landform-finish" not in OS.get_cmdline_user_args():
		printerr("Start the rendered terrain review with its explicit opt-in.")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(output)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for row in Seeds:
		var field = FIELD.instantiate()
		field.map_seed=row[0]
		field.map_size=row[1]
		field.map_biome=row[2]
		field.strategic_region_metadata=""
		root.add_child(field)
		field.set_process(false)
		field.set_physics_process(false)
		field.hud.hide()
		var gen = field.battlefield_generator
		var mat: ShaderMaterial = gen.root.get_node("HeightfieldTerrain/TerrainVisual").material_override
		if not mat.get_shader_parameter("landform_finish"):
			printerr("Terrain pilot not bound at seed ",row[0])
			field.queue_free()
			quit(2)
			return
		var sample := pick(gen,field.blue_spawn)
		var eye := Vector3(sample.x,0.,sample.y)
		eye.y=field.terrain_services.surface_height(eye)+1.68
		field.camera.global_position=eye
		field.camera.look_at(eye+Vector3(.28,-.23,-1.))
		for variant in [false,true,true,false]:
			mat.set_shader_parameter("landform_finish",variant)
			for i in 12:
				await RenderingServer.frame_post_draw
			var ms: Array[float] = []
			var then := Time.get_ticks_usec()
			for i in 75:
				await RenderingServer.frame_post_draw
				var now := Time.get_ticks_usec()
				ms.append(float(now-then)/1000.)
				then=now
			ms.sort()
			results.append({"seed":row[0],"mode":"landform" if variant else "stock",
				"median_frame_ms":ms[ms.size()/2],"p95_frame_ms":ms[int(ms.size()*.95)]})
			var img := root.get_texture().get_image()
			if img and not img.is_empty():
				img.save_png("%s/%s-%s.png" % [output,row[0],"landform" if variant else "stock"])
		field.free()
		await process_frame
	var f := FileAccess.open(output+"/results.json",FileAccess.WRITE)
	if not f:
		quit(2)
		return
	f.store_string(JSON.stringify(results,"  "))
	f.close()
	print("Rendered eye-level landform review: ",ProjectSettings.globalize_path(output))
	quit(0)

func pick(g, fallback: Vector3) -> Vector2:
	var extent: float = minf(g.half_extent*.55,180.)
	var best := Vector2(fallback.x,fallback.z)
	var top := -INF
	for j in range(-8,9):
		for i in range(-8,9):
			var p := Vector3(i*extent/8.,0.,j*extent/8.)
			var zone: Color = g.district.sample(p)
			if zone.a<.53 or zone.a>.64 or zone.r>.08 or zone.b>.06:
				continue
			var clear := true
			for lot in g.obstacles:
				var at: Vector3 = lot.position
				if Vector2(at.x-p.x,at.z-p.z).length_squared()<64.:
					clear=false
					break
			if not clear:
				continue
			var svc: TacticalTerrainServices = g.terrain_services
			var center := svc.surface_height(p)
			var mean := (svc.surface_height(p+Vector3.RIGHT*8.)+svc.surface_height(p-Vector3.RIGHT*8.)+
				svc.surface_height(p+Vector3.BACK*8.)+svc.surface_height(p-Vector3.BACK*8.))*.25
			var score := absf(mean-center)-.0004*Vector2(p.x,p.z).length()
			if score>top:
				top=score
				best=Vector2(p.x,p.z)
	return best