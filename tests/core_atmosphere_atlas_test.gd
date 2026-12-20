extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const SKY := preload("res://src/tactical/generation/stratified_sky_atlas.gd")
var fails := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	if not ok:
		fails+=1
		printerr(note)

func run() -> void:
	var a := SKY.build(81210)
	var b := SKY.build(81210)
	var c := SKY.build(81211)
	check(a.get_data()==b.get_data() and a.get_data()!=c.get_data(),"Cloud atlas must be repeatable and vary across seeds.")
	check(a.get_format()==Image.FORMAT_RG8 and a.get_size()==Vector2i(128,128) and a.has_mipmaps(),"Cloud atlas must fit the two-channel mipmapped budget.")
	check(a.get_data().size()<44000,"Unexpected per-field sky texture size.")
	check(SKY.profile("clear").x>SKY.profile("rain").x and SKY.profile("clear").w>SKY.profile("fog").w,
		"Clear must have a higher cloud cutoff than rain; fog should mute upper detail.")
	var args := OS.get_cmdline_user_args()
	var enabled := SKY.FLAG_OFF not in args and "--quality=performance" not in args and "--field-climate-off" not in args
	for sample in [[81210,"temperate"],[81213,"forest"],[81212,"snow"]]:
		var field = FIELD.instantiate()
		field.map_seed=sample[0]
		field.map_size="small"
		field.map_biome=sample[1]
		field.strategic_region_metadata=""
		root.add_child(field)
		field.set_physics_process(false)
		var gen = field.battlefield_generator
		var climate = gen.landscape
		var material: Material = climate.atmosphere.sky.sky_material
		check(climate.layered_core_sky==enabled,"Regular field did not honor the atmosphere setting.")
		if enabled:
			check(material is ShaderMaterial and material.get_shader_parameter("layered_weather")==true
				and material.get_shader_parameter("layer_profile")==SKY.profile(climate.sky_state)
				and material.get_shader_parameter("cloud_layers") is ImageTexture,"Expected the two-layer sky bound to real weather.")
		if "--quality=performance" in args:
			check(material is ProceduralSkyMaterial,"Performance must keep its simple existing sky.")
		print("ATMOSPHERE CORE seed=",sample[0]," type=",climate.sky_state," visibility=",
			climate.transmittance(Vector3.ZERO,Vector3(74.,2.,0.))," geometry=",hash(field.terrain_services.surface_vertices),
			" cover=",hash(gen.district.raster.get_data()))
		field.free()
		await process_frame
	print("Core atmosphere atlas verified: enabled=",enabled," failures=",fails)
	quit(int(fails!=0))