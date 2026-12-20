extends Node3D
## Presentation only. A field can be reconstructed from its established site and seed.
const CROPS := preload("res://src/tactical/generation/crop_fields.gd")
const FIELD_MATERIALS := preload("res://src/tactical/generation/field_materials.gd")
const ROOT := "res://assets/local_detail/land/"
const RAIN_BED := preload("res://assets/audio/sfx/sfx_rain_bed_v01.ogg")
const FARM_ALBEDO := preload("res://assets/textures/ground/farm_soil_diff_2k.jpg")
const CROP_SOILS := [
    ["res://assets/textures/ground/farm_soil_diff_2k.jpg","res://assets/textures/ground/farm_soil_nor_gl_1k.jpg"],
    ["res://assets/textures/ground/farm_furrows_diff_1k.jpg","res://assets/textures/ground/farm_furrows_nor_gl_1k.jpg"],
    ["res://assets/textures/ground/dry_mud_field_001_diff_2k.jpg","res://assets/textures/ground/dry_mud_field_001_nor_gl_1k.jpg"]
]
const REGIONAL_GRASS_GRADE := {
    "temperate":Vector3(.90,1.0,.82),"forest":Vector3(.77,.91,.78),
    "coastal":Vector3(.98,.99,.79),"urban":Vector3(.93,.98,.86)
}
const FIELD_SKY := preload("res://src/tactical/generation/field_sky.gdshader")
const CLIMATE_SCANS := {
    "snow": ["res://assets/textures/ground/snow_03_diff_1k.jpg","res://assets/textures/ground/snow_03_nor_gl_1k.jpg"],
    "desert": ["res://assets/textures/ground/sand_03_diff_1k.jpg","res://assets/textures/ground/sand_03_nor_gl_1k.jpg"]
}
const CLEAR_SKY := {
    "temperate": [Color("487daf"),Color("a9c1d2"),.29],
    "forest": [Color("406f99"),Color("adc0c7"),.36],
    "coastal": [Color("4a88b1"),Color("b6d1d8"),.33],
    "urban": [Color("5b7e9b"),Color("c3c9cb"),.32],
    "desert": [Color("3b73a8"),Color("d6c6a8"),.13],
    "snow": [Color("628fb4"),Color("bed3df"),.27]
}

var battle_crop := -1
const GRASS_ALBEDO := preload("res://assets/textures/ground/sparse_grass_diff_2k.jpg")
const RAIN_STREAK := preload("res://assets/textures/vfx/tex_rain_streak_v01.png")
const SUN_SHAFTS := preload("res://src/tactical/generation/field_sun_shafts.gd")
const RAIN_BUS := &"Field Rain"
const OPEN_RAIN_DB := -16.
const COVERED_RAIN_DB := -27.
const OPEN_CUTOFF := 12000.
const COVERED_CUTOFF := 650.
const COVER_SAMPLE_SECONDS := .10
const WORLD_MASK := 1
static var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactical/landscape.json"))
var optional_art := true
var keep_private_shell_layout := false
var terrain_material_source := "procedural"
var road_material_source := "bundled"
var material_pairs := {}
var sky_state := "clear"
var wet := 0.
var snow := 0.
var sun_hour := 0.
var breeze := 0.
var precipitation: GPUParticles3D
var rain_ambience: AudioStreamPlayer
var rain_filter: AudioEffectLowPassFilter
var rain_covered := false
var cover_timer := 0.
var cover_blend := 0.
var rain_splashes: Node3D
var pilot_enabled := true
var climate := ""
var seed_offset: Vector2
var wind := Vector2.RIGHT
var rows := Vector2.RIGHT
var preset := "balanced"
var fir_distance := 178
var shadow_range := 184
var forward := false
const StratifiedSky := preload("res://src/tactical/generation/stratified_sky_atlas.gd")
var sky_map_seed: int
var layered_core_sky := false
const CoreLight := preload("res://src/tactical/generation/field_lighting_response.gd")
var core_lighting_used := false
var lighting_enabled := true
var climate_visuals := true
var sun_shafts: MeshInstance3D

