extends Node3D
class_name TacticalOrderMarker
var lifetime := 0.9
func setup(color: Color) -> void:
    var mesh_instance := MeshInstance3D.new()
    var cylinder := CylinderMesh.new()
    cylinder.top_radius = 1.2
    cylinder.bottom_radius = 1.2
    cylinder.height = 0.08
    mesh_instance.mesh = cylinder
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mesh_instance.material_override = material
    add_child(mesh_instance)
func _process(delta: float) -> void:
    lifetime -= delta
    scale += Vector3.ONE * delta * 0.8
    if lifetime <= 0.0: queue_free()
