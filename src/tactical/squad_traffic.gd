extends RefCounted
## Local game crowd courtesy for overlapping friendly infantry routes.
const PASS_WIDTH := .66
const HOLD_TIME := .58

static func flat(v: Vector3) -> Vector3:
    return Vector3(v.x,0.,v.z)

static func heading(unit, at: Vector3) -> Vector3:
    if unit.path_index>=unit.path.size():
        return Vector3.ZERO
    var index: int=unit.path_index
    var w: Vector3=unit.path[index]
    if flat(w-at).length_squared()<2.3*2.3 and index+1<unit.path.size():
        w=unit.path[index+1]
    return flat(w-at).normalized()