func configure_quality(sun: DirectionalLight3D, env: Environment) -> void:
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--quality=") and arg.get_slice("=",1) in ["performance","balanced","high"]:
            preset = arg.get_slice("=",1)
    forward = RenderingServer.get_current_rendering_method()=="forward_plus"
    var lite := preset=="performance"
    var high := preset=="high" and forward
    fir_distance = 104 if lite else (226 if high else 178)
    shadow_range = 118 if lite else (264 if high else 175)
    var cascades := forward and not lite
    sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if cascades else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
    sun.directional_shadow_split_1 = .061 if cascades else .18
    sun.directional_shadow_split_2 = .19
    sun.directional_shadow_split_3 = .46
    sun.directional_shadow_max_distance = shadow_range
    sun.directional_shadow_fade_start = .79
    sun.directional_shadow_blend_splits = not lite
    sun.shadow_bias = .042
    sun.shadow_normal_bias = .76
    sun.light_angular_distance = .52 if high else 0.
    if forward and is_inside_tree():
        get_viewport().msaa_3d = Viewport.MSAA_DISABLED if lite else (Viewport.MSAA_4X if high else Viewport.MSAA_2X)
    if cascades:
        env.ssao_enabled = true
        env.ssao_radius = .82 if high else .49
        env.ssao_intensity = 1.36
        env.ssao_detail = .69 if high else .38
        env.ssao_light_affect = .14
        env.ssao_sharpness = .91

func weather_parameters(mat: ShaderMaterial) -> void:
    mat.set_shader_parameter("wet",wet)
    mat.set_shader_parameter("snow",snow)


func configure(g, sun: DirectionalLight3D, env: Environment) -> void:
    lighting_enabled = not "--field-lighting-off" in OS.get_cmdline_user_args()
    climate_visuals = not "--field-climate-off" in OS.get_cmdline_user_args()
    configure_quality(sun,env)
    set_physics_process(false)
    pilot_enabled = not "--weather-pilot-off" in OS.get_cmdline_user_args()
    climate = g.biome
    sky_map_seed = g.seed_value
    layered_core_sky = false
    if g.district:
        rows = Vector2.from_angle(g.district.field_angle)
        battle_crop = g.district.battle_crop
    var roll := RandomNumberGenerator.new()
    roll.seed = hash([g.seed_value,g.metadata.region_id,catalog.revision])
    seed_offset = Vector2(roll.randf_range(-80,80),roll.randf_range(-80,80))
    var possible := ["clear","clear","overcast","fog","rain","clear"]
    if climate=="desert":
        possible = ["clear","overcast","clear"]
    sky_state = "snow" if climate=="snow" else possible[roll.randi()%possible.size()]
    sun_hour = roll.randf_range(8.1,17.35)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--weather=") and arg.get_slice("=",1) in ["clear","overcast","fog","rain","snow"]:
            sky_state = arg.get_slice("=",1)
        if arg.begins_with("--hour=") and arg.get_slice("=",1).is_valid_float():
            sun_hour = clampf(float(arg.get_slice("=",1)),7.,18.)
    if g.saved_weather:
        sky_state = g.saved_weather.state
        sun_hour = g.saved_weather.hour
    wet = 1. if sky_state=="rain" else 0.
    snow = 1. if climate=="snow" or sky_state=="snow" else 0.
    breeze = roll.randf_range(.38,.93)+wet*.65
    wind = Vector2.from_angle(roll.randf_range(-PI,PI))
    optional_art = OS.get_environment("FIELD_PORTABLE")!="1"
    keep_private_shell_layout = optional_art and private_shell_layout_available()
    var day := sin((sun_hour-6.)*PI/13.)
    var latitude: float = g.metadata.latitude
    var cloud := sky_state!="clear"
    sun.rotation_degrees = Vector3(-maxf(10.,day*(73.-absf(latitude)*.45)),(sun_hour-12.)*15.+(180 if latitude<0 else 0),0)
    sun.light_color = Color("fff9ed").lerp(Color("ffbf81"),(1.-day)*.78)
    sun.light_energy = .39 if cloud else .83+.45*day
    env.ambient_light_color = Color("b5c9dc") if cloud else Color("b2c8e6")
    env.ambient_light_energy = .87 if cloud else .65+.09*day
    env.tonemap_exposure = .83 if snow==0. else .74
    env.fog_light_color = Color("b5c4cf") if cloud else Color("c7d7e0").lerp(Color("ffd7ad"),1.-day)
    env.fog_sun_scatter = .06 if cloud else .095
    configure_fog(g,env)
    env.fog_sky_affect = .67 if cloud else .24
    configure_indirect_and_shafts(sun,env,cloud)
    env.background_energy_multiplier = .66 if cloud else .88
    core_lighting_used = lighting_enabled and preset!="performance" and CoreLight.STOCK_FLAG not in OS.get_cmdline_user_args()
    if core_lighting_used:
        CoreLight.apply(sun,env,climate,sky_state,sun_hour,forward,preset=="high")
    if climate_visuals:
        configure_visual_sky(sun,env,day)
    else:
        configure_legacy_sky(env,day,cloud)
    if (wet>0 or sky_state=="snow") and DisplayServer.get_name()!="headless":
        make_weather()
        if wet > 0. and pilot_enabled:
            make_rain_ambience()
            if preset != "performance" and not "--rain-splashes-off" in OS.get_cmdline_user_args():
                rain_splashes = preload("res://src/tactical/generation/rain_splashes.gd").new()
                rain_splashes.terrain = g.terrain_services
                add_child(rain_splashes)
    set_process(precipitation!=null)

