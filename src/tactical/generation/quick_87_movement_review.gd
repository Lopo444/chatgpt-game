extends "res://src/tactical/generation/cottage_live_profile.gd"
## Launcher-owned movement review. Never installed by Quick Battle itself.
const REVIEW_TOOL := "res://tools/live_quick_87_walkthrough.gd"
const SESSION := &"meridian_quick_87_review_owner"
const REVIEW_FLAG := "--quick-87-walkthrough"
const ENTRY_FLAG := "--quick-87-paired-entry"
const QUICK_SEED := 442217
const QUICK_SIZE := Vector3(8.119805,6.589458,6.278370)
const QUICK_CENTER := Vector3(338.2321,.954516,106.0536)
const QUICK_YAW := .18479408323765
const QUICK_ENTRY := Rect2(-.729,0.,1.458,2.72)
const QUICK_SHA := "06134f63d53456a4977e003d8ccd9323bce8c69ec234c1f745bc0b2923a44eef"
const QUICK_INDICES := 4098
const QUICK_RECIPE := 2
const APPROACH := preload("res://src/tactical/generation/structure_approach_survey.gd")
const VILLAGE := preload("res://src/tactical/generation/village_house.gd")
const PAIR := preload("res://src/tactical/generation/structure_paired_backing.gd")
const PARTS := preload("res://src/tactical/generation/estate_entry_parts.gd")
var leaves: Array[StaticBody3D] = []
var backing: StaticBody3D

static func quick_eligible(field: Node) -> bool:
    if not is_instance_valid(field) or not field.is_inside_tree() or not field.has_meta(SESSION) or not field.get_meta(SESSION) is WeakRef:
        return false
    var owner: Object = field.get_meta(SESSION).get_ref()
    var args := OS.get_cmdline_user_args()
    return owner==field.get_tree() and is_instance_valid(owner) and owner.get_script() \
        and owner.get_script().resource_path==REVIEW_TOOL and owner.current_scene==field \
        and REVIEW_FLAG in args and ENTRY_FLAG in args and FLAG not in args \
        and "--live-estate-entry" not in args and OS.get_environment("FIELD_PORTABLE")=="1" \
        and field.map_seed==QUICK_SEED and field.map_size=="local" and field.map_biome=="temperate" \
        and field.campaign.is_empty() and field.strategic_region_metadata.is_empty() \
        and field.battlefield_generator.district_version==5 and not field.battlefield_generator.legacy_layout \
        and not field.battlefield_generator.landscape.optional_art

