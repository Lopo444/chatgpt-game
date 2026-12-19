extends RefCounted
## A cheap admission check, not a pathfinder. Aperture and capsule are upright,
## unscaled, and expressed relative to the finished floor in the same metres.
## A passing gate still needs actual movement, grade and door pose validation.
const CLEARANCE := .02

static func fits_standing(opening: Rect2, shape: CapsuleShape3D,
        capsule_offset: Vector3, centerline := 0.) -> bool:
    if not shape or not opening.is_finite() or not opening.end.is_finite() \
            or not capsule_offset.is_finite() or not is_finite(centerline) \
            or not is_finite(shape.radius) or not is_finite(shape.height) \
            or shape.radius<=0. or shape.height<shape.radius*2. \
            or opening.size.x<=0. or opening.size.y<=0.:
        return false
    var center := centerline+capsule_offset.x
    var head := capsule_offset.y+shape.height*.5
    var bottom := capsule_offset.y-shape.height*.5
    var required_half_width := shape.radius+CLEARANCE
    return center-required_half_width>=opening.position.x \
        and center+required_half_width<=opening.end.x \
        and head+CLEARANCE<=opening.end.y \
        and bottom+CLEARANCE>=opening.position.y


static func accepts_body(opening: Rect2, unit: CharacterBody3D, centerline := 0.) -> bool:
    if not is_instance_valid(unit) or not unit.is_inside_tree() \
            or not unit.global_basis.get_scale().is_equal_approx(Vector3.ONE) \
            or not unit.global_basis.y.is_equal_approx(Vector3.UP) or unit.global_basis.determinant()<=0.:
        return false
    var selected: CollisionShape3D
    for node in unit.get_children():
        if not node is CollisionShape3D or node.disabled:
            continue
        if selected or not node.shape is CapsuleShape3D or not node.basis.is_equal_approx(Basis.IDENTITY):
            return false
        if not is_zero_approx(node.position.x) or not is_zero_approx(node.position.z):
            return false
        selected = node
    return selected!=null and fits_standing(opening,selected.shape,selected.position,centerline)