func configure_legacy_sky(env: Environment, day: float, cloud: bool) -> void:
    # Fixed-camera A/B against the former presentation; no changes to weather.
    if not cloud and env.sky.sky_material is ProceduralSkyMaterial:
        var daylight := ProceduralSkyMaterial.new()
        daylight.sky_top_color = Color("386998").lerp(Color("315777"),1.-day)
        daylight.sky_horizon_color = env.fog_light_color.lightened(.12)
        daylight.ground_horizon_color = daylight.sky_horizon_color
        daylight.ground_bottom_color = Color("595345")
        daylight.sun_angle_max = 9.
        env.sky.sky_material = daylight
    if optional_art and snow>0. and ResourceLoader.exists(ROOT+"winter.hdr"):
        var panorama := PanoramaSkyMaterial.new()
        panorama.panorama = load(ROOT+"winter.hdr")
        panorama.energy_multiplier = .42
        env.sky.sky_material = panorama


func configure_visual_sky(sun: DirectionalLight3D, env: Environment, day: float) -> void:
    var palette: Array = CLEAR_SKY.get(climate,CLEAR_SKY.temperate)
    var top: Color = palette[0]
    var horizon: Color = palette[1]
    var cover: float = palette[2]
    var clouds := Color("e7edf2")
    var sun_power := 1.0
    if sky_state == "clear":
        var low_light := 1.-smoothstep(.22,.95,day)
        top = top.lerp(Color("354d83"),low_light*.48)
        horizon = horizon.lerp(Color("efbe94"),low_light*.69)
        clouds = clouds.lerp(Color("f3ccaa"),low_light*.56)
    else:
        cover = {"rain":.95,"fog":.85,"overcast":.83,"snow":.92}.get(sky_state,.84)
        var storm_top: Color = {
            "rain":Color("526476"),"fog":Color("94a6ab"),
            "overcast":Color("788594"),"snow":Color("8295a4")
        }.get(sky_state,Color("788594"))
        top = storm_top.lerp(top,.16)
        horizon = env.fog_light_color.lerp(horizon,.25)
        clouds = horizon.lerp(top,.30)
        sun_power = .10 if sky_state=="overcast" else .025
    if preset == "performance":
        # Same atmosphere palette without custom per-pixel clouds.
        var simple := ProceduralSkyMaterial.new()
        simple.sky_top_color = top
        simple.sky_horizon_color = horizon
        simple.ground_horizon_color = horizon
        simple.ground_bottom_color = Color("5e5b4d")
        simple.sun_angle_max = 8. if sky_state=="clear" else 0.
        env.sky.sky_material = simple
        return
    var detailed_sky := ShaderMaterial.new()
    detailed_sky.shader = FIELD_SKY
    detailed_sky.set_shader_parameter("zenith",top)
    detailed_sky.set_shader_parameter("horizon",horizon)
    detailed_sky.set_shader_parameter("cloud_tint",clouds)
    detailed_sky.set_shader_parameter("sunlight",sun.light_color)
    detailed_sky.set_shader_parameter("sun_direction",sun.global_basis.z.normalized())
    detailed_sky.set_shader_parameter("sun_power",sun_power)
    detailed_sky.set_shader_parameter("cloud_amount",cover)
    detailed_sky.set_shader_parameter("cloud_phase",seed_offset * .0625)
    if StratifiedSky.FLAG_OFF not in OS.get_cmdline_user_args():
        var atlas := StratifiedSky.build(sky_map_seed)
        if atlas:
            detailed_sky.set_shader_parameter("cloud_layers",ImageTexture.create_from_image(atlas))
            detailed_sky.set_shader_parameter("cloud_wind",wind)
            detailed_sky.set_shader_parameter("layer_profile",StratifiedSky.profile(sky_state))
            detailed_sky.set_shader_parameter("layered_weather",true)
            layered_core_sky=true
    env.sky.sky_material = detailed_sky


