extends "res://src/tactical/generation/cottage_live_profile.gd"
## Alternative exact-lot mobility pilot. No automatic activation on normal runs.
const REVIEW_SESSION := &"meridian_estate_isolated_walkthrough"
const ESTATE_FLAG := "--live-estate-entry"
const ESTATE_HIT_FLAG := "--estate-profile-hits"
const ESTATE_FURNISH_FLAG := "--estate-generated-furnishings"
const ESTATE_GLASS_FLAG := "--estate-furnished-glazing"
const ESTATE_NAME := "GeneratedBuilding_69"
const ESTATE_SIZE := Vector3(7.411929,5.913237,6.456579)
const ESTATE_CENTER := Vector3(13.04759,-2.678726,146.4474)
const ESTATE_SCALE := Vector3(.926491,.923943,.807072)
const ESTATE_MESH_SHA := "53d2c63a5b09cb63c0aa1ce9dd289b12dfad5e046c40bddc264db38a7f2e8d28"
const ESTATE_YAW := 1.075501
const ESTATE_ENTRY := Rect2(-.665,0.,1.33,2.45)
const ESTATE_APPROACH := preload("res://src/tactical/generation/structure_approach_survey.gd")
const ESTATE_PARTS := preload("res://src/tactical/generation/estate_entry_parts.gd")
const PAIRED_BACKING := preload("res://src/tactical/generation/structure_paired_backing.gd")
const LIVE_SEGMENT := preload("res://src/tactical/generation/structure_live_segment.gd")
const ROOM := preload("res://src/tactical/generation/rural_room_layout.gd")
const FURNITURE_COLLISION := preload("res://src/tactical/generation/rural_room_furniture_collision.gd")
const FURNITURE_ART := preload("res://src/tactical/generation/estate_furnishing_art.gd")
var _profile_hits := false
var _hit_bounds: AABB
var _leaves: Array[StaticBody3D] = []
var _backing: StaticBody3D

static func estate_eligible(field) -> bool:
    return ESTATE_FLAG in OS.get_cmdline_user_args() and FLAG not in OS.get_cmdline_user_args() \
        and OS.get_environment("FIELD_PORTABLE")=="1" and field.map_seed==SEED and field.map_size=="sector" \
        and field.map_biome=="temperate" and not field.campaign.is_empty() and Engine.get_meta(REVIEW_SESSION,false)==true \
        and field._campaign_location.get("territory_id")=="region_usa_california" \
        and field.battlefield_generator.district_version==5 and not field.battlefield_generator.legacy_layout \
        and not field.battlefield_generator.landscape.optional_art \
        and not field.battlefield_generator.landscape.keep_private_shell_layout


