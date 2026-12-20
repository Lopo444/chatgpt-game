extends RefCounted
## Narrow live trial. The stock body stays canonical for routing, garrison and ray checks.
const FIXTURE := preload("res://src/tactical/generation/cottage_walkin_fixture.gd")
const GRADE := preload("res://src/tactical/generation/cottage_live_grade.gd")
const CLEARANCE := preload("res://src/tactical/generation/structure_access_clearance.gd")
const PROFILE := preload("res://src/tactical/generation/structure_collision_profile.gd")
const PANEL_QUERY := preload("res://src/tactical/generation/structure_panel_obstruction.gd")
const LEAF_SPLIT := preload("res://src/tactical/generation/grade_c_door_split.gd")
const LEAF := preload("res://src/tactical/generation/structure_hinged_leaf.gd")
const GLAZING := preload("res://src/tactical/generation/structure_glazing.gd")
const FLAG := "--live-grade-c-cottage"
const GLB := "res://assets/review_fixtures/kitchen/cottage_kitchen_grade_c.glb"
const DIGEST := "7260f6cfd42422fda2d2d48eb4048506aa63620d73afbf7bf678db2c08296ff0"
const NAME := "GeneratedBuilding_70"
const SEED := 1735689600
const LOT := Vector3(6.169789,6.783001,7.068204)
const CENTER := Vector3(95.90245056,2.77271199,-47.16191483)
const DATUM := .02722299099
const LAYER := 1<<19
var stock: StaticBody3D
var shell: StaticBody3D
var exterior: Array[Node3D] = []
var fitted_leaf
var pending_door_actor: CharacterBody3D
var feedback: Callable
var actor: CharacterBody3D
var outside := Vector3.INF
var prior_mask := 0
var prior_mode := CharacterBody3D.MOTION_MODE_FLOATING
var prior_snap := 0.0
var prior_speed := false
var retired := false
var optical_plan: Dictionary = {}
var optical_pose := Transform3D.IDENTITY
var certified_transform := Transform3D.IDENTITY

static func use_for(field) -> bool:
    return FLAG in OS.get_cmdline_user_args() and field.map_seed==SEED and field.map_size=="sector" \
        and field.map_biome=="temperate" and not field.campaign.is_empty() \
        and field._campaign_location.get("territory_id")=="region_usa_california" \
        and field.battlefield_generator.district_version==5 and not field.battlefield_generator.legacy_layout \
        and not field.battlefield_generator.landscape.optional_art \
        and not field.battlefield_generator.landscape.keep_private_shell_layout