func configure_indirect_and_shafts(sun: DirectionalLight3D, env: Environment, cloud: bool) -> void:
    if not lighting_enabled or preset == "performance":
        return
    # A modest ground-colored ambient bounce works without extra lights on GL.
    var ground := Color("b4a584")
    match climate:
        "desert": ground = Color("d6af82")
        "snow": ground = Color("d2ddeb")
        "forest": ground = Color("949a76")
        "urban": ground = Color("a4a6a2")
    env.ambient_light_color = env.ambient_light_color.lerp(ground,.16 if cloud else .28)
    if forward and preset == "high":
        # Actual view-dependent color bounce. Keep it local; no world voxel cache.
        env.ssil_enabled = true
        env.ssil_radius = 2.2
        env.ssil_intensity = .55
        env.ssil_sharpness = .92
        env.ssil_normal_rejection = .9
        if env.volumetric_fog_enabled:
            sun.light_volumetric_fog_energy = 1. if cloud else 2.55
    if cloud or env.volumetric_fog_enabled or DisplayServer.get_name() == "headless":
        return
    var low_sun := 1. - smoothstep(.35,.72,sun.global_basis.z.y)
    if low_sun > .03:
        sun_shafts = SUN_SHAFTS.new()
        sun_shafts.setup(sun,low_sun*.32)
        add_child(sun_shafts)


func private_shell_layout_available() -> bool:
    # Only the pre-existing full private kit may swap the authored shell hierarchy.
    # Shell metadata is read by simulation; never infer it from a cosmetic fallback.
    var required := ["asphalt_06","brick_gravel","mossy_rock"]
    for family in catalog.shells.values()+catalog.terrain.values():
        required.append_array(family)
    for key in required:
        if not (ResourceLoader.exists(ROOT+key+".jpg","Texture2D") and ResourceLoader.exists(ROOT+key+"_mask.png","Texture2D")):
            return false
    return true

func optional_pair(key: String) -> Array:
    if not optional_art:
        return []
    if not material_pairs.has(key):
        var color := ROOT+key+".jpg"
        var data := ROOT+key+"_mask.png"
        var pair := []
        if ResourceLoader.exists(color,"Texture2D") and ResourceLoader.exists(data,"Texture2D"):
            var albedo := load(color) as Texture2D
            var packed := load(data) as Texture2D
            if albedo and packed:
                pair = [albedo,packed]
        material_pairs[key] = pair
    return material_pairs[key]

func bind(mat: ShaderMaterial, names: Array) -> bool:
    var pairs: Array = []
    for key in names:
        var pair := optional_pair(key)
        if pair.is_empty():
            return false
        pairs.append(pair)
    for i in pairs.size():
        mat.set_shader_parameter("base"+str(i),pairs[i][0])
        mat.set_shader_parameter("data"+str(i),pairs[i][1])
    mat.set_shader_parameter("regional",true)
    weather_parameters(mat)
    return true

