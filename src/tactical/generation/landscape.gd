extends Node3D
## Presentation only. A field can be reconstructed from its established site and seed.
const ROOT := "res://assets/local_detail/land/"
static var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactical/landscape.json"))
var detailed := false
var sky_state := "clear"
var wet := 0.
var snow := 0.
var sun_hour := 0.
var breeze := 0.
var precipitation: GPUParticles3D
var climate := ""
var seed_offset: Vector2

func configure(g, sun: DirectionalLight3D, env: Environment) -> void:
    climate = g.biome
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
    detailed = OS.get_environment("FIELD_PORTABLE")!="1"
    var required := ["asphalt_06","brick_gravel","mossy_rock"]
    for pair in catalog.shells.values()+catalog.terrain.values():
        required.append_array(pair)
    for key in required:
        if detailed and (not ResourceLoader.exists(ROOT+key+".jpg") or not ResourceLoader.exists(ROOT+key+"_mask.png")):
            detailed = false
    var day := sin((sun_hour-6.)*PI/13.)
    var latitude: float = g.metadata.latitude
    var cloud := sky_state!="clear"
    sun.rotation_degrees = Vector3(-maxf(10.,day*(73.-absf(latitude)*.45)),(sun_hour-12.)*15.+(180 if latitude<0 else 0),0)
    sun.light_color = Color("fff9ed").lerp(Color("ffbf81"),(1.-day)*.78)
    sun.light_energy = .34 if cloud else .71+.33*day
    env.ambient_light_color = Color("b5c9dc") if cloud else Color("b2c8e6")
    env.ambient_light_energy = .96 if cloud else .82
    env.tonemap_exposure = .81 if snow==0. else .74
    env.fog_light_color = Color("b5c4cf") if cloud else Color("c7d7e0").lerp(Color("ffd7ad"),1.-day)
    configure_fog(g,env)
    env.fog_sky_affect = .67 if cloud else .24
    env.background_energy_multiplier = .66 if cloud else .88
    if detailed and not cloud:
        var daylight := ProceduralSkyMaterial.new()
        daylight.sky_top_color = Color("386998").lerp(Color("315777"),1.-day)
        daylight.sky_horizon_color = env.fog_light_color.lightened(.12)
        daylight.ground_horizon_color = daylight.sky_horizon_color
        daylight.ground_bottom_color = Color("595345")
        daylight.sun_angle_max = 9.
        env.sky.sky_material = daylight
    if detailed and snow>0 and ResourceLoader.exists(ROOT+"winter.hdr"):
        var panorama := PanoramaSkyMaterial.new()
        panorama.panorama = load(ROOT+"winter.hdr")
        panorama.energy_multiplier = .42
        env.sky.sky_material = panorama
    if (wet>0 or sky_state=="snow") and DisplayServer.get_name()!="headless":
        make_weather()
    set_process(precipitation!=null)

func bind(mat: ShaderMaterial, names: Array) -> void:
    for i in names.size():
        mat.set_shader_parameter("base"+str(i),load(ROOT+names[i]+".jpg"))
        mat.set_shader_parameter("data"+str(i),load(ROOT+names[i]+"_mask.png"))
    mat.set_shader_parameter("regional",true)
    mat.set_shader_parameter("wet",wet)
    mat.set_shader_parameter("snow",snow)

func ground(mat: ShaderMaterial) -> void:
    if not detailed:
        return
    bind(mat,catalog.terrain.get(climate,catalog.terrain.temperate))
    mat.set_shader_parameter("mapped",true)
    mat.set_shader_parameter("offset",seed_offset)
    mat.set_shader_parameter("arid",climate=="desert")
    mat.set_shader_parameter("pavement",load(ROOT+"asphalt_06.jpg"))
    mat.set_shader_parameter("shoulder",load(ROOT+"brick_gravel.jpg"))
    mat.set_shader_parameter("paving_data",load(ROOT+"asphalt_06_mask.png"))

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
    var volume := RenderingServer.get_current_rendering_method()=="forward_plus" and mist>.001
    env.fog_enabled = true
    env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
    env.fog_density = extinction*(.46 if volume else 1.)
    env.fog_height = .8
    env.fog_height_density = mist*(.3 if volume else .64)
    env.volumetric_fog_enabled = volume
    if volume:
        env.volumetric_fog_density = extinction*.54
        env.volumetric_fog_length = 156.
        env.volumetric_fog_anisotropy = .45
        env.volumetric_fog_albedo = env.fog_light_color
        env.volumetric_fog_ambient_inject = .68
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
    motion.direction = Vector3(.12,-1.,.02)
    motion.spread = 3. if wet else 21.
    motion.gravity = Vector3(.3,-3.,.18) if wet else Vector3(.2,-.12,0.)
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
    if not wet:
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
