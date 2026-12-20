extends "res://tests/live_grade_c_cottage_test.gd"
const VILLAGE_GLASS := preload("res://src/tactical/generation/village_house.gd")
const ESTATE := preload("res://src/tactical/generation/estate_live_entry.gd")

func run() -> void:
    OS.set_environment("FIELD_PORTABLE","1")
    var review := "--estate-review-fixture" in OS.get_cmdline_user_args()
    if review:
        Engine.set_meta(ESTATE.REVIEW_SESSION,true)
    await campaign_case()
    Engine.remove_meta(ESTATE.REVIEW_SESSION)
    print("Estate native controller failures: ",int(failed))
    quit(int(failed))

func exercise(field, _source: Dictionary) -> void:
    for i in 5:
        await physics_frame
    var trial = field.live_cottage
    if "--estate-review-fixture" not in OS.get_cmdline_user_args():
        check(not trial,"An ordinary battle does not install the isolated estate adapter")
        return
    check(trial and is_instance_valid(trial.shell) and trial.stock.name==ESTATE.ESTATE_NAME,
        "Staged the exact estate on normal field entry")
    if not trial:
        return
    for unit: TacticalUnit in field.units:
        if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
            actor = unit
            break
    check(actor!=null,"Uses one ordinary deployed infantry")
    if not actor:
        return
    var standoff: Vector3 = trial.find_yard(actor)
    check(standoff.is_finite(),"Safe, checked exterior foothold")
    if not standoff.is_finite():
        return
    var entry_z: float = trial.profile_size().z*.5
    check_estate_hits(field,trial,false)
    var old_mask := actor.collision_mask
    var old_mode := actor.motion_mode
    actor.global_position = standoff
    field.hud.select_all(actor)
    toggle(field)
    field.orders.yaw = trial.stock.global_rotation.y
    var closed := await drive_live(field,trial,Vector2(0.,-1.),entry_z-.45,90)
    check(not closed.reached and trial.mobility(actor) and not trial._leaves[0].is_open
        and not trial._leaves[1].is_open,"Closed pair stops ordinary first-person movement")
    var clear := await drive_live(field,trial,Vector2(0.,1.),entry_z+1.23,70)
    check(clear.reached,"Step back from the occupied doorway before opening")
    field.direct.captured = true
    var e := InputEventKey.new()
    e.keycode = KEY_E
    e.pressed = true
    check(field.direct.handle(e) and trial.pending_door_actor==actor,"Normal E input requests the estate pair")
    await physics_frame
    trial.mobility(actor)
    await physics_frame
    check(trial._leaves[0].is_open and trial._leaves[1].is_open,"Normal E opens both leaves")
    check_estate_hits(field,trial,true)
    var inside := await drive_live(field,trial,Vector2(0.,-1.),entry_z-1.55)
    check(inside.reached and inside.max_step<.13,"Normal first-person capsule enters and advances into the estate")
    check_generated_furnishing(trial)
    var data: Dictionary = field.snapshot_field()
    var packed: Array = data.units[actor.tactical_id-1].pos
    var saved := Vector3(packed[0],packed[1],packed[2])
    var exterior: Vector3 = trial.stock.to_local(actor.get_parent_node_3d().to_global(saved))
    check(exterior.z>entry_z+1.,"Isolated review writes a safe exterior position with no new snapshot format")
    var exit_walk := await drive_live(field,trial,Vector2(0.,1.),entry_z+2.40)
    check(exit_walk.reached and exit_walk.max_step<.13 and not trial.overlaps_stock(actor),
        "Normal first-person controller can also reverse out to native yard")
    var entered_again := await drive_live(field,trial,Vector2(0.,-1.),entry_z-1.55)
    check(entered_again.reached,"Player can reenter before leaving to RTS")
    field.orders.leave()
    check(not actor.possessed and not trial.overlaps_stock(actor) and actor.collision_mask==old_mask
        and actor.motion_mode==old_mode and not actor.get_collision_exceptions().has(trial.stock),
        "Leaving first person restores the stock actor and places it safely outside")
    actor.global_position = standoff
    field.hud.select_all(actor)
    toggle(field)
    field.orders.yaw = trial.stock.global_rotation.y
    var back_in := await drive_live(field,trial,Vector2(0.,-1.),entry_z-1.55)
    check(back_in.reached,"Second ingress works")
    trial.retire(trial.stock)
    await physics_frame
    check(not trial.overlaps_stock(actor) and actor.collision_mask==old_mask and trial.stock.collision_layer==1
        and not is_instance_valid(trial.shell),"Retiring the estate safely restores original collision and evacuates the actor")
    var restored_art := false
    for node in trial.stock.get_children():
        if node is MeshInstance3D and node.get_meta("rural_facade_id","")=="v1/estate_cottage" and node.visible:
            restored_art = true
    check(restored_art,"Retiring restores the untouched stock facade")
    field.orders.leave()