func cottage_material(kind: String, style: int) -> ShaderMaterial:
    var mat: ShaderMaterial = FIELD_MATERIALS.cottage(style,kind,optional_pair(
        "brick_wall_04" if kind=="brick" else "damaged_plaster"),optional_pair("roof_tiles"),
        preset!="performance")
    weather_parameters(mat)
    return mat

func log_material_coverage() -> void:
    if not "--report-field-materials" in OS.get_cmdline_user_args():
        return
    var wall := "brick_wall_04" if not optional_pair("brick_wall_04").is_empty() else "bundled brick"
    var plaster := "damaged_plaster" if not optional_pair("damaged_plaster").is_empty() else "bundled plaster"
    var roof := "roof_tiles" if not optional_pair("roof_tiles").is_empty() else "bundled tile"
    print("Field materials: terrain=",terrain_material_source," road=",road_material_source,
        " cottage walls=",wall,"/",plaster," roof=",roof," optional_art=",optional_art)

func ground(mat: ShaderMaterial) -> void:
    terrain_material_source = "procedural"
    weather_parameters(mat)
    mat.set_shader_parameter("row_axis",rows)
    mat.set_shader_parameter("detail_level",0 if preset=="performance" else (2 if preset=="high" and forward else 1))
    mat.set_shader_parameter("arid",climate=="desert")
    mat.set_shader_parameter("puddle_finish",preset!="performance" and not "--core-puddles-stock" in OS.get_cmdline_user_args())
    mat.set_shader_parameter("battle_crop",battle_crop)
    if battle_crop>=0:
        mat.set_shader_parameter("region_grass_grade",REGIONAL_GRASS_GRADE.get(climate,Vector3.ONE))
        mat.set_shader_parameter("crop_row_spacing",CROPS.ROW_SPACING[battle_crop])
    mat.set_shader_parameter("climate_surface",0)
    mat.set_shader_parameter("climate_scans",false)
    if (not climate_visuals or snow==0.) and climate in ["temperate","forest","coastal","urban"]:
        mat.set_shader_parameter("near_surfaces",true)
        var soil_family: Array = CROP_SOILS[battle_crop if battle_crop>=0 else 0]
        var crop_albedo: Texture2D = FARM_ALBEDO if battle_crop<=0 else load(soil_family[0])
        mat.set_shader_parameter("farm_albedo",crop_albedo)
        mat.set_shader_parameter("grass_albedo",GRASS_ALBEDO)
        if preset!="performance":
            mat.set_shader_parameter("farm_normal",load(soil_family[1]))
            mat.set_shader_parameter("grass_normal",load("res://assets/textures/ground/sparse_grass_nor_gl_1k.jpg"))
    if climate_visuals and (snow>0. or climate=="desert"):
        # Dedicated climate colors and near scans replace the optional generic
        # trio for these two surfaces; no new texture units are required.
        var cold := snow>0.
        var family: Array = CLIMATE_SCANS["snow" if cold else "desert"]
        mat.set_shader_parameter("climate_surface",1 if cold else 2)
        mat.set_shader_parameter("mapped",false)
        if preset!="performance":
            var maps_available := ResourceLoader.exists(family[0],"Texture2D") and ResourceLoader.exists(family[1],"Texture2D")
            if maps_available:
                mat.set_shader_parameter("base0",load(family[0]))
                mat.set_shader_parameter("data0",load(family[1]))
                mat.set_shader_parameter("climate_scans",true)
                terrain_material_source = "bundled snow" if cold else "bundled sand"
    elif bind(mat,catalog.terrain.get(climate,catalog.terrain.temperate)):
        mat.set_shader_parameter("mapped",true)
        mat.set_shader_parameter("offset",seed_offset)
        terrain_material_source = "regional"
    elif mat.get_shader_parameter("mapped") == true:
        terrain_material_source = "legacy"
    var asphalt := optional_pair("asphalt_06")
    var verge := optional_pair("brick_gravel")
    FIELD_MATERIALS.bind_roads(mat,asphalt,verge,preset!="performance")
    road_material_source = "bundled" if asphalt.is_empty() else "regional"

# Banks are generated on all renderers, including headless hosts. Only the
# rendering backend varies. Keep extinction independent of the player camera.
var banks: Array[Vector4] = []
var extinction := 0.
var mist := 0.
var atmosphere: Environment

func configure_fog(g, env: Environment) -> void:
    atmosphere = env
    var morning := 1.-smoothstep(7.2,10.,sun_hour)
    extinction = {"fog":.024,"rain":.007,"overcast":.002,"snow":.009}.get(sky_state,.00088)
    mist = (.0025 if climate=="forest" else .0)+morning*.006
    mist += {"fog":.021,"snow":.005,"rain":.003}.get(sky_state,0.)
    var rng := RandomNumberGenerator.new()
    rng.seed = g.seed_value+2821
    var shaft_haze := lighting_enabled and sky_state=="clear" and (morning>.10 or sun_hour>15.7)
    var volume := forward and preset=="high" and (mist>.001 or shaft_haze)
    env.fog_enabled = true
    env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
    var haze := .55 if sky_state=="clear" else 1.
    env.fog_density = extinction*(.46 if volume else 1.)*haze
    env.fog_height = .8
    env.fog_height_density = mist*(.3 if volume else .64)
    env.volumetric_fog_enabled = volume
    if volume:
        env.volumetric_fog_density = maxf(extinction*.54*haze,.0022 if shaft_haze else 0.)
        env.volumetric_fog_length = 104. if shaft_haze else 156.
        env.volumetric_fog_anisotropy = .68 if shaft_haze else .45
        env.volumetric_fog_albedo = env.fog_light_color
        env.volumetric_fog_ambient_inject = .36 if shaft_haze else .68
        env.volumetric_fog_sky_affect = .52 if shaft_haze else 1.
        env.volumetric_fog_temporal_reprojection_enabled = true
    if mist<.001:
        return
    var texture: NoiseTexture3D
    if volume:
        var noise := FastNoiseLite.new()
        noise.seed = g.seed_value
        noise.frequency = .095
        noise.fractal_octaves = 3
        texture = NoiseTexture3D.new()
        texture.width = 32
        texture.height = 32
        texture.depth = 32
        texture.noise = noise
    for i in 9:
        var span: float = minf(g.half_extent,135.) if i<3 else g.half_extent
        var bottom := Vector3(0,INF,0)
        for trial in 6:
            var p := Vector3(rng.randf_range(-span,span),0,rng.randf_range(-span,span))
            p.y = g.terrain_services.elevation_at(p)
            if p.y<bottom.y:
                bottom = p
        var radius := rng.randf_range(23.,58.)
        banks.append(Vector4(bottom.x,bottom.y+1.,bottom.z,radius))
        if volume:
            var bank := FogVolume.new()
            bank.shape = RenderingServer.FOG_VOLUME_SHAPE_ELLIPSOID
            bank.position = bottom+Vector3.UP
            bank.size = Vector3(radius*2.,9.,radius*2.)
            var medium := FogMaterial.new()
            medium.density = mist*3.
            medium.albedo = env.fog_light_color
            medium.density_texture = texture
            medium.edge_fade = .46
            bank.material = medium
            add_child(bank)

func density(p: Vector3) -> float:
    var value := extinction+mist*.55*clampf(1.-p.y*.14,0.,1.4)
    for bank in banks:
        var dist := Vector2(p.x-bank.x,p.z-bank.z).length_squared()/(bank.w*bank.w)
        dist += (p.y-bank.y)*(p.y-bank.y)/20.25
        value += mist*1.45*maxf(0.,1.-dist)
    return value

func transmittance(a: Vector3,b: Vector3) -> float:
    if mist<.001:
        return exp(-extinction*a.distance_to(b))
    var avg := (density(a)+2.*density(a.lerp(b,.5))+density(b))*.25
    return exp(-avg*a.distance_to(b))

func make_rain_ambience() -> void:
    rain_ambience = AudioStreamPlayer.new()
    rain_ambience.name = "RainAmbience"
    var loop := RAIN_BED.duplicate() as AudioStreamOggVorbis
    loop.loop = true
    rain_ambience.stream = loop
    rain_ambience.volume_db = OPEN_RAIN_DB
    var bus := AudioServer.get_bus_index(RAIN_BUS)
    if bus >= 0 and AudioServer.get_bus_effect_count(bus) > 0:
        rain_filter = AudioServer.get_bus_effect(bus,0) as AudioEffectLowPassFilter
        if rain_filter:
            rain_ambience.bus = RAIN_BUS
    add_child(rain_ambience)