func prepare_quick(field) -> bool:
    if not quick_eligible(field) or not Engine.is_in_physics_frame() or field.live_cottage:
        return _fail("review session and ordinary Quick field are not interchangeable")
    var body: StaticBody3D
    var record: Dictionary = {}
    for item: Dictionary in field.obstacles:
        var candidate := item.get("node") as StaticBody3D
        if candidate and candidate.name=="GeneratedBuilding_87" and item.has("garrison") \
                and not item.get("destroyed",false) and not item.has("pieces") and item.garrison.integrity==100:
            body=candidate
            record=item
            break
    if not body or body.collision_layer!=1 or body.global_position.distance_to(QUICK_CENTER)>.003 \
            or absf(body.global_rotation.y-QUICK_YAW)>.001 or not body.global_basis.is_equal_approx(body.global_basis.orthonormalized()):
        return _fail("stock lot pose did not match")
    var art := body.get_node_or_null("Masonry") as MeshInstance3D
    var boxes := body.find_children("*","CollisionShape3D",false,false)
    if not art or not art.visible or not art.mesh or art.mesh.get_surface_count()!=1 \
            or art.mesh.surface_get_array_index_len(0)!=QUICK_INDICES or art.get_meta("rural_facade_id","")!="v1/market_smallholding" \
            or art.get_meta("rural_roof_id","")!="half_hip" or not art.position.is_zero_approx() or not art.rotation.is_zero_approx() \
            or art.scale.distance_to(QUICK_SIZE/Vector3(8.,6.4,8.))>.001 or boxes.size()!=1 \
            or boxes[0].disabled or not boxes[0].shape is BoxShape3D \
            or not boxes[0].shape.size.is_equal_approx(QUICK_SIZE) \
            or not boxes[0].transform.is_equal_approx(Transform3D(Basis.IDENTITY,Vector3.UP*QUICK_SIZE.y*.5)):
        return _fail("stock collision or rendered facade changed")
    var sha := HashingContext.new()
    sha.start(HashingContext.HASH_SHA256)
    sha.update(var_to_bytes(art.mesh.surface_get_arrays(0)))
    if sha.finish().hex_encode()!=QUICK_SHA:
        return _fail("stock render buffers did not match")
    var has_front := false
    for marker: Vector3 in record.garrison.entrances:
        var local := body.global_basis.inverse()*marker
        if absf(local.x)<.06 and local.z>QUICK_SIZE.z*.5 and local.z<QUICK_SIZE.z*.5+2.1:
            has_front=true
    var terrains: Array[Node] = field.find_children("HeightfieldTerrain","StaticBody3D",true,false)
    if not has_front or terrains.size()!=1:
        return _fail("centered entry marker or native terrain unavailable")
    var terrain := terrains[0] as StaticBody3D
    var floor_y := .37*art.scale.y
    var ground := body.get_world_3d().direct_space_state
    var sample := func(p: Vector3) -> float: return GRADE.native_y(body,terrain,ground,p)
    for ix in 13:
        for iz in 13:
            var p := Vector3(lerpf(-QUICK_SIZE.x*.5+.26,QUICK_SIZE.x*.5-.26,ix/12.),0.,
                lerpf(-QUICK_SIZE.z*.5+.26,QUICK_SIZE.z*.5-.26,iz/12.))
            var native := sample.call(p) as float
            if not is_finite(native) or native>floor_y-.02:
                return _fail("native terrain disagrees with finished floor")
    var threshold := QUICK_SIZE.z*.5+.11
    var grade := APPROACH.plan(threshold,1,floor_y,1.4,3.3,sample)
    if grade.is_empty() or absf(grade.slope-.06798983)>.0002 or absf(grade.tie_in-.019054)>.001:
        return _fail("native approach fingerprint changed")
    var geometry := PROFILE.compile(QUICK_SIZE,.24,[{"id":"quick_87_front","face":"front","kind":"door","rect":QUICK_ENTRY}])
    var assembly := PROFILE.build(geometry,LAYER,0,false)
    var ramp := APPROACH.build_detached(grade,LAYER)
    var bundle := VILLAGE.new().make_paired_door_preview(QUICK_RECIPE,3.12,true,false,.37)
    if not assembly or not ramp or bundle.is_empty():
        if assembly: assembly.free()
        if ramp: ramp.free()
        if not bundle.is_empty(): bundle.shell.free()
        return _fail("detached native approach or refitted leaf asset unavailable")
    assembly.name="Quick87MovementReview"
    assembly.set_meta("review_grade",grade)
    for node: CollisionShape3D in assembly.get_children():
        node.position.y += floor_y
    assembly.add_child(ramp)
    var bridge := CollisionShape3D.new()
    var bridge_shape := BoxShape3D.new()
    bridge_shape.size=Vector3(1.4,.2,.24)
    bridge.shape=bridge_shape
    bridge.position=Vector3(0.,floor_y-.1,threshold-.12)
    assembly.add_child(bridge)
    var frame: MeshInstance3D = bundle.shell
    frame.transform=art.transform
    frame.material_override=art.material_override
    frame.layers=art.layers
    frame.cast_shadow=art.cast_shadow
    frame.gi_mode=art.gi_mode
    assembly.add_child(frame)
    for part: Dictionary in bundle.parts:
        if part.face!="front":
            continue
        var mesh := PARTS.baked_part(part,art.scale)
        var pivot: Vector3 = art.position+part.pivot*art.scale
        if part.role=="backing":
            backing=PAIR.build(mesh,pivot,LAYER)
            if backing:
                backing.get_node("BackingVisual").material_override=art.material_override
                assembly.add_child(backing)
        else:
            var leaf := LEAF.build(mesh,pivot,PI*.5 if part.role=="leaf_left" else -PI*.5,0.,LAYER)
            if leaf:
                leaf.get_node("LeafVisual").material_override=art.material_override
                leaves.append(leaf)
                assembly.add_child(leaf)
    if leaves.size()!=2 or not backing:
        assembly.free()
        return _fail("three fitted door components required")
    for leaf in leaves:
        var bounds: AABB = leaf.transform*leaf.get_node("LeafVisual").mesh.get_aabb()
        if absf(bounds.position.y-floor_y-.0082)>.002 or bounds.size.y<2.64 or bounds.size.y>2.76:
            assembly.free()
            return _fail("the refitted leaf endpoint disagrees with the certified floor")
    field.add_child(assembly)
    assembly.global_transform=body.global_transform
    if PAIR.try_toggle(leaves[0],leaves[1],backing)!=LEAF.Toggle.CLOSED:
        assembly.free()
        return _fail("closed staging could not be certified without occupant overlap")
    stock=body
    shell=assembly
    certified_transform=body.global_transform
    feedback=Callable(field.direct,"hint")
    exterior.append(art)
    art.hide()
    return true