func prepare_estate(field) -> bool:
    if not estate_eligible(field) or not Engine.is_in_physics_frame():
        return _skip("isolated review not eligible")
    var body: StaticBody3D
    for item: Dictionary in field.obstacles:
        var node := item.get("node") as StaticBody3D
        if node and node.name==ESTATE_NAME and not item.get("destroyed",false) \
                and not item.has("pieces") and item.has("garrison") and item.garrison.integrity==100:
            body = node
            break
    if not body or body.collision_layer!=1 or body.global_position.distance_to(ESTATE_CENTER)>.003 \
            or absf(body.global_rotation.y-ESTATE_YAW)>.003 \
            or not body.global_basis.is_equal_approx(body.global_basis.orthonormalized()):
        return _skip("exact lot transform did not match")
    var art: MeshInstance3D
    var stock_shape: CollisionShape3D
    for child in body.get_children():
        if child is MeshInstance3D and child.get_meta("rural_facade_id","")=="v1/estate_cottage" and child.visible:
            if art:
                return _skip("ambiguous estate facade")
            art = child
        elif child is CollisionShape3D:
            if stock_shape or child.disabled or not child.shape is BoxShape3D:
                return _skip("ambiguous canonical collision")
            stock_shape = child
    if not stock_shape or stock_shape.shape.size.distance_to(ESTATE_SIZE)>.002 or not art or not art.mesh \
            or art.scale.distance_to(ESTATE_SCALE)>.002 or art.mesh.get_surface_count()!=1 \
            or art.mesh.surface_get_array_index_len(0)!=4002 \
            or not stock_shape.transform.is_equal_approx(Transform3D(Basis.IDENTITY,Vector3.UP*stock_shape.shape.size.y*.5)):
        return _skip("facade or stock collision changed")
    var hasher := HashingContext.new()
    hasher.start(HashingContext.HASH_SHA256)
    hasher.update(var_to_bytes(art.mesh.surface_get_arrays(0)))
    if hasher.finish().hex_encode()!=ESTATE_MESH_SHA:
        return _skip("facade render buffers differ from the approved source")
    var terrains: Array[Node] = field.find_children("HeightfieldTerrain","StaticBody3D",true,false)
    if terrains.size()!=1:
        return _skip("native terrain unavailable")
    var terrain := terrains[0] as StaticBody3D
    var floor_y := art.position.y+.37*art.scale.y
    if absf(floor_y-.342)>.003:
        return _skip("finished floor did not match")
    var ground := body.get_world_3d().direct_space_state
    var sample := func(p: Vector3) -> float: return GRADE.native_y(body,terrain,ground,p)
    # Check the full floor and a front approach before allocating any body.
    for ix in 13:
        for iz in 13:
            var pos := Vector3(lerpf(-ESTATE_SIZE.x*.5,ESTATE_SIZE.x*.5,ix/12.),0.,
                lerpf(-ESTATE_SIZE.z*.5,ESTATE_SIZE.z*.5,iz/12.))
            var hit := sample.call(pos) as float
            if not is_finite(hit) or hit>floor_y-.02:
                return _skip("native terrain intersects the fitted floor")
    var threshold := ESTATE_SIZE.z*.5+.11
    var survey: Dictionary = {}
    for length: float in [1.8,2.05,2.3,2.55,2.8,3.05,3.3]:
        survey = ESTATE_APPROACH.plan(threshold,1,floor_y,1.4,length,sample)
        if not survey.is_empty():
            break
    if survey.is_empty():
        return _skip("front approach cannot be fitted")
    var openings := [{"id":"estate_front","face":"front","kind":"door","rect":ESTATE_ENTRY}]
    var plan := PROFILE.compile(ESTATE_SIZE,.20,openings)
    var furniture_visual: MeshInstance3D
    if ESTATE_FURNISH_FLAG in OS.get_cmdline_user_args():
        var layout := ROOM.furnish(Vector2(ESTATE_SIZE.x,ESTATE_SIZE.z),SEED,Vector2(body.position.x,body.position.z))
        var props := FURNITURE_COLLISION.compile(layout)
        if not props.is_empty():
            var furnished := PROFILE.compile(ESTATE_SIZE,.20,openings,.24,0.,props)
            if not furnished.is_empty():
                furniture_visual = FURNITURE_ART.build(layout,floor_y)
                if furniture_visual:
                    plan = furnished
                    furniture_visual.set_meta("validated_plan",layout.id)
    var compound := PROFILE.build(plan,LAYER,0,false)
    var ramp := ESTATE_APPROACH.build_detached(survey,LAYER)
    if not compound or not ramp:
        if furniture_visual:
            furniture_visual.free()
        if compound:
            compound.free()
        if ramp:
            ramp.free()
        return _skip("detached collision cannot be built")
    compound.name = "EstateEntryMovementPreview"
    for shape: CollisionShape3D in compound.get_children():
        shape.position.y += floor_y
    compound.add_child(ramp)
    if furniture_visual:
        compound.add_child(furniture_visual)
    var bridge := CollisionShape3D.new()
    var lip := BoxShape3D.new()
    lip.size = Vector3(1.33,.20,.24)
    bridge.shape = lip
    bridge.position = Vector3(0.,floor_y-.10,threshold-.12)
    compound.add_child(bridge)
    var clear_glass := is_instance_valid(furniture_visual) and ESTATE_GLASS_FLAG in OS.get_cmdline_user_args()
    var built := ESTATE_PARTS.front_pair(compound,art,LAYER,clear_glass)
    if built.is_empty():
        compound.free()
        return _skip("front visual or leaf asset failed validation")
    var preview: MeshInstance3D = built.preview
    preview.layers = art.layers
    field.add_child(compound)
    compound.global_transform = body.global_transform
    if clear_glass:
        var windows: Array[Dictionary] = []
        for row: Dictionary in built.glass_apertures:
            var side: bool = row.face in ["left","right"]
            var scale := Vector2(art.scale.z if side else art.scale.x,art.scale.y)
            var offset := Vector2(art.position.z if side else art.position.x,art.position.y)
            var rect: Rect2 = row.rect
            windows.append({"id":row.id,"face":row.face,"kind":"window",
                "rect":Rect2(rect.position*scale+offset,rect.size*scale)})
        var panes := GLAZING.build(furniture_visual,ESTATE_SIZE,windows,true,.20,.155)
        if not panes or windows.size()!=10:
            if panes:
                panes.free()
            compound.free()
            return _skip("verified furnished window batch could not be built")
        compound.add_child(panes)
    var leaves: Array[StaticBody3D] = []
    leaves.assign(built.leaves)
    if PAIRED_BACKING.try_toggle(leaves[0],leaves[1],built.backing)!=LEAF.Toggle.CLOSED:
        compound.free()
        return _skip("paired leaves cannot be staged closed")
    shell = compound
    stock = body
    _leaves = leaves
    _backing = built.backing
    feedback = Callable(field.direct,"hint")
    certified_transform = body.global_transform
    _profile_hits = ESTATE_HIT_FLAG in OS.get_cmdline_user_args()
    _hit_bounds = AABB(Vector3(-ESTATE_SIZE.x*.5-.025,floor_y-.28,-ESTATE_SIZE.z*.5-.025),
        Vector3(ESTATE_SIZE.x+.05,ESTATE_SIZE.y+.30,ESTATE_SIZE.z+survey.length+.16))
    exterior.append(art)
    art.hide()
    return true