func set_weather_active(active: bool) -> void:
    if rain_splashes:
        rain_splashes.set_active(active)
    if not rain_ambience:
        return
    set_physics_process(active)
    if active and not rain_ambience.playing:
        rain_covered = false
        cover_blend = 0.
        cover_timer = 0.
        apply_rain_mix()
        rain_ambience.play()
    elif not active:
        rain_ambience.stop()

func _physics_process(dt: float) -> void:
    cover_timer -= dt
    if cover_timer <= 0.:
        cover_timer = COVER_SAMPLE_SECONDS
        var camera := get_viewport().get_camera_3d()
        rain_covered = camera != null and has_overhead_cover(camera.global_position)
    var target := 1. if rain_covered else 0.
    var next := move_toward(cover_blend,target,dt*3.4)
    if next != cover_blend:
        cover_blend = next
        apply_rain_mix()

func has_overhead_cover(eye: Vector3) -> bool:
    # Static world only; units and vehicles use separate layers.
    var query := PhysicsRayQueryParameters3D.create(eye+Vector3.UP*.05,eye+Vector3.UP*16.,WORLD_MASK)
    query.hit_from_inside = true
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    return not hit.is_empty() and (hit.normal.y < -.25 or hit.normal == Vector3.ZERO)

func apply_rain_mix() -> void:
    rain_ambience.volume_db = lerpf(OPEN_RAIN_DB,COVERED_RAIN_DB,cover_blend)
    if rain_filter:
        rain_filter.cutoff_hz = OPEN_CUTOFF * pow(COVERED_CUTOFF/OPEN_CUTOFF,cover_blend)

func make_weather() -> void:
    precipitation = GPUParticles3D.new()
    precipitation.amount = 1450 if wet else 980
    precipitation.lifetime = 1.1 if wet else 5.
    precipitation.preprocess = precipitation.lifetime
    precipitation.visibility_aabb = AABB(Vector3(-18,-18,-18),Vector3(36,36,36))
    precipitation.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var motion := ParticleProcessMaterial.new()
    motion.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
    motion.emission_box_extents = Vector3(12.,.45,12.)
    motion.direction = Vector3(wind.x*breeze*.14,-1.,wind.y*breeze*.14)
    motion.spread = 3. if wet else 21.
    motion.gravity = Vector3(wind.x*.28,-3. if wet else -.12,wind.y*.28)
    motion.initial_velocity_min = 13. if wet else 1.7
    motion.initial_velocity_max = 16. if wet else 2.4
    precipitation.process_material = motion
    var streak := QuadMesh.new()
    streak.size = Vector2(.012,.29) if wet else Vector2(.032,.032)
    var paint := StandardMaterial3D.new()
    paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    paint.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
    paint.albedo_color = Color(.81,.89,.97,.22) if wet else Color(1,1,1,.83)
    if wet and pilot_enabled:
        # Reuse the original emitter and particle budget; soften only its draw pass.
        streak.size = Vector2(.14,.36)
        paint.albedo_texture = RAIN_STREAK
        paint.albedo_color.a = .44
    elif not wet:
        var flake := GradientTexture2D.new()
        flake.width = 16
        flake.height = 16
        flake.fill = GradientTexture2D.FILL_RADIAL
        flake.fill_from = Vector2(.5,.5)
        flake.fill_to = Vector2(1.,.5)
        flake.gradient = Gradient.new()
        flake.gradient.colors = PackedColorArray([Color.WHITE,Color(1.,1.,1.,0.)])
        paint.albedo_texture = flake
    streak.material = paint
    precipitation.draw_pass_1 = streak
    precipitation.local_coords = true
    add_child(precipitation)

func _process(_dt: float) -> void:
    var cam := get_viewport().get_camera_3d()
    if cam:
        precipitation.visible = cam.global_position.y<28.
        precipitation.global_position = cam.global_position+Vector3.UP*(8. if wet else 6.)-cam.global_basis.z*4.
