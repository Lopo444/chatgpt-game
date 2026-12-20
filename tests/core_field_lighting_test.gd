extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const LIGHT := preload("res://src/tactical/generation/field_lighting_response.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		failures+=1
		printerr(reason)

func run() -> void:
	var sun := DirectionalLight3D.new()
	var env := Environment.new()
	env.fog_density=.04
	env.volumetric_fog_density=.09
	LIGHT.apply(sun,env,"temperate","clear",12.,true,true)
	var clear := sun.light_energy
	check(env.tonemap_mode==Environment.TONE_MAPPER_FILMIC and clear>1.,"Forward clear has a filmic highlight shoulder.")
	LIGHT.apply(sun,env,"temperate","overcast",12.,false,false)
	check(sun.light_energy<clear*.5 and env.ambient_light_energy>.7 and is_equal_approx(env.tonemap_exposure,.87),
		"Overcast lowers sun energy while retaining cool diffuse fill.")
	LIGHT.apply(sun,env,"snow","snow",10.,false,false)
	check(is_equal_approx(env.tonemap_exposure,.77) and is_equal_approx(env.fog_density,.04)
		and is_equal_approx(env.volumetric_fog_density,.09),"Snow protects highlights without changing fog density.")
	sun.free()

	var options := OS.get_cmdline_user_args()
	var pilot := LIGHT.STOCK_FLAG not in options and "--quality=performance" not in options and "--field-lighting-off" not in options
	for row in [["temperate",81210],["forest",81213],["snow",81212]]:
		var field = FIELD.instantiate()
		field.map_size="small"
		field.map_biome=row[0]
		field.map_seed=row[1]
		field.strategic_region_metadata=""
		root.add_child(field)
		field.set_physics_process(false)
		var g = field.battlefield_generator
		var sky = g.landscape
		check(sky.core_lighting_used==pilot,"Regular battle preset did not respect core lighting gate.")
		check(sky.atmosphere.fog_enabled and is_finite(sky.extinction),"Battle atmosphere is missing.")
		var sites: Array = g.district.accepted.duplicate()
		var grid = field.terrain_services.surface_vertices
		var trace: float = sky.transmittance(Vector3.ZERO,Vector3(24.,1.,0.))
		print("CORE_WORLD seed=",row[1]," layout=",hash(g.district.raster.get_data())," height=",hash(grid),
			" sites=",hash(sites)," crop=",sky.battle_crop," weather=",sky.sky_state," visibility=",trace)
		field.free()
		await process_frame
	print("Core lighting verified: pilot=",pilot," errors=",failures)
	quit(0 if failures==0 else 1)