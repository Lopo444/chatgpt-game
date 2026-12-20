extends RefCounted
## Detached furniture collision descriptions. No scene setup, state, or fallback.
const ROOM := preload("res://src/tactical/generation/rural_room_layout.gd")
const VERSION := 1
const VISUAL_FLOOR_Y := .09
const MAX_FOOTPRINT := 16.
const MAX_BOXES := 32
const EPS := .00001
const CANONICAL_SEEDS := [0,1,4]

## Input must be an unmodified plan from ROOM.furnish. Return exactly the
## structure compiler's extra_boxes rows, with Y measured from the art floor
## surface. Caller owns certified placement and never treats [] as fitted.
static func compile(plan: Dictionary) -> Array[Dictionary]:
    if plan.size()!=5 or not plan.get("room") is Rect2 or not plan.get("aisle") is Rect2 \
            or not plan.get("variant") is int or not plan.get("id") is String or not plan.get("props") is Array:
        return []
    var rect: Rect2 = plan.room
    var aisle: Rect2 = plan.aisle
    var variant: int = plan.variant
    if not rect.is_finite() or not aisle.is_finite() or variant<0 or variant>=CANONICAL_SEEDS.size():
        return []
    var dims := rect.size+Vector2.ONE*(2.*ROOM.WALL_MARGIN)
    if minf(dims.x,dims.y)<ROOM.MIN_FOOTPRINT-EPS or maxf(dims.x,dims.y)>MAX_FOOTPRINT:
        return []
    var expected := ROOM.furnish(dims.max(Vector2.ONE*ROOM.MIN_FOOTPRINT),CANONICAL_SEEDS[variant],Vector2.ZERO)
    if not _matches(plan,expected):
        return []
    var output: Array[Dictionary] = []
    for index in plan.props.size():
        var prop: Dictionary = plan.props[index]
        var p: Vector2 = prop.center
        var size: Vector2 = prop.size
        var tag := "%02d:%s"%[index,prop.kind]
        match prop.kind:
            "table":
                _part(output,tag,"top",Vector3(p.x,.78,p.y),Vector3(size.x,.08,size.y))
                for n in 4:
                    var x := p.x+(size.x*.5-.10)*(-1. if n%2==0 else 1.)
                    var z := p.y+(size.y*.5-.10)*(-1. if n<2 else 1.)
                    _part(output,tag,"leg%d"%n,Vector3(x,.425,z),Vector3(.078,.67,.078))
            "chair":
                var facing := 1. if prop.front else -1.
                _part(output,tag,"seat",Vector3(p.x,.51,p.y),Vector3(.45,.075,.43))
                for n in 2:
                    var x := p.x+.17*(-1. if n==0 else 1.)
                    _part(output,tag,"back_post%d"%n,Vector3(x,.53,p.y+facing*.16),Vector3(.052,.88,.054))
                    _part(output,tag,"front_leg%d"%n,Vector3(x,.29,p.y-facing*.15),Vector3(.055,.40,.055))
                _part(output,tag,"back_rest",Vector3(p.x,.90,p.y+facing*.16),Vector3(.38,.13,.073))
            "partition":
                _part(output,tag,"body",Vector3(p.x,.72,p.y),Vector3(size.x,1.26,size.y))
                _part(output,tag,"cap",Vector3(p.x,1.36,p.y),Vector3(size.x,.055,size.y+.04))
            "counter","return":
                _part(output,tag,"body",Vector3(p.x,.46,p.y),Vector3(size.x-.04,.72,size.y-.04))
                _part(output,tag,"top",Vector3(p.x,.86,p.y),Vector3(size.x,.08,size.y))
            "hearth":
                _part(output,tag,"body",Vector3(p.x,.37,p.y-.11),Vector3(.51,.50,.48))
                _part(output,tag,"trim",Vector3(p.x,.41,p.y+.137),Vector3(.35,.22,.016))
                _part(output,tag,"top",Vector3(p.x,.638,p.y-.11),Vector3(.54,.047,.51))
            "shelf","work_rack":
                var along_x := size.x>size.y
                var end_size := Vector3(.055,1.50,size.y) if along_x else Vector3(size.x,1.50,.055)
                for n in 2:
                    var offset := (-.53 if n==0 else .53)
                    var end := Vector3(offset,0.,0.) if along_x else Vector3(0.,0.,offset)
                    _part(output,tag,"side%d"%n,Vector3(p.x,.84,p.y)+end,end_size)
                for tier in 4:
                    _part(output,tag,"tier%d"%tier,Vector3(p.x,.30+tier*.39,p.y),Vector3(size.x,.055,size.y))
            _:
                return []
    if output.is_empty() or output.size()>MAX_BOXES:
        return []
    for row: Dictionary in output:
        var p: Vector3 = row.center
        var d: Vector3 = row.size
        var footprint := Rect2(Vector2(p.x,p.z)-Vector2(d.x,d.z)*.5,Vector2(d.x,d.z))
        if not p.is_finite() or not d.is_finite() or minf(d.x,minf(d.y,d.z))<=0. \
                or p.y-d.y*.5< -EPS or not rect.grow(EPS).encloses(footprint) or aisle.intersects(footprint):
            return []
    return output

static func _matches(actual: Dictionary, expected: Dictionary) -> bool:
    if expected.is_empty() or actual.variant!=expected.variant or actual.id!=expected.id or actual.props.size()!=expected.props.size():
        return false
    if not _rect_matches(actual.room,expected.room) or not _rect_matches(actual.aisle,expected.aisle):
        return false
    for i in expected.props.size():
        if not actual.props[i] is Dictionary:
            return false
        var got: Dictionary = actual.props[i]
        var row: Dictionary = expected.props[i]
        if got.size()!=5 or not got.get("kind") is String or not got.get("front") is bool \
                or not got.get("center") is Vector2 or not got.get("size") is Vector2 or not got.get("bounds") is Rect2:
            return false
        if got.kind!=row.kind or got.front!=row.front or not _vec_matches(got.center,row.center) \
                or not _vec_matches(got.size,row.size) or not _rect_matches(got.bounds,row.bounds):
            return false
    return true

static func _vec_matches(got: Vector2,want: Vector2) -> bool:
    return got.is_finite() and got.distance_to(want)<=EPS

static func _rect_matches(got: Rect2,want: Rect2) -> bool:
    return got.is_finite() and _vec_matches(got.position,want.position) and _vec_matches(got.size,want.size)

static func _part(parts: Array[Dictionary], tag: String, name: String, pos: Vector3, dims: Vector3) -> void:
    # Reconstruct the art's floor-relative dimensions without changing the mesh.
    var center := pos-Vector3.UP*VISUAL_FLOOR_Y
    if absf(center.y-dims.y*.5)<=EPS:
        center.y = dims.y*.5
    parts.append({"id":"rural_furnishing:v%d:%s:%s"%[VERSION,tag,name],"role":"prop","center":center,"size":dims})