func profile_size() -> Vector3:
    return QUICK_SIZE

func profile_entry() -> Rect2:
    return QUICK_ENTRY

func profile_reach() -> float:
    return 4.70

func obstruction_for(_item: Dictionary,_origin: Vector3,_finish: Vector3) -> Dictionary:
    return {"state":0}

func find_yard(unit: CharacterBody3D) -> Vector3:
    if not is_instance_valid(stock) or not unit.is_inside_tree():
        return Vector3.INF
    var space := unit.get_world_3d().direct_space_state
    var shapes := unit.find_children("*","CollisionShape3D",false,false)
    if shapes.size()!=1 or not shapes[0].shape is CapsuleShape3D:
        return Vector3.INF
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape=shapes[0].shape
    query.collision_mask=1|2|4|LAYER
    query.exclude=[unit.get_rid()]
    # Preserve all fifteen original choices and the original grade/capsule
    # checks. The second ring is bounded, still in front of the native apron.
    var candidates: Array[Vector2] = []
    for x: float in [0.,-.82,.82,-1.65,1.65]:
        for z: float in [4.15,4.4,4.65]:
            candidates.append(Vector2(x,z))
    for x: float in [2.5,-2.5,3.12,-3.12]:
        for z: float in [4.15,4.4,4.65,5.0]:
            candidates.append(Vector2(x,z))
    for candidate: Vector2 in candidates:
        var at := stock.to_global(Vector3(candidate.x,0.,QUICK_SIZE.z*.5+candidate.y))
        var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at+Vector3.UP,at-Vector3.UP,1,
            [unit.get_rid(),stock.get_rid()]))
        if hit.is_empty() or hit.collider.name!="HeightfieldTerrain" or hit.normal.y<.93:
            continue
        var feet: Vector3=hit.position+Vector3.UP*.08
        query.transform=Transform3D(Basis.IDENTITY,feet+shapes[0].position)
        if space.intersect_shape(query,1).is_empty():
            return feet
    return Vector3.INF

## The review has no save UI or save caller. If a diagnostic asks for a
## position anyway, refuse an occupied indoor fallback with a finite-value gate.
func snapshot_position(unit: CharacterBody3D) -> Vector3:
    if actor!=unit or not overlaps_stock(unit):
        return unit.position
    var feet := find_yard(unit)
    return unit.get_parent_node_3d().to_local(feet) if feet.is_finite() else Vector3.INF

func request_door(unit: CharacterBody3D) -> bool:
    if retired or leaves.size()!=2 or not is_instance_valid(backing) or not is_instance_valid(stock) \
            or not is_instance_valid(unit) or unit!=actor or not unit.possessed:
        return false
    var at := stock.to_local(unit.global_position)
    if absf(at.x)>1.4 or absf(at.z-QUICK_SIZE.z*.5)>1.9 or absf(at.y)>.9:
        return false
    pending_door_actor=unit
    return true

func _apply_pending_door(unit: CharacterBody3D) -> void:
    if pending_door_actor!=unit:
        return
    pending_door_actor=null
    if leaves.size()!=2 or not is_instance_valid(backing):
        return
    match PAIR.try_toggle(leaves[0],leaves[1],backing):
        LEAF.Toggle.OPENED: feedback.call("Doors opened")
        LEAF.Toggle.CLOSED: feedback.call("Doors closed")
        LEAF.Toggle.BLOCKED: feedback.call("Doorway occupied")

func _fail(message: String) -> bool:
    printerr("Quick #87: ",message)
    return false
