extends SceneTree
## Isolated playable Quick profile; normal menus and fields never load this script.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const REVIEW := preload("res://src/tactical/generation/quick_87_movement_review.gd")

const REVIEW_ORDERS := preload("res://src/tactical/generation/quick_87_review_command.gd")

class NeutralHeadlessView extends Node3D:
    func update_pose(_unit, _dt: float) -> void:
        pass

func _initialize() -> void:
    run.call_deferred()

func fail(message: String) -> void:
    printerr("Quick #87 walkthrough: ",message)
    quit(2)

func run() -> void:
    var args := OS.get_cmdline_user_args()
    var dry := "--quick-87-dry-run" in args
    var headless := DisplayServer.get_name()=="headless"
    var sandbox := ProjectSettings.globalize_path("res://.quick87-review").replace("\\","/").to_lower()
    var actual := OS.get_user_data_dir().replace("\\","/").to_lower()
    if REVIEW.REVIEW_FLAG not in args or REVIEW.ENTRY_FLAG not in args \
            or OS.get_environment("FIELD_PORTABLE")!="1" or dry!=headless or not actual.begins_with(sandbox+"/"):
        fail("Both opt-in flags and FIELD_PORTABLE=1 required; use worktree .quick87-review as APPDATA (and --quick-87-dry-run only for headless).")
        return
    var field := FIELD.instantiate()
    field.map_size="local"
    field.map_seed=REVIEW.QUICK_SEED
    field.strategic_region_metadata=""
    root.add_child(field)
    current_scene=field
    if REVIEW.quick_eligible(field) or field.live_cottage:
        fail("An unmarked ordinary Quick battle must stay stock with identical flags.")
        return
    if dry:
        field.set_physics_process(false)
        field.set_process(false)
    field.orders=REVIEW_ORDERS.new(field)
    field.set_meta(REVIEW.SESSION,weakref(self))
    await physics_frame
    await physics_frame
    var approach := REVIEW.new()
    if not approach.prepare_quick(field):
        fail("The exact refitted, native-ground, paired model did not validate.")
        return
    field.live_cottage=approach
    await physics_frame
    var actor: TacticalUnit
    for unit: TacticalUnit in field.units:
        if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
            actor=unit
            break
    var start := approach.find_yard(actor) if actor else Vector3.INF
    if not actor or not start.is_finite():
        approach.retire(approach.stock)
        fail("No collider-checked native exterior point for existing friendly actor.")
        return
    # Deliberate spawn of the selected actor only in this disposable review.
    actor.global_position=start
    actor.move_goal=actor.position
    actor.velocity=Vector3.ZERO
    var delta: Vector3=approach.stock.global_position-start
    field.camera_position=start+Vector3.UP*8.-delta.normalized()*7.
    field.camera_yaw=atan2(-delta.x,-delta.z)
    field.camera_pitch=-.55
    field._update_camera()
    field.hud.select_all(actor)
    field.feedback="Quick #87 isolated review: V to take control, Space to resume, WASD to walk, E at doors."
    print("Quick #87 movement-only review ready. Actual Quick deployment, paired refitted doors, checked exterior ",start)
    if dry:
        await exercise(field,approach,actor,start)

func exercise(field,review,actor: TacticalUnit,start: Vector3) -> void:
    var neutral := NeutralHeadlessView.new()
    field.camera.add_child(neutral)
    field.orders.view=neutral
    var prior_mask := actor.collision_mask
    field.orders.toggle()
    field.orders.yaw=review.stock.global_rotation.y
    if not actor.possessed or not review.mobility(actor):
        fail("Ordinary possession did not acquire the scoped actor ledger.")
        return
    var front: float=REVIEW.QUICK_SIZE.z*.5
    var before := await drive(field,review,actor,Vector2(0.,-1.),front+1.18,145)
    if not before.reached or review.leaves[0].is_open:
        fail("Actual actor cannot stand at the closed pair's interaction distance.")
        return
    var closed := await drive(field,review,actor,Vector2(0.,-1.),front-.4,55)
    if closed.reached or review.stock.to_local(actor.global_position).z<=front:
        fail("The normal controlled capsule crossed the closed pair.")
        return
    var retreated := await drive(field,review,actor,Vector2(0.,1.),front+1.26,65)
    field.direct.captured=true
    var use_key := InputEventKey.new()
    use_key.keycode=KEY_E
    use_key.pressed=true
    if not retreated.reached or not field.direct.handle(use_key) or review.pending_door_actor!=actor:
        fail("The usual first-person E did not queue the nearby pair after backing away.")
        return
    await physics_frame
    review.mobility(actor)
    await physics_frame
    if not review.leaves[0].is_open or not review.leaves[1].is_open or review.backing.visible:
        fail("Paired leaf transition did not clear the entrance.")
        return
    var ingress := await drive(field,review,actor,Vector2(0.,-1.),front-1.05,150)
    if not ingress.reached or not ingress.floor or ingress.max_step>.13:
        fail("Normal direct movement did not reach the verified interior floor.")
        return
    var egress := await drive(field,review,actor,Vector2(0.,1.),front+3.93,190)
    if not egress.reached or egress.max_step>.13 or review.overlaps_stock(actor):
        fail("Normal direct movement did not return continuously to the native yard.")
        return
    var final_ingress := await drive(field,review,actor,Vector2(0.,-1.),front-1.05,230)
    if not final_ingress.reached:
        fail("Second ordinary entry failed.")
        return
    var saved: Vector3=review.snapshot_position(actor)
    var snapshot_world: Vector3=actor.get_parent_node_3d().to_global(saved)
    if review.stock.to_local(snapshot_world).z<=front+3.30:
        fail("Snapshot would retain an indoor or ramp pose.")
        return
    field.orders.leave()
    if actor.possessed or review.overlaps_stock(actor) or actor.collision_mask!=prior_mask \
            or actor.get_collision_exceptions().has(review.stock):
        fail("RTS drop left actor inside or retained a collision exception.")
        return
    var visible_art: MeshInstance3D=review.exterior[0]
    review.retire(review.stock)
    await physics_frame
    if is_instance_valid(review.shell) or not visible_art.visible or review.stock.collision_layer!=1 \
            or not review.stock.get_children().any(func(n):return n is CollisionShape3D and not n.disabled):
        fail("Teardown altered the canonical stock visual or collider.")
        return
    print("Quick #87 dry-run: ingress=",ingress," egress=",egress," safe exterior drop=",actor.global_position,
        " certified setup exterior=",start,"; stock restored; no files saved")
    quit(0)

func drive(field,review,actor: TacticalUnit,axis: Vector2,goal: float,frames: int) -> Dictionary:
    var result := {"reached":false,"floor":false,"max_step":0.}
    for i in frames:
        await physics_frame
        var before := actor.global_position
        field.orders.drive(axis,field.get_viewport().get_visible_rect().size*.5,false)
        actor.tick(1./60.,[],null,field.obstacles,field.battlefield_half,field)
        var local: Vector3=review.stock.to_local(actor.global_position)
        result.max_step = maxf(result.max_step,before.distance_to(actor.global_position))
        for j in actor.get_slide_collision_count():
            var hit := actor.get_slide_collision(j)
            if hit.get_collider()==review.shell and hit.get_normal().y>.75:
                result.floor=true
        if (axis.y<0. and local.z<=goal) or (axis.y>0. and local.z>=goal):
            result.reached=true
            break
    return result
