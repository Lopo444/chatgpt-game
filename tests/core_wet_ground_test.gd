extends SceneTree

const FLOW := preload("res://src/tactical/generation/stream_flow_atlas.gd")
const RIVER := preload("res://src/tactical/generation/field_water.gd")
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		errors += 1
		printerr(label)

func sample(img: Image, pos: Vector2, half: float) -> Vector4:
	var idx := Vector2i(((pos+Vector2.ONE*half)*float(img.get_width())/(2.*half)).floor())
	var c := img.get_pixelv(idx)
	return Vector4(c.r,c.g,c.b,c.a)*2.-Vector4.ONE

func run() -> void:
	var stock := "--core-stream-stock" in OS.get_cmdline_user_args()
	var performance := "--quality=performance" in OS.get_cmdline_user_args()
	var puddles := not performance and not "--core-puddles-stock" in OS.get_cmdline_user_args()
	var enabled := not (stock or performance)
	var lines := [{"a":Vector2(-52,0),"b":Vector2.ZERO,"w":8.},
		{"a":Vector2.ZERO,"b":Vector2(0,50),"w":8.}]
	var atlas := FLOW.bake(lines,64.)
	check(atlas and atlas.get_data()==FLOW.bake(lines,64.).get_data(),"Current atlas not repeatable.")
	var east := sample(atlas,Vector2(-23.,1.),64.)
	var south := sample(atlas,Vector2(1.,23.),64.)
	var bank := sample(atlas,Vector2(32.,32.),64.)
	check(east.x>.97 and absf(east.y)<.01 and south.y>.97 and absf(south.x)<.01,
		"Flow doesn't follow both sides of an authored bend.")
	check(absf(bank.x)<.01 and absf(bank.y)<.01,"Current spills outside the bank band.")
	var before := sample(atlas,Vector2(-3.,1.),64.)
	var after := sample(atlas,Vector2(1.,1.),64.)
	check(absf(Vector2(before.z,before.w).dot(Vector2(after.z,after.w))-cos(TAU*4./15.))<.025,
		"Flow phase resets at the bend.")
	check(FLOW.bake(lines,4050.).get_data().size()<=1048576,"Stream atlas exceeds its 1 MiB limit.")
	check(FLOW.bake([],64.)==null,"Dry maps should not allocate a current atlas.")
	var plane := RIVER.material_for(Vector2(110.,11.),.5,performance)
	check(plane.get_shader_parameter("directional_current")==enabled,"Non-district water quality override failed.")
	for row in [["small",91812],["bavaria",91813]]:
		if row[0]=="bavaria" and not FileAccess.file_exists("res://assets/local_detail/geography/bavaria.json"):
			continue
		var f = FIELD.instantiate()
		f.map_size=row[0]
		f.map_seed=row[1]
		f.strategic_region_metadata=""
		f.map_biome="temperate"
		root.add_child(f)
		f.set_physics_process(false)
		f.set_process(false)
		var district = f.battlefield_generator.district
		var root_node: Node = f.battlefield_generator.root
		var ground := root_node.get_node("HeightfieldTerrain/TerrainVisual") as MeshInstance3D
		var shader := ground.material_override as ShaderMaterial
		check(shader.get_shader_parameter("puddle_finish")==puddles,"Normal weather quality setting not applied.")
		check(shader.get_shader_parameter("wet")==1.,"Rain not applied to the actual ground shader.")
		if row[0]=="bavaria":
			check(district.origin.has("region") and not district.water_lines.is_empty(),"No actual geographic river loaded.")
			check((shader.get_shader_parameter("stream_flow_enabled")==true)==enabled,"Native map did not bind directional current.")
			if enabled:
				var bound := shader.get_shader_parameter("stream_flow") as ImageTexture
				check(bound and bound.get_size().x<=512,"Runtime current atlas missing or too large.")
		else:
			check(shader.get_shader_parameter("stream_flow") == null,"Dry map unnecessarily allocated a current atlas.")
		print("CORE WET seed=",row[1]," district=",row[0]," geometry=",hash(f.terrain_services.surface_vertices),
			" paint=",hash(district.raster.get_data())," routes=",hash(district.roads))
		f.free()
		await process_frame
	print("Core wet ground and stream flow failures=",errors)
	quit(int(errors!=0))
