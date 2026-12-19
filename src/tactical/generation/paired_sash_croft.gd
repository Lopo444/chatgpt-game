extends RefCounted
## Opt-in narrow visual catalog entry; generator still owns lots and bodies.
const SOURCE := "res://assets/models/buildings/bld_paired_sash_croft_v01.glb"
const NAME := "CaliforniaPairedSashCroft47"
const STYLE := "v1/market_smallholding"
const MIN_FIT := Vector3(6.75,5.65,6.28)
const MAX_FIT := Vector3(6.97,6.25,6.50)
const META := &"paired_sash_croft"
static var template: Mesh

static func bucket(seed_value: int, position: Vector2) -> int:
    var site := Vector2i(roundi(position.x*4.),roundi(position.y*4.))
    return posmod(hash([&"paired-sash-croft:v1",seed_value,site]),3)

static func chosen(seed_value: int, position: Vector2) -> bool:
    return bucket(seed_value,position)==1

static func can_fit(size: Vector3) -> bool:
    return size.is_finite() and size==size.clamp(MIN_FIT,MAX_FIT)

static func within_grade(terrain: TacticalTerrainServices,position: Vector3,basis: Basis,size: Vector3) -> bool:
    for front: float in [-1.,1.]:
        for side: float in [-1.,0.,1.]:
            var p := position+basis*Vector3(side*size.x*.46,0.,front*size.z*.47)
            var grade := terrain.elevation_at(p)-position.y
            if grade<-.145 or grade>.13:
                return false
        var approach := position+basis*Vector3(0.,0.,front*(size.z*.5+.35))
        var threshold := terrain.elevation_at(approach)-position.y
        if threshold<-.18 or threshold>.13:
            return false
    return true

static func _read_template() -> Mesh:
    if template:
        return template
    if ((OS.has_feature("editor") and not FileAccess.file_exists(SOURCE))
            or not ResourceLoader.exists(SOURCE,"PackedScene")):
        return null
    var packed := load(SOURCE) as PackedScene
    if not packed:
        return null
    var root := packed.instantiate() as Node3D
    if not root:
        return null
    var parts := root.find_children("*","MeshInstance3D",true,false)
    if root is MeshInstance3D:
        parts.push_front(root)
    var collisions := root.find_children("*","CollisionObject3D",true,false)
    var valid := parts.size()==1 and collisions.is_empty() and not root is CollisionObject3D
    if valid:
        var part := parts[0] as MeshInstance3D
        valid = part.name==NAME and part.transform.is_equal_approx(Transform3D.IDENTITY)
        if part!=root:
            valid = valid and part.get_parent()==root and root.transform.is_equal_approx(Transform3D.IDENTITY)
        if valid and _valid_mesh(part.mesh):
            template=_with_mipmaps(part.mesh)
    root.free()
    return template

static func _with_mipmaps(source: Mesh) -> Mesh:
    var original := source.surface_get_material(0) as StandardMaterial3D
    var image := original.albedo_texture.get_image()
    if not image or image.is_empty():
        return null
    if image.has_mipmaps():
        return source
    if image.generate_mipmaps()!=OK:
        return null
    var mipped := source.duplicate() as ArrayMesh
    var paint := original.duplicate() as StandardMaterial3D
    paint.albedo_texture = ImageTexture.create_from_image(image)
    paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    mipped.surface_set_material(0,paint)
    return mipped

static func _valid_mesh(mesh: Mesh) -> bool:
    if not mesh is ArrayMesh or mesh.get_surface_count()!=1:
        return false
    var material := mesh.surface_get_material(0) as StandardMaterial3D
    if not material or material.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or not material.albedo_texture:
        return false
    if max(material.albedo_texture.get_width(),material.albedo_texture.get_height())>1024:
        return false
    var tris: float = float((mesh as ArrayMesh).surface_get_array_index_len(0))/3.0
    var b := mesh.get_aabb()
    return tris>=500 and tris<=3200 and b.size.x>=6.4 and b.size.z>=6.0 \
        and b.position.y>=-.16 and b.position.y<=0. and b.end.y>=4.8 and b.end.y<=MIN_FIT.y

static func apply(home: MeshInstance3D, terrain: TacticalTerrainServices, position: Vector3,
        basis: Basis, size: Vector3, seed_value: int) -> bool:
    if not home or home.get_meta("rural_dwelling_fit","")!="stone_croft" \
            or home.get_meta("rural_source_recipe","")!=STYLE or not can_fit(size) \
            or not chosen(seed_value,Vector2(position.x,position.z)) \
            or not within_grade(terrain,position,basis,size):
        return false
    var candidate := _read_template()
    if not candidate:
        return false
    var b := candidate.get_aabb()
    if b.position.x<(-size.x*.5-.002) or b.end.x>(size.x*.5+.002) \
            or b.position.z<(-size.z*.5-.002) or b.end.z>(size.z*.5+.002) or b.end.y>size.y:
        return false
    home.mesh = candidate
    home.set_meta(META,true)
    return true
