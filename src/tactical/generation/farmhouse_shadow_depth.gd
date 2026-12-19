extends RefCounted
## Narrow, opt-in Compatibility shadow receiver/caster proof for one verified exterior.
const NAME := &"FarmhouseShadowDepthProxy"
const DEPTH := .06

static func install(facade: MeshInstance3D, sun: DirectionalLight3D) -> void:
    if not is_instance_valid(facade) or not is_instance_valid(sun) or not sun.shadow_enabled:
        return
    if facade.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON or not facade.mesh \
            or facade.get_node_or_null(NodePath(NAME)) != null:
        return
    var emission := -sun.global_basis.z.normalized()
    if not emission.is_finite() or emission.length_squared()<.99 or emission.y>-.65:
        return
    var proxy := MeshInstance3D.new()
    proxy.name = NAME
    proxy.set_meta("farmhouse_shadow_depth_proxy",true)
    proxy.mesh = facade.mesh
    proxy.material_override = facade.material_override
    proxy.layers = facade.layers
    proxy.lod_bias = facade.lod_bias
    proxy.visibility_range_begin = facade.visibility_range_begin
    proxy.visibility_range_begin_margin = facade.visibility_range_begin_margin
    proxy.visibility_range_end = facade.visibility_range_end
    proxy.visibility_range_end_margin = facade.visibility_range_end_margin
    proxy.visibility_range_fade_mode = facade.visibility_range_fade_mode
    proxy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
    facade.add_child(proxy,false,Node.INTERNAL_MODE_BACK)
    proxy.global_transform = Transform3D(facade.global_basis,facade.global_position+emission*DEPTH)
    facade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func restore(shell: Node3D) -> void:
    var home := shell.get_node_or_null("FarmhouseExterior") as MeshInstance3D
    if home == null:
        return
    var proxy := home.get_node_or_null(NodePath(NAME)) as MeshInstance3D
    if proxy == null or not proxy.get_meta("farmhouse_shadow_depth_proxy",false):
        return
    home.remove_child(proxy)
    proxy.queue_free()
    home.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