func prepare(field, source := GLB) -> bool:
    if not use_for(field) or not FileAccess.file_exists(source) or FileAccess.get_sha256(source)!=DIGEST:
        return false
    var body: StaticBody3D
    var door_x := INF
    for item: Dictionary in field.obstacles:
        if not is_instance_valid(item.node) or item.node.name!=NAME or item.get("destroyed",false) or item.has("pieces") \
                or not item.has("garrison") or item.garrison.integrity!=100:
            continue
        body = item.node
        for offset: Vector3 in item.garrison.entrances:
            var local := body.global_basis.inverse()*offset
            if local.z>LOT.z*.5 and local.z<LOT.z*.5+2.:
                door_x = local.x
                break
        break
    if not body or not body.global_position.is_equal_approx(CENTER) or absf(body.global_rotation.y-1.15120208)>.001:
        return false
    var colliders := body.find_children("*","CollisionShape3D",false,false)
    if colliders.size()!=1 or not colliders[0].shape is BoxShape3D or colliders[0].disabled \
            or not colliders[0].shape.size.is_equal_approx(LOT) or not is_finite(door_x) or absf(door_x)>.001:
        return false
    var authored := false
    for n in body.get_children():
        if n is MeshInstance3D and n.has_meta("rural_facade_id") and n.visible:
            authored = true
    var terrain: Array[Node] = field.find_children("HeightfieldTerrain","StaticBody3D",true,false)
    if not authored or terrain.size()!=1:
        return false
    var data := FIXTURE.profile(SEED,NAME,LOT,door_x,0.)
    var furniture_digest := DIGEST if GRADE.FURNITURE.requested() else ""
    var fitted := GRADE.prepare(body,terrain[0],data,true,furniture_digest)
    if fitted.is_empty():
        return false
    var candidate: StaticBody3D = fitted.shell
    var fit_y: float = fitted.floor_top-DATUM
    var document := GLTFDocument.new()
    var state := GLTFState.new()
    if absf(fit_y)>.02 or document.append_from_file(ProjectSettings.globalize_path(source),state)!=OK:
        candidate.free()
        return false
    var art := document.generate_scene(state) as Node3D
    if not art:
        candidate.free()
        return false
    var meshes := art.find_children("*","MeshInstance3D",true,false)
    if art is MeshInstance3D:
        meshes.push_front(art)
    if meshes.size()!=1 or not art.find_children("*","CollisionObject3D",true,false).is_empty():
        art.free()
        candidate.free()
        return false
    var mesh: Mesh = meshes[0].mesh
    if not mesh or mesh.get_surface_count()!=1 or mesh.surface_get_array_index_len(0)!=2968*3:
        art.free()
        candidate.free()
        return false
    candidate.name = "GradeCLiveProfileV1"
    candidate.collision_layer = LAYER
    candidate.collision_mask = 0
    art.name = "GradeCFurnishedInterior"
    art.position.y = fit_y
    candidate.add_child(art)
    field.add_child(candidate)
    candidate.global_transform = body.global_transform
    var windows := [{"id":"kitchen_window","face":"left","kind":"window","rect":Rect2(-1.53,DATUM+1.205,1.14,1.02)}]
    var pane := GLAZING.build(art,LOT,windows,true)
    if not pane:
        candidate.free()
        return false
    art.add_child(pane)
    # An unrecognized imported mesh deliberately retains the original visible
    # parked-open leaf. It must never gain an invisible closed blocker.
    var mesh_node := meshes[0] as MeshInstance3D
    if mesh_node.get_parent() == art and mesh_node.transform.is_equal_approx(Transform3D.IDENTITY):
        var split: Dictionary = LEAF_SPLIT.split(mesh,DIGEST)
        if split.get("ok",false):
            var leaf = LEAF.build(split.leaf,split.hinge,split.open_yaw,split.closed_yaw,LAYER)
            if leaf:
                mesh_node.mesh=split.shell
                fitted_leaf=leaf
                art.add_child(leaf)
                feedback=Callable(field.direct,"hint")
    var floor_top: float = fitted.floor_top
    var door := {"id":"grade_c_front","face":"front","kind":"door","rect":GRADE.entry_rect(0.)}
    var window := {"id":"kitchen_window","face":"left","kind":"window","rect":Rect2(-1.53,1.205,1.14,1.02)}
    optical_plan = PROFILE.compile(Vector3(LOT.x,LOT.y-floor_top,LOT.z),.24,[door,window])
    if optical_plan.is_empty():
        candidate.free()
        return false
    if is_instance_valid(fitted_leaf):
        var leaf_box: AABB = fitted_leaf.get_node("LeafVisual").mesh.get_aabb()
        for segment: Dictionary in optical_plan.boxes:
            if segment.role=="door":
                segment.center=LEAF_SPLIT.HINGE+Basis(Vector3.UP,PI)*leaf_box.get_center()-Vector3.UP*DATUM
                segment.size=leaf_box.size
    certified_transform = body.global_transform
    optical_pose = certified_transform.translated_local(Vector3.UP*floor_top)
    stock = body
    shell = candidate
    for old in body.get_children():
        if old is Node3D and old!=candidate and not old is CollisionShape3D and old.visible:
            exterior.append(old)
            old.hide()
    return true

# This read-only optical aperture query never changes capsule clearance,
# canonical layers/reservations, or ordinary unverified obstacle tests.
func obstruction_for(item: Dictionary, origin: Vector3, finish: Vector3) -> Dictionary:
    if retired or not is_instance_valid(shell) or not is_instance_valid(stock) \
            or not shell.is_inside_tree() or item.get("node")!=stock or item.get("destroyed",false) \
            or item.has("pieces") or not item.has("garrison") or item.garrison.integrity!=100 \
            or not stock.global_transform.is_equal_approx(certified_transform) \
            or not shell.global_transform.is_equal_approx(certified_transform):
        return {"state":PANEL_QUERY.State.INVALID}
    return PANEL_QUERY.query(optical_plan,origin,finish,optical_pose,
        not is_instance_valid(fitted_leaf) or fitted_leaf.is_open)

# Separate candidate types may use the same actor-ledger implementation
# without sharing a lot size or opening specification.
func profile_size() -> Vector3:
    return LOT

func profile_entry() -> Rect2:
    return GRADE.entry_rect(0.)

func profile_reach() -> float:
    return GRADE.REACH

func _can_request_door(unit: CharacterBody3D) -> bool:
    if retired or not is_instance_valid(fitted_leaf) or not is_instance_valid(stock) \
            or not is_instance_valid(unit) or unit!=actor or not unit.possessed:
        return false
    var p := stock.to_local(unit.global_position)
    if absf(p.x)>2.2 or absf(p.z-profile_size().z*.5)>2.2 or absf(p.y)>.8:
        return false
    return true

func request_door(unit: CharacterBody3D) -> bool:
    if not _can_request_door(unit):
        return false
    pending_door_actor = unit
    return true

func cancel_door_request() -> void:
    pending_door_actor = null

func _apply_pending_door(unit: CharacterBody3D) -> void:
    if pending_door_actor!=unit:
        return
    cancel_door_request()
    if not _can_request_door(unit):
        return
    if not is_instance_valid(fitted_leaf):
        return
    var result: int = fitted_leaf.try_toggle(2|4)
    if feedback.is_valid():
        match result:
            LEAF.Toggle.OPENED: feedback.call("Door opened")
            LEAF.Toggle.CLOSED: feedback.call("Door closed")
            LEAF.Toggle.BLOCKED: feedback.call("Door blocked")

