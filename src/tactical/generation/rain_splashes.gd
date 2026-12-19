extends Node3D
## Short, pooled cosmetic contacts. No bodies, effects on simulation, or gameplay RNG.
const ATLAS := preload("res://assets/textures/vfx/tex_rain_splash_v01.png")
const CAPACITY := 16
const FRAMES := 16
const DURATION := .36
const INTERVAL := .05
const MAX_EYE_HEIGHT := 6.
const WORLD_MASK := 1

var terrain: TacticalTerrainServices
var rng := RandomNumberGenerator.new()
var sprites: Array[MeshInstance3D] = []
var frames: Array[StandardMaterial3D] = []
var remaining := PackedFloat32Array()
var interval_left := 0.
var near_ground := false

func _ready() -> void:
    set_physics_process(false)
    rng.seed = 80643
    # Sample inside each atlas tile so filtering does not blend adjacent frames.
    for frame in FRAMES:
        var paint := StandardMaterial3D.new()
        paint.albedo_texture = ATLAS
        paint.albedo_color = Color(.77,.86,.95,.50)
        paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        paint.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
        paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
        paint.uv1_scale = Vector3(126.,126.,512.)/512.
        paint.uv1_offset = Vector3((frame%4)*128.+1.,floori(frame/4.)*128.+1.,0.)/512.
        frames.append(paint)
    var mesh := QuadMesh.new()
    mesh.size = Vector2(.43,.33)
    mesh.center_offset = Vector3(0,.075,0)
    remaining.resize(CAPACITY)
    for i in CAPACITY:
        var sprite := MeshInstance3D.new()
        sprite.mesh = mesh
        sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        sprite.hide()
        sprites.append(sprite)
        add_child(sprite)

func set_active(active: bool) -> void:
    set_physics_process(active)
    if not active:
        reset_contacts()

func reset_contacts() -> void:
    near_ground = false
    interval_left = 0.
    remaining.fill(0.)
    for sprite in sprites:
        sprite.hide()

func _physics_process(delta: float) -> void:
    var camera := get_viewport().get_camera_3d()
    if not camera or camera.global_position.y-terrain.surface_height(camera.global_position) > MAX_EYE_HEIGHT:
        if near_ground:
            reset_contacts()
        return
    near_ground = true
    for i in CAPACITY:
        if remaining[i] <= 0.:
            continue
        remaining[i] -= delta
        if remaining[i] <= 0.:
            sprites[i].hide()
            continue
        var frame := clampi(int((1.-remaining[i]/DURATION)*FRAMES),0,FRAMES-1)
        if sprites[i].material_override != frames[frame]:
            sprites[i].material_override = frames[frame]
    interval_left -= delta
    if interval_left > 0.:
        return
    interval_left = INTERVAL
    var heading := -camera.global_basis.z
    heading.y = 0.
    if heading.length_squared() < .001:
        heading = Vector3.FORWARD
    heading = heading.normalized()
    for i in 2:
        var angle := rng.randf_range(-.56,.56)
        var distance := rng.randf_range(1.8,8.5)
        var point := camera.global_position+heading.rotated(Vector3.UP,angle)*distance
        try_contact(point)

func try_contact(point: Vector3) -> void:
    if maxf(absf(point.x),absf(point.z)) >= terrain.half_extent:
        return
    # Query only the environment. The first surface from above also rejects
    # contacts under solid roofs and avoids sprites on infantry and vehicles.
    var query := PhysicsRayQueryParameters3D.create(point+Vector3.UP*18.,point-Vector3.UP*8.,WORLD_MASK)
    var hit := get_world_3d().direct_space_state.intersect_ray(query)
    if hit.is_empty() or hit.position.y > point.y+.15 or hit.normal.y < .65 or terrain.route_weight(hit.position,false) == 0.:
        return
    for i in CAPACITY:
        if remaining[i] > 0.:
            continue
        remaining[i] = DURATION
        var sprite := sprites[i]
        sprite.global_position = hit.position + Vector3.UP*.025
        sprite.material_override = frames[0]
        sprite.show()
        return
