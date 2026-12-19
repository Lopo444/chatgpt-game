extends RefCounted
## Existing lot visual fits: no extra instance nodes, physics, RNG, or saved data.
const SOURCE := preload("res://assets/models/buildings/bld_rural_dwelling_sizes_v01.glb")
const FAMILY := ["stone_croft","village_cross_gable"]
const TEMPLATES := ["StoneCroft","VillageCrossGable"]
const NOMINAL := [Vector2(6.5,6.0),Vector2(7.85,7.15)]
const MIN_FIT := [Vector3(6.1,5.04,5.7),Vector3(7.35,6.15,6.6)]
const MAX_FIT := [Vector2(7.25,6.78),Vector2(8.85,8.45)]
const WIDTH_MORPH := [Vector2(.72,1.12),Vector2(.80,1.37)]
const DEPTH_MORPH := Vector2(.85,1.48)
const SIZE_STEP := .20
static var bases: Array[Mesh] = []
static var cache := {}

static func archetype(size: Vector3) -> int:
    for i in range(FAMILY.size()):
        var lo: Vector3 = MIN_FIT[i]
        var hi: Vector2 = MAX_FIT[i]
        if size.x>=lo.x and size.y>=lo.y and size.z>=lo.z and size.x<=hi.x and size.z<=hi.y:
            return i
    return -1

static func _load() -> bool:
    if bases.size()==FAMILY.size():
        return true
    var scene := SOURCE.instantiate()
    var loaded: Array[Mesh] = []
    for name in TEMPLATES:
        var part := scene.find_child(name,true,false) as MeshInstance3D
        if not part or not part.mesh or part.mesh.get_surface_count()!=1 or not part.transform.is_equal_approx(Transform3D.IDENTITY):
            scene.free()
            return false
        loaded.append(part.mesh)
    scene.free()
    bases=loaded
    return true

static func _floor_bin(value: float, minimum: float) -> float:
    return minimum+floorf(maxf(0.,value-minimum)/SIZE_STEP+.000001)*SIZE_STEP

static func _axis(value: float, change: float, transition: Vector2) -> Vector2:
    # The central door/side-window island and both outer window islands
    # translate rigidly. Only empty wall strips between the islands stretch.
    var v := absf(value)
    var span := transition.y-transition.x
    var f := clampf((v-transition.x)/span,0.,1.)
    var slope := 1.+change/span if f>0. and f<1. else 1.
    return Vector2(value+signf(value)*change*f,slope)

static func make(size: Vector3) -> MeshInstance3D:
    var i := archetype(size)
    if i<0 or not _load():
        return null
    var base: Mesh = bases[i]
    var low: Vector3 = MIN_FIT[i]
    var original: Vector2 = NOMINAL[i]
    var width := _floor_bin(size.x,low.x)
    var depth := _floor_bin(size.z,low.z)
    var code := Vector3i(i,roundi(width*100.),roundi(depth*100.))
    if not cache.has(code):
        var data := base.surface_get_arrays(0)
        var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
        var ns: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
        var a: Vector2 = WIDTH_MORPH[i]
        var half_x := (width-original.x)*.5
        var half_z := (depth-original.y)*.5
        for j in range(pts.size()):
            var v := pts[j]
            var x := _axis(v.x,half_x,a)
            var z := _axis(v.z,half_z,DEPTH_MORPH)
            pts[j] = Vector3(x.x,v.y,z.x)
            var n := ns[j]
            ns[j] = Vector3(n.x/x.y,n.y,n.z/z.y).normalized()
        data[Mesh.ARRAY_VERTEX]=pts
        data[Mesh.ARRAY_NORMAL]=ns
        # Authored atlas has no normal map; discard imported tangent frames
        # that would otherwise describe the undeformed roof.
        data[Mesh.ARRAY_TANGENT]=null
        var mesh := ArrayMesh.new()
        mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
        mesh.surface_set_material(0,base.surface_get_material(0))
        var bounds := mesh.get_aabb()
        if bounds.size.x>size.x+.003 or bounds.size.z>size.z+.003 or bounds.end.y>size.y+.003:
            return null
        cache[code]=mesh
    var home := MeshInstance3D.new()
    home.name="Masonry"
    home.mesh=cache[code]
    home.set_meta("rural_dwelling_fit",FAMILY[i])
    home.set_meta("rural_dwelling_fit_dimensions",Vector2(width,depth))
    return home