func _skip(message: String) -> bool:
    print("Estate entry: ",message)
    return false


func profile_size() -> Vector3:
    return ESTATE_SIZE

func profile_entry() -> Rect2:
    return ESTATE_ENTRY

func profile_reach() -> float:
    return 3.6


func request_door(unit: CharacterBody3D) -> bool:
    if retired or _leaves.size()!=2 or not is_instance_valid(_backing) or not is_instance_valid(stock) \
            or not is_instance_valid(unit) or unit!=actor or not unit.possessed:
        return false
    var local := stock.to_local(unit.global_position)
    if absf(local.x)>1.4 or absf(local.z-ESTATE_SIZE.z*.5)>1.9 or absf(local.y)>.9:
        return false
    pending_door_actor = unit
    return true


func _apply_pending_door(unit: CharacterBody3D) -> void:
    if pending_door_actor!=unit:
        return
    pending_door_actor = null
    if _leaves.size()!=2 or not is_instance_valid(_backing):
        return
    match PAIRED_BACKING.try_toggle(_leaves[0],_leaves[1],_backing):
        LEAF.Toggle.OPENED:
            feedback.call("Doors opened")
        LEAF.Toggle.CLOSED:
            feedback.call("Doors closed")
        LEAF.Toggle.BLOCKED:
            feedback.call("Doorway occupied")


func obstruction_for(item: Dictionary, origin: Vector3, finish: Vector3) -> Dictionary:
    # A separate preview flag is mandatory. Route and ordinary building
    # interaction still use the unmodified canonical stock obstacle.
    if not _profile_hits or retired or not is_instance_valid(stock) or not is_instance_valid(shell)             or shell.collision_layer!=LAYER or stock.collision_layer!=1             or not stock.global_transform.is_equal_approx(certified_transform)             or item.get("node")!=stock or item.get("destroyed",false)             or item.has("pieces") or not item.has("garrison") or item.garrison.integrity!=100:
        return {"state":0}
    return LIVE_SEGMENT.query(shell,certified_transform,_hit_bounds,LAYER,origin,finish)
