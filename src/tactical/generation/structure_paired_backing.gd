extends RefCounted
## A paired entry's separately authored backing belongs only to its closed pose.
## One low-cost collision box shares the actual backing AABB, not the entire wall.
const LEAF := preload("res://src/tactical/generation/structure_hinged_leaf.gd")

static func build(mesh: Mesh, offset: Vector3, layer: int) -> StaticBody3D:
    if not mesh or mesh.get_surface_count()!=1 or not offset.is_finite() \
            or layer<=0 or layer>0x80000000 or (layer&(layer-1))!=0 or (layer&6)!=0:
        return null
    var bounds := mesh.get_aabb()
    if not bounds.is_finite() or bounds.size.x<.05 or bounds.size.x>4. \
            or bounds.size.y<.05 or bounds.size.y>4. or bounds.size.z<.005 or bounds.size.z>.18:
        return null
    var backing := StaticBody3D.new()
    backing.name = "PairedEntryBacking"
    backing.position = offset
    backing.set_meta("closed_layer",layer)
    backing.set_meta("fitted_position",offset)
    backing.collision_layer = 0
    backing.collision_mask = 0
    var visual := MeshInstance3D.new()
    visual.name = "BackingVisual"
    visual.mesh = mesh
    backing.add_child(visual)
    var shape := CollisionShape3D.new()
    shape.name = "BackingCollider"
    var box := BoxShape3D.new()
    box.size = bounds.size
    shape.shape = box
    shape.position = bounds.get_center()
    backing.add_child(shape)
    backing.hide()
    return backing


static func try_toggle(a: StaticBody3D, b: StaticBody3D, backing: StaticBody3D,
        occupied_layers := 2|4) -> int:
    if not Engine.is_in_physics_frame() or not is_instance_valid(a) or not is_instance_valid(b) \
            or not is_instance_valid(backing) or not backing.is_inside_tree() \
            or backing.is_queued_for_deletion() or a==backing or b==backing \
            or a.get_parent()!=backing.get_parent() or b.get_parent()!=backing.get_parent():
        return LEAF.Toggle.INVALID
    var fitted: Variant = backing.get_meta("fitted_position",null)
    var visual := backing.get_node_or_null("BackingVisual") as MeshInstance3D
    var collider := backing.get_node_or_null("BackingCollider") as CollisionShape3D
    if not fitted is Vector3 or not backing.position.is_equal_approx(fitted)             or not backing.basis.is_equal_approx(Basis.IDENTITY) or not visual or not visual.mesh             or not visual.transform.is_equal_approx(Transform3D.IDENTITY) or not collider             or collider.disabled or not collider.shape is BoxShape3D:
        return LEAF.Toggle.INVALID
    var bounds := visual.mesh.get_aabb()
    if not bounds.is_finite() or not collider.shape.size.is_equal_approx(bounds.size)             or not collider.transform.is_equal_approx(Transform3D(Basis.IDENTITY,bounds.get_center())):
        return LEAF.Toggle.INVALID
    var layer: int = backing.get_meta("closed_layer",0)
    if layer<=0 or layer!=a.collision_layer or layer!=b.collision_layer:
        return LEAF.Toggle.INVALID
    var backing_hidden := not backing.visible
    if backing.collision_layer!=(0 if backing_hidden else layer):
        return LEAF.Toggle.INVALID
    var leaf_script := load("res://src/tactical/generation/structure_hinged_leaf.gd")
    if a.get_script()!=leaf_script or b.get_script()!=leaf_script or a.is_open!=backing_hidden:
        return LEAF.Toggle.INVALID
    var result := LEAF.try_toggle_pair(a,b,occupied_layers)
    if result==LEAF.Toggle.CLOSED:
        backing.visible = true
        backing.collision_layer = layer
    elif result==LEAF.Toggle.OPENED:
        backing.visible = false
        backing.collision_layer = 0
    return result
