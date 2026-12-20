extends RefCounted
## Presentation-only material for the existing non-district river plane.
const RIVER_SHADER := preload("res://src/tactical/generation/field_water.gdshader")

static func material_for(size_metres: Vector2, wetness: float, performance: bool) -> ShaderMaterial:
    var material := ShaderMaterial.new()
    material.shader = RIVER_SHADER
    material.set_shader_parameter("size_metres",size_metres)
    material.set_shader_parameter("wetness",clampf(wetness,0.,1.))
    material.set_shader_parameter("ripples_enabled",not performance)
    material.set_shader_parameter("directional_current",not performance and not "--core-stream-stock" in OS.get_cmdline_user_args())
    return material
