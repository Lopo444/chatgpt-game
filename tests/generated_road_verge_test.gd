extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures+=1
		printerr(message)

func run() -> void:
	for row in [[81214,"local","temperate"],[81211,"large","urban"]]:
		var f = FIELD.instantiate()
		f.map_seed=row[0]
		f.map_size=row[1]
		f.map_biome=row[2]
		f.strategic_region_metadata=""
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		var terrain: TacticalTerrainServices = f.terrain_services
		var district = f.battlefield_generator.district
		var shell: MeshInstance3D = f.battlefield_generator.root.get_node("HeightfieldTerrain/TerrainVisual")
		var mat := shell.material_override as ShaderMaterial
		var normals: bool = mat.get_shader_parameter("road_normals")
		check(mat.shader.code.contains("uniform bool coherent_verge = true") and
			mat.shader.code.contains("relief_weight = coherent_verge ? paved*mask : mask"),
			"Current terrain binds coherent visuals by default")
		check(normals == ("--quality=performance" not in OS.get_cmdline_user_args()),"Road normal preset remains unchanged")
		var track_pixels := 0
		var asphalt_pixels := 0
		var only_old_relief := 0
		var strong_paths := 0
		var untouched_land := 0
		# Follow actual road segment edges and centers, including raster texels
		# overwritten at junctions. Neutral breakup gives a repeatable CPU witness.
		for road in district.roads:
			var a: Vector2 = road.a
			var b: Vector2 = road.b
			var across := (b-a).normalized().orthogonal()
			for along in [.10,.30,.50,.70,.90]:
				for offset in [0.,.30,.50,.55,.65,1.25,2.]:
					var p: Vector2 = a.lerp(b,float(along))+across*(float(road.w)*float(offset))
					var zone: Color = district.sample(Vector3(p.x,0.,p.y))
					var edge := zone.r*6.-1.4
					var mask := smoothstep(-1.36,-.47,edge)
					var paved := smoothstep(-.52,.3,edge)*smoothstep(.3,.7,zone.g)
					if mask>.15 and zone.g>.21 and zone.g<.30:
						track_pixels+=1
						if is_zero_approx(paved):
							only_old_relief+=1
					if zone.r==0. and mask==0.:
						untouched_land+=1
					if paved>.96 and mask>.96:
						asphalt_pixels+=1
						if is_equal_approx(paved*mask,mask):
							strong_paths+=1
		check((row[0]!=81214 or track_pixels>0) and asphalt_pixels>0 and only_old_relief==track_pixels and strong_paths>0 and untouched_land>0,
			"Generated road pixels witness the off-asphalt relief leak and unchanged pavement core")
		var previous := hash([district.raster.get_data(),district.roads,district.battle_crop,terrain.surface_vertices,f.damage.snapshot(f)])
		var route: Array[Vector3] = f.navigation.route(f.blue_spawn,f.red_spawn,"vehicle")
		check(not route.is_empty(),"A genuine cross-field vehicle route exists before material A/B")
		mat.set_shader_parameter("coherent_verge",false)
		check(mat.get_shader_parameter("coherent_verge")==false,"Stock diagnostic material mode is available")
		var after := hash([district.raster.get_data(),district.roads,district.battle_crop,terrain.surface_vertices,f.damage.snapshot(f)])
		check(previous==after and route==f.navigation.route(f.blue_spawn,f.red_spawn,"vehicle"),
			"Material A/B leaves road paint, terrain, crops, save payload and navigation unchanged")
		print("Road seed ",row[0],": ",only_old_relief," dirt relief witnesses; ",strong_paths," exact asphalt cores; ",untouched_land," nonroad controls; geometry hash ",previous)
		f.free()
		await process_frame
	print("Road verge failures=",failures)
	quit(int(failures>0))