func mobility(unit: CharacterBody3D) -> bool:
    if retired or not is_instance_valid(shell) or not is_instance_valid(stock):
        return false
    if not is_instance_valid(unit) or not unit.possessed or unit.kind!="infantry" or unit.team!=0 or unit.shelter>=0:
        return false
    var p := stock.to_local(unit.global_position)
    var dimensions := profile_size()
    var near := absf(p.x)<dimensions.x*.5+1.2 and p.z>=-dimensions.z*.5-1.2 and p.z<=dimensions.z*.5+profile_reach()+.55
    if not near:
        if actor==unit:
            detach()
        return false
    if actor!=unit:
        var safe := find_yard(unit)
        if not safe.is_finite():
            return false
        actor = unit
        outside = safe
        prior_mask = unit.collision_mask
        prior_mode = unit.motion_mode
        prior_snap = unit.floor_snap_length
        prior_speed = unit.floor_constant_speed
        unit.add_collision_exception_with(stock)
        unit.collision_mask |= LAYER
        unit.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
        unit.floor_snap_length = .16
        unit.floor_constant_speed = true
    _apply_pending_door(unit)
    return true

func overlaps_stock(unit: CharacterBody3D) -> bool:
    if not is_instance_valid(stock):
        return false
    var p := stock.to_local(unit.global_position)
    var dimensions := profile_size()
    return absf(p.x)<dimensions.x*.5+.57 and absf(p.z)<dimensions.z*.5+.57

func find_yard(unit: CharacterBody3D, reserved_feet := PackedVector3Array(), keep_center_clear := false) -> Vector3:
    if not is_instance_valid(stock) or not unit.is_inside_tree():
        return Vector3.INF
    var world := unit.get_world_3d().direct_space_state
    var shapes := unit.find_children("*","CollisionShape3D",false,false)
    if shapes.size()!=1 or not shapes[0].shape is CapsuleShape3D:
        return Vector3.INF
    var front: float = profile_size().z*.5
    var radius: float = shapes[0].shape.radius
    var gap_sq := pow(radius*2.+.07,2.)
    for offset: float in [0.,-.84,.84,-1.65,1.65,-2.5,2.5]:
        if keep_center_clear and absf(offset)<profile_entry().size.x*.5+radius+.06:
            continue
        for distance: float in [2.9,3.4,4.05,4.8]:
            var spot := stock.to_global(Vector3(offset,0.,front+distance))
            var reserved := false
            for prior in reserved_feet:
                if not prior.is_finite():
                    return Vector3.INF
                if Vector2(prior.x,prior.z).distance_squared_to(Vector2(spot.x,spot.z))<gap_sq:
                    reserved = true
                    break
            if reserved:
                continue
            var hit := world.intersect_ray(PhysicsRayQueryParameters3D.create(spot+Vector3.UP,spot-Vector3.UP,1,[unit.get_rid(),stock.get_rid()]))
            if hit.is_empty() or hit.collider.name!="HeightfieldTerrain" or hit.normal.y<.93:
                continue
            var feet: Vector3 = hit.position+Vector3.UP*.08
            var query := PhysicsShapeQueryParameters3D.new()
            query.shape = shapes[0].shape
            query.transform.origin = feet+shapes[0].position
            query.collision_mask = 1|2|4
            query.exclude = [unit.get_rid()]
            if world.intersect_shape(query,1).is_empty():
                return feet
    return Vector3.INF

func snapshot_position(unit: CharacterBody3D) -> Vector3:
    if actor!=unit or not overlaps_stock(unit):
        return unit.position
    var safe := find_yard(unit)
    if not safe.is_finite():
        safe = outside
    return unit.get_parent_node_3d().to_local(safe)

func leave(unit: CharacterBody3D) -> void:
    if actor!=unit:
        return
    if unit.is_inside_tree() and is_instance_valid(stock) and stock.is_inside_tree() and overlaps_stock(unit):
        var recover := find_yard(unit)
        if not recover.is_finite():
            recover = outside
        if recover.is_finite():
            unit.global_position = recover
            unit.velocity = Vector3.ZERO
    detach()

func detach() -> void:
    pending_door_actor=null
    if not is_instance_valid(actor):
        actor = null
        return
    if is_instance_valid(stock):
        actor.remove_collision_exception_with(stock)
    if actor.deployed():
        actor.collision_mask = prior_mask
        actor.motion_mode = prior_mode
        actor.floor_snap_length = prior_snap
        actor.floor_constant_speed = prior_speed
    actor = null
    outside = Vector3.INF

func retire(body: Node) -> void:
    if retired or body!=stock:
        return
    retired = true
    if is_instance_valid(actor):
        leave(actor)
    if is_instance_valid(shell):
        shell.hide()
        shell.set_deferred("collision_layer",0)
        shell.queue_free()
    for old in exterior:
        if is_instance_valid(old):
            old.show()
    exterior.clear()
