extends "res://tests/live_grade_c_cottage_test.gd"

const FURNITURE := preload("res://src/tactical/generation/grade_c_furniture_profile.gd")

func exercise(field, source: Dictionary) -> void:
    for i in 4:
        await physics_frame
    var trial = field.live_cottage
    if not trial:
        await super.exercise(field,source)
        return
    var props: Array[CollisionShape3D] = []
    var floor_y := NAN
    for child in trial.shell.get_children():
        if not child is CollisionShape3D:
            continue
        if child.get_meta("role","")=="prop":
            props.append(child)
        if child.get_meta("role","")=="floor":
            floor_y = child.position.y+child.shape.size.y*.5
    var enabled := FURNITURE.requested()
    check(props.size()==(16 if enabled else 0) and trial.shell.has_meta("grade_c_furniture_collision")==enabled,
        "Scoped furniture only when extra opt-in is active")
    check(FURNITURE.descriptors(LIVE.LOT,"bad",floor_y).is_empty()
        and FURNITURE.descriptors(LIVE.LOT+Vector3(.2,0,0),LIVE.DIGEST,floor_y).is_empty()
        and FURNITURE.descriptors(LIVE.LOT,LIVE.DIGEST,NAN).is_empty(),"Wrong asset, fit, invalid datum fail closed")
    var terrain: Array[Node] = field.find_children("HeightfieldTerrain","StaticBody3D",true,false)
    var invalid_fit: Dictionary = LIVE.GRADE.prepare(trial.stock,terrain[0],source.data,true,"not-the-pinned-asset")
    check(not invalid_fit.is_empty() and not invalid_fit.shell.has_meta("grade_c_furniture_collision")
        and invalid_fit.shell.find_children("*","CollisionShape3D",false,false).size()==8,
        "Malformed furniture contract returns original profile without partial colliders")
    if not invalid_fit.is_empty():
        invalid_fit.shell.free()
    if enabled:
        var refs := FURNITURE.descriptors(LIVE.LOT,LIVE.DIGEST,floor_y)
        var audit := {}
        for row in refs:
            audit[row.id]=row
        for shape in props:
            var ref: Dictionary = audit.get(shape.get_meta("id",""),{})
            check(not ref.is_empty() and shape.position.is_equal_approx(ref.center+Vector3.UP*floor_y)
                and shape.shape.size.is_equal_approx(ref.size),"Exact floor applied once")
        for unit: TacticalUnit in field.units:
            if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
                actor = unit
                break
        var original := actor.global_transform
        var original_goal := actor.move_goal
        var entry_z := LIVE.LOT.z*.5
        actor.global_position = trial.stock.to_global(Vector3(0.,0.,entry_z+3.45))
        actor.global_position.y = field.terrain_height_at(actor.global_position)+.08
        field.hud.select_all(actor)
        toggle(field)
        field.orders.yaw = trial.stock.global_rotation.y
        var inward := await drive_live(field,trial,Vector2(0.,-1.),.35)
        check(inward.reached and inward.max_step<.13,"Ordinary capsule reaches real indoor turnaround past table's front edge")
        check_capsule(trial,Vector3(0.,floor_y+.025,.87),Vector3(2.1,0.,0.),"table")
        check_capsule(trial,Vector3(0.,floor_y+.025,.87),Vector3(-2.7,0.,0.),"counter")
        check_capsule(trial,Vector3(1.477,floor_y+.025,-1.7),Vector3(0.,0.,-1.30),"hearth")
        var ray := PhysicsRayQueryParameters3D.create(
            trial.stock.to_global(Vector3(1.844895,floor_y+.30,.1)),
            trial.stock.to_global(Vector3(1.844895,floor_y+.30,1.65)),LIVE.LAYER)
        check(actor.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"No invisible solid box under table")
        var outward := await drive_live(field,trial,Vector2(0.,1.),entry_z+3.30)
        check(outward.reached and outward.max_step<.13,"Ordinary capsule reverses continuously and exits open doorway")
        field.orders.leave()
        actor.global_transform = original
        actor.move_goal = original_goal
    await super.exercise(field,source)

func check_capsule(trial, local: Vector3, motion: Vector3, expected: String) -> void:
    var hit := KinematicCollision3D.new()
    var from := actor.global_transform
    from.origin = trial.stock.to_global(local)
    var cast := actor.test_move(from,trial.stock.global_basis*motion,hit)
    var label := ""
    if cast and hit.get_collider()==trial.shell:
        var owner: int = trial.shell.shape_find_owner(hit.get_collider_shape_index())
        var collider: Object = trial.shell.shape_owner_get_owner(owner)
        label = str(collider.get_meta("id",""))
    check(label.begins_with("grade_c_prop:"+expected),"Standing production capsule contacts "+expected+" (hit "+label+")")
