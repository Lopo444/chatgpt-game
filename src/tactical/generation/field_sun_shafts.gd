extends MeshInstance3D
## Clear-weather light shafts on renderers without native volumetrics.
const SHAFTS := preload("res://src/tactical/generation/field_sun_shafts.gdshader")

var direction_to_sun: Vector3
var haze_strength: float
var paint: ShaderMaterial

func setup(sun: DirectionalLight3D, strength: float) -> void:
    direction_to_sun = sun.global_basis.z.normalized()
    haze_strength = strength
    var quad := QuadMesh.new()
    quad.size = Vector2(2.,2.)
    mesh = quad
    custom_aabb = AABB(Vector3.ONE * -100000.,Vector3.ONE * 200000.)
    cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    gi_mode = GeometryInstance3D.GI_MODE_DISABLED
    paint = ShaderMaterial.new()
    paint.shader = SHAFTS
    paint.render_priority = -20
    paint.set_shader_parameter("sun_direction",direction_to_sun)
    paint.set_shader_parameter("sun_tint",sun.light_color.lerp(Color("ffe1b8"),.25))
    material_override = paint
    hide()

func _process(_delta: float) -> void:
    var viewport := get_viewport()
    if viewport is SubViewport and viewport.render_target_update_mode == SubViewport.UPDATE_DISABLED:
        hide()
        return
    var camera := viewport.get_camera_3d()
    if not camera or camera.projection != Camera3D.PROJECTION_PERSPECTIVE:
        hide()
        return
    var look := -camera.global_basis.z
    # Ordinary overhead command, looking away and very steep views cost no draw.
    var strength := haze_strength * smoothstep(-.42,-.12,look.y)
    strength *= smoothstep(.48,.81,look.dot(direction_to_sun))
    visible = strength > .002
    if visible:
        paint.set_shader_parameter("strength",strength)
        var size := viewport.get_visible_rect().size
        paint.set_shader_parameter("aspect",size.x / maxf(1.,size.y))
