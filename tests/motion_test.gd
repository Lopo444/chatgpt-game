extends SceneTree
var failed := false
func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, reason: String) -> void:
    if not ok:
        failed = true
        printerr(reason)

func run() -> void:
    var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    root.add_child(field)
    field.set_physics_process(false)
    var u = field.units.filter(func(x):return x.team==0 and x.kind=="infantry")[0]
    var tank = field.units.filter(func(x):return x.team==0 and x.kind=="vehicle")[0]
    var v = u.presentation
    var detailed := ResourceLoader.exists("res://assets/local_detail/phase4/motions.res") and OS.get_environment("FIELD_PORTABLE")!="1" and OS.get_environment("FIELD_MOTION_OFF")!="1"
    check((v.motion!=null)==detailed,"Library selection")
    var p: Vector3 = u.position
    field.camera.position = p+Vector3.UP*3
    if detailed and v.motion:
        var anim: AnimationPlayer = v.player
        for key in anim.get_animation_library("ops").get_animation_list():
            var clip := anim.get_animation("ops/"+key)
            check(clip.get_track_count()>=20 and clip.length>0,key)
            for track in clip.get_track_count():
                if clip.track_get_type(track)==Animation.TYPE_POSITION_3D:
                    for k in clip.track_get_key_count(track):
                        var pos: Vector3 = clip.track_get_key_value(track,k)
                        check(absf(pos.x)<0.03 and absf(pos.z)<0.03,"Root drift")
        var rig: Skeleton3D = v.motion.rig
        for key in ["back","right","low_reload"]:
            anim.play("ops/"+key,0)
            var closest := INF
            for frame in 20:
                anim.seek(anim.current_animation_length*frame/20.0,true)
                var low := rig.get_bone_global_pose(rig.find_bone("mixamorig_Spine")).origin
                var chest := (rig.get_bone_global_pose(rig.find_bone("mixamorig_LeftArm")).origin+rig.get_bone_global_pose(rig.find_bone("mixamorig_RightArm")).origin)*0.5
                for side in ["Left","Right"]:
                    var elbow := rig.get_bone_global_pose(rig.find_bone("mixamorig_"+side+"ForeArm")).origin
                    closest = minf(closest,elbow.distance_to(Geometry3D.get_closest_point_to_segment(elbow,low,chest)))
            check(closest>0.13,"Elbow clearance "+key)
        for row in [[0,6,"dash"],[1,0,"low"],[1,1,"sneak"],[2,0,"flat"],[2,1,"crawl"],[0,0,"ready"]]:
            u.set_posture(row[0])
            v.advance(Vector3.FORWARD*row[1],0.05)
            if row[2]=="flat":
                check(anim.current_animation=="ops/down","Prone transition")
            v.advance(Vector3.FORWARD*row[1],1)
            anim.advance(.03)
            check(anim.current_animation=="ops/"+row[2],row[2])
            check(u.position==p and v.scale==Vector3.ONE,"Simulation owns transform")
        check(tank.presentation.treads.size()==2,"Track binding")
        tank.presentation.advance(Vector3.FORWARD*4,.1)
        check(tank.presentation.treads[0].uv1_offset.y!=0,"Belt motion")
        u.take_hit(1)
        check(anim.current_animation=="ops/hit","Hit reaction")
    field.selected.append(u)
    field.orders.toggle()
    field.orders.command(KEY_I)
    check(field.orders.first_person and u.possessed and not u.visible,"Possession")
    # FPS now requires a visible weapon even without the private motion rig.
    const Arms = preload("res://src/tactical/arm_view.gd")
    const Simple = preload("res://src/tactical/weapon_view.gd")
    var detail_view: bool = detailed and Arms.available()
    var view = field.orders.view
    check(view!=null and view.visible,"Visible viewmodel")
    if detail_view:
        check(view is Arms,"Detailed viewmodel")
    else:
        check(view is Simple and view.rifle.mesh!=null,"Fallback weapon geometry")
    var ammo: Array = u.kit.rounds().duplicate()
    check(u.begin_shot(),"Fire")
    v.advance(Vector3.ZERO,.1)
    if detailed:
        check(v.player.current_animation=="ops/fire","Fire pose")
    check(u.kit.reload_weapon(),"Reload")
    v.advance(Vector3.ZERO,.1)
    if detailed:
        check(v.player.current_animation=="ops/reload","Reload pose")
    field.orders.leave()
    check(u.visible and not u.possessed and field.orders.view==null,"Return to RTS")
    var i: int = field.obstacles.find_custom(func(o):return o.has("garrison"))
    var obj = field.obstacles[i]
    field.damage_structure(i,40)
    check(obj.node.get_meta("broken_stage",0)==1 and obj.node.has_node("Spall") and not obj.destroyed,"Partial damage")
    var snap = field.snapshot_field()
    field.free()
    field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    root.add_child(field)
    field.restore_field(snap)
    obj = field.obstacles[i]
    check(obj.node.get_meta("broken_stage",0)==1 and obj.garrison.integrity==60,"Damage restore")
    field.damage_structure(i,35)
    check(obj.node.get_meta("broken_stage",0)==2,"Heavy damage")
    field.damage_structure(i,25)
    check(obj.destroyed and not obj.node.visible and obj.cover not in field.terrain_services.cover_features,"Collapse")
    u = field.units.filter(func(x):return x.team==0 and x.kind=="infantry")[0]
    check(u.kit.remaining>0 and u.kit.rounds()[0]==ammo[0]-1,"Reload restore")
    u.kit.advance(30)
    check(u.kit.rounds()[0]+u.kit.rounds()[1]==ammo[0]+ammo[1]-1,"Ammunition conservation")
    u.take_hit(u.hp,Vector3.RIGHT)
    check(not u.deployed() and u.collision_layer==0,"Death")
    field.free()
    if not failed:
        print("Motion tests passed.")
    quit(int(failed))
