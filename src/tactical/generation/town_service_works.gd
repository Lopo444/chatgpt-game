extends RefCounted
## Visual geometry fit for already-selected service works. No new simulation data.
const SOURCE_PATH := "res://assets/models/buildings/bld_town_service_works_v01.glb"
const NOMINAL := Vector2(10.50,8.70)
const MINIMUM := Vector3(9.0,5.15,7.5)
const MAXIMUM := Vector2(13.0,10.6)
const BIN := .20
const CACHE_LIMIT := 96
const MAX_HEIGHT := 6.55
const TEMPLATE_TOP := 5.14
const HEADER := Vector2(3.16,3.53)
const WIDTH_STRIP := Vector2(2.05,3.02)
const DEPTH_STRIP := Vector2(.84,1.68)
static var source_mesh: Mesh
static var fits_by_parcel := {}

static func fits(size: Vector3) -> bool:
    return size.x>=MINIMUM.x and size.x<=MAXIMUM.x and size.y>=MINIMUM.y \
        and size.z>=MINIMUM.z and size.z<=MAXIMUM.y and size.y<=MAX_HEIGHT

static func _template() -> Mesh:
    if source_mesh:
        return source_mesh
    # A fresh checkout without editor imports keeps its original portable works.
    if not ResourceLoader.exists(SOURCE_PATH,"PackedScene"):
        return null
    var packed := load(SOURCE_PATH) as PackedScene
    if not packed:
        return null
    var asset := packed.instantiate()
    var mesh := asset.find_child("TownServiceWorks",true,false) as MeshInstance3D
    if mesh and mesh.mesh and mesh.mesh.get_surface_count()==1 \
            and mesh.transform.is_equal_approx(Transform3D.IDENTITY):
        source_mesh=mesh.mesh
    asset.free()
    return source_mesh

static func _fitted(value: float, margin: float, empty_wall: Vector2) -> Vector2:
    var span := empty_wall.y-empty_wall.x
    var f := clampf((absf(value)-empty_wall.x)/span,0.,1.)
    # Translate the central and outer fixture islands rigidly. Only the
    # blank portions of adjoining walls change width and depth.
    return Vector2(value+signf(value)*f*margin,1.+margin/span if f>0. and f<1. else 1.)

static func make(size: Vector3) -> MeshInstance3D:
    if not fits(size):
        return null
    var base := _template()
    if not base:
        return null
    var width := MINIMUM.x+floorf((size.x-MINIMUM.x)/BIN+.000001)*BIN
    var depth := MINIMUM.z+floorf((size.z-MINIMUM.z)/BIN+.000001)*BIN
    var lift := floorf(clampf(size.y-TEMPLATE_TOP-.42,0.,.70)*10.+.0001)*.10
    var key := Vector3i(roundi(width*100.),roundi(depth*100.),roundi(lift*100.))
    if not fits_by_parcel.has(key):
        var data := base.surface_get_arrays(0)
        var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
        var norms: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
        var hx := (width-NOMINAL.x)*.5
        var hz := (depth-NOMINAL.y)*.5
        for j in range(verts.size()):
            var p := verts[j]
            var x := _fitted(p.x,hx,WIDTH_STRIP)
            var z := _fitted(p.z,hz,DEPTH_STRIP)
            var f := clampf((p.y-HEADER.x)/(HEADER.y-HEADER.x),0.,1.)
            var sy := 1.+lift/(HEADER.y-HEADER.x) if f>0. and f<1. else 1.
            verts[j] = Vector3(x.x,p.y+lift*f,z.x)
            var n := norms[j]
            norms[j] = Vector3(n.x/x.y,n.y/sy,n.z/z.y).normalized()
        data[Mesh.ARRAY_VERTEX]=verts
        data[Mesh.ARRAY_NORMAL]=norms
        data[Mesh.ARRAY_TANGENT]=null
        var baked := ArrayMesh.new()
        baked.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
        baked.surface_set_material(0,base.surface_get_material(0))
        var aabb := baked.get_aabb()
        if aabb.size.x>size.x+.002 or aabb.size.z>size.z+.002 or aabb.end.y>size.y+.002:
            return null
        if fits_by_parcel.size()>=CACHE_LIMIT:
            fits_by_parcel.erase(fits_by_parcel.keys().front())
        fits_by_parcel[key]=baked
    var visual := MeshInstance3D.new()
    # Deliberately not called RegionalShell: gameplay consults that name.
    visual.name="TownServiceWorksVisual"
    visual.mesh=fits_by_parcel[key]
    visual.set_meta("town_service_works",true)
    return visual
