extends SceneTree
const FINISH := preload("res://src/tactical/generation/ground_landform_finish.gd")
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, reason: String) -> void:
	if not condition:
		failures+=1
		printerr(reason)

func make_surface(kind: int) -> PackedVector3Array:
	var verts := PackedVector3Array()
	for z in 17:
		for x in 17:
			var height := (x-8)*.03 if kind==0 else float((x-8)*(x-8)+(z-8)*(z-8))*.04*kind
			verts.append(Vector3(x-8,height,z-8))
	return verts

func run() -> void:
	var plane := FINISH.bake(make_surface(0),16,8.)
	var basin := FINISH.bake(make_surface(1),16,8.)
	var ridge := FINISH.bake(make_surface(-1),16,8.)
	check(plane.get_pixel(8,8).r==0. and plane.get_pixel(0,0).r==0.,"A tilted plane cannot look like a hollow")
	check(basin.get_pixel(8,8).r>.5 and ridge.get_pixel(8,8).g>.5,"Raised and concave terrain have separate responses")
	check(FINISH.bake(PackedVector3Array(),16,8.)==null,"Malformed inputs fail closed")
	var seen := {}
	var want := FINISH.FLAG in OS.get_cmdline_user_args()
	for entry in [["small","temperate",81210],["local","temperate",81214],["huge","forest",81213]]:
		var field = FIELD.instantiate()
		field.map_size=entry[0]
		field.map_biome=entry[1]
		field.map_seed=entry[2]
		field.strategic_region_metadata=""
		root.add_child(field)
		field.set_physics_process(false)
		var g = field.battlefield_generator
		var services: TacticalTerrainServices = field.terrain_services
		var image := FINISH.bake(services.surface_vertices,services.surface_resolution,g.half_extent)
		check(image!=null and image.get_size().x<=FINISH.GRID_LIMIT and image.get_data().size()<=8450,"Derived atlas must be valid and bounded")
		var repeat := FINISH.bake(services.surface_vertices,services.surface_resolution,g.half_extent)
		check(repeat.get_data()==image.get_data(),"An identical heightfield must yield identical atlas bytes")
		var sha := digest(image.get_data())
		seen[sha]=true
		var terrain: MeshInstance3D = g.root.get_node("HeightfieldTerrain/TerrainVisual")
		var mat := terrain.material_override as ShaderMaterial
		check(mat!=null and (mat.get_shader_parameter("landform_finish")==true)==((want or g.district_version>=6) and g.landscape.preset!="performance"),"Material flags must honor v6 defaults, earlier opt-in and Performance")
		var district_image: Image = g.district.raster
		print("LANDMARK seed=",entry[2]," geometry=",digest(services.surface_vertices.to_byte_array()),
			" land=",digest(district_image.get_data())," crop=",g.landscape.battle_crop," landform=",sha)
		field.free()
		await process_frame
	check(seen.size()==3,"Different generated relief should have different procedural results")
	print("Terrain landform failures: ",failures)
	quit(0 if failures==0 else 1)

func digest(bytes: PackedByteArray) -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(bytes)
	return ctx.finish().hex_encode()