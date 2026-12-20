extends RefCounted
## Survey a simple straight entry ramp before allocating a collision body.
## Like the building shell, positions use the lot's unscaled local metres.
## This validates sampled terrain only; a movement sweep is still required.
const MAX_SLOPE := .30
const MAX_TIE_IN := .035
const MAX_INTRUSION := .012
const WIDTH_SAMPLES := 7
const LENGTH_SAMPLES := 21

static func plan(doorway_z: float, direction: int, floor_y: float,
        width: float, length: float, sample_ground: Callable) -> Dictionary:
    if direction not in [-1,1] or not sample_ground.is_valid() \
            or not is_finite(doorway_z) or not is_finite(floor_y) \
            or not is_finite(width) or not is_finite(length) \
            or width<.2 or width>4. or length<.5 or length>6.:
        return {}
    var toe_z := doorway_z+direction*length
    var toe_min := INF
    var toe_max := -INF
    for col in WIDTH_SAMPLES:
        var x := lerpf(-width*.5,width*.5,float(col)/(WIDTH_SAMPLES-1))
        var ground: Variant = sample_ground.call(Vector3(x,0.,toe_z))
        if not ground is float or not is_finite(ground):
            return {}
        toe_min = minf(toe_min,ground)
        toe_max = maxf(toe_max,ground)
    if toe_max-toe_min>MAX_TIE_IN:
        return {}
    var slope := (floor_y-toe_max)/length
    if slope<=0. or slope>MAX_SLOPE:
        return {}
    var intrusion := 0.
    for row in LENGTH_SAMPLES:
        var along := float(row)/(LENGTH_SAMPLES-1)
        var z := lerpf(doorway_z,toe_z,along)
        var top := lerpf(floor_y,toe_max,along)
        for col in WIDTH_SAMPLES:
            var x := lerpf(-width*.5,width*.5,float(col)/(WIDTH_SAMPLES-1))
            var ground: Variant = sample_ground.call(Vector3(x,0.,z))
            if not ground is float or not is_finite(ground):
                return {}
            intrusion = maxf(intrusion,ground-top)
    if intrusion>MAX_INTRUSION:
        return {}
    return {"threshold_z":doorway_z,"toe_z":toe_z,"floor_y":floor_y,"toe_y":toe_max,
        "width":width,"length":length,"slope":slope,"tie_in":toe_max-toe_min,"intrusion":intrusion}


## The surveyed top is one plane. Use a single simple convex hull rather
## than adding step boxes or a triangle collision mesh.
static func build_detached(q: Dictionary, layer: int) -> StaticBody3D:
    if layer<=0 or layer>0xFFFFFFFF:
        return null
    for key: String in ["threshold_z","toe_z","floor_y","toe_y","width","length","slope","tie_in","intrusion"]:
        if not q.get(key) is float or not is_finite(q[key]):
            return null
    if q.width<.2 or q.width>4. or q.length<.5 or q.length>6. \
            or not is_equal_approx(absf(q.threshold_z-q.toe_z),q.length) \
            or not is_equal_approx((q.floor_y-q.toe_y)/q.length,q.slope) \
            or q.slope<=0. or q.slope>MAX_SLOPE or q.tie_in<0. or q.tie_in>MAX_TIE_IN \
            or q.intrusion<0. or q.intrusion>MAX_INTRUSION:
        return null
    var vertices := PackedVector3Array()
    var floor_base: float = q.toe_y-.16
    for x: float in [-q.width*.5,q.width*.5]:
        vertices.append_array(PackedVector3Array([
            Vector3(x,q.floor_y,q.threshold_z),Vector3(x,floor_base,q.threshold_z),
            Vector3(x,q.toe_y,q.toe_z),Vector3(x,floor_base,q.toe_z)]))
    var convex := ConvexPolygonShape3D.new()
    convex.points = vertices
    var shape := CollisionShape3D.new()
    shape.shape = convex
    var body := StaticBody3D.new()
    body.collision_layer = layer
    body.collision_mask = 0
    body.add_child(shape)
    return body