func check_estate_hits(field, trial, opened: bool) -> void:
    var canonical: Dictionary = {}
    for row: Dictionary in field.obstacles:
        if row.get("node")==trial.stock:
            canonical = row
            break
    check(not canonical.is_empty(),"Estate still owns exactly one canonical field obstacle")
    if canonical.is_empty():
        return
    var front: float = trial.profile_size().z*.5
    var center: Vector3 = trial.stock.to_global(Vector3(0.,1.54,front+.35))
    var across: Vector3 = trial.stock.to_global(Vector3(0.,1.54,front-.65))
    var center_state: Dictionary = trial.obstruction_for(canonical,center,across)
    if ESTATE.ESTATE_HIT_FLAG not in OS.get_cmdline_user_args():
        check(center_state.state==0,"Movement walkthrough does not enable estate hit overrides")
        return
    check(center_state.state==(1 if opened else 2),"The actual door pose controls the canonical center hit")
    var header: float = trial._hit_bounds.position.y+.28+trial.profile_entry().end.y+.005
    var high_a: Vector3 = trial.stock.to_global(Vector3(0.,header,front+.35))
    var high_b: Vector3 = trial.stock.to_global(Vector3(0.,header,front-.65))
    check(trial.obstruction_for(canonical,high_a,high_b).state==2,
        "A point 5 mm above the fitted door still hits the fixed wall")
    var virtual := {"team":0,"type":"ball","seed":.5,"accuracy":1.,"damage":10.,"power":3.,"seat":-1,"breach":0}
    var before: int = field.field_step
    field.field_step = 1
    var speed: float = field.ballistics.rules.rounds.ball.speed
    var event: Dictionary = field.ballistics.trace(field,center,center.direction_to(across)*speed,
        center.distance_to(across),virtual,[canonical])
    var wall: Dictionary = field.ballistics.trace(field,high_a,high_a.direction_to(high_b)*speed,
        high_a.distance_to(high_b),virtual,[canonical])
    field.field_step = before
    var address: int = field.obstacles.find(canonical)
    check(event.wall==(-1 if opened else address) and wall.wall==address,
        "Ordinary indexed game event uses a single canonical door or wall result")

func check_generated_furnishing(trial) -> void:
    var art := trial.shell.get_node_or_null("GeneratedEstateFurnishings") as MeshInstance3D
    var wanted := ESTATE.ESTATE_FURNISH_FLAG in OS.get_cmdline_user_args()
    check(is_instance_valid(art)==wanted,"Generated furnishing is explicitly opt-in")
    var panes := trial.shell.get_node_or_null("VerifiedInteriorGlazing") as MeshInstance3D
    var glass_enabled := wanted and ESTATE.ESTATE_GLASS_FLAG in OS.get_cmdline_user_args()
    check(is_instance_valid(panes)==glass_enabled,"Clear panes require both a generated interior and a separate explicit flag")
    if panes:
        check(panes.mesh.get_surface_count()==1 and panes.mesh.surface_get_array_len(0)==60
            and panes.get_child_count()==0 and panes.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
            "Ten windows use one shared visual surface of twenty triangles and no colliders")
        var rendered := trial.shell.get_node("EstateFrontEntryPreview") as MeshInstance3D
        var rendered_faces := rendered.mesh.get_faces()
        var stock_visual: MeshInstance3D
        for child in trial.stock.get_children():
            if child is MeshInstance3D and child.get_meta("rural_facade_id","")=="v1/estate_cottage":
                stock_visual = child
                break
        var stock_faces := stock_visual.mesh.get_faces()
        var passes := 0
        for row: Dictionary in VILLAGE_GLASS._glazing_rows(6):
            var rect: Rect2 = row.rect
            var x := rect.get_center().x-rect.size.x*.22
            var y := rect.get_center().y-rect.size.y*.20
            var normal: Vector3 = {"front":Vector3.BACK,"rear":Vector3.FORWARD,
                "left":Vector3.LEFT,"right":Vector3.RIGHT}[row.face]
            var tangent := Vector3.BACK if row.face in ["left","right"] else Vector3.RIGHT
            var point := tangent*x+Vector3.UP*y
            var outer := point+normal*4.23
            var inner := point+normal*3.61
            if ray_has_triangle(stock_faces,outer,inner) and not ray_has_triangle(rendered_faces,outer,inner)                     and not ray_has_triangle(rendered_faces,inner,outer):
                passes += 1
        check(passes==10,"All ten windows retain both-sided view through their non-mullion sample")
        print("Estate furnished visual windows: ",passes,"/10 opaque stock, open reveal in both directions")
    if not wanted or not is_instance_valid(art):
        return
    var table: CollisionShape3D
    var floor_top := NAN
    var count := 0
    for part in trial.shell.get_children():
        if not part is CollisionShape3D:
            continue
        var id: String = part.get_meta("id","")
        if part.get_meta("role","")=="floor":
            floor_top = part.position.y+part.shape.size.y*.5
        elif part.get_meta("role","")=="prop":
            count += 1
            if id.ends_with(":table:top"):
                table = part
    check(is_finite(floor_top) and absf(art.position.y+.09-floor_top)<.0001 and count<=32 and count>0,
        "The visual furniture and all bounded prop boxes share one real floor datum")
    check(table!=null,"Generated props include the real render table profile")
    if not table:
        return
    var from := actor.global_transform
    from.origin = trial.stock.to_global(Vector3(0.,floor_top+.025,table.position.z))
    var toward: Vector3 = trial.stock.global_basis*Vector3(table.position.x,0.,0.)
    var hit := KinematicCollision3D.new()
    var contacted := actor.test_move(from,toward,hit)
    var matched := false
    if contacted and hit.get_collider()==trial.shell:
        var owner: int = trial.shell.shape_find_owner(hit.get_collider_shape_index())
        var shape: Object = trial.shell.shape_owner_get_owner(owner)
        matched = String(shape.get_meta("id","")).contains(":table:")
    check(matched,"The normal possessed capsule contacts the rendered table, not an invisible wall")
    print("Estate generated furniture variant=",art.get_meta("validated_plan")," shapes=",count,
        " normal_capsule_hit_table=",matched)

func ray_has_triangle(faces: PackedVector3Array, a: Vector3, b: Vector3) -> bool:
    for i in range(0,faces.size(),3):
        if Geometry3D.segment_intersects_triangle(a,b,faces[i],faces[i+1],faces[i+2])!=null:
            return true
    return false
