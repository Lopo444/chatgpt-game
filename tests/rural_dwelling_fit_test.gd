extends "res://tests/rural_facade_integration_test.gd"
## Compare actual Quick/campaign geometry with the same accepted lots and fit art off.
const FIT := preload("res://src/tactical/generation/rural_dwelling_fit.gd")
const SOURCE := preload("res://assets/models/buildings/bld_rural_dwelling_sizes_v01.glb")
var art_off := false

func run() -> void:
    art_off = "--rural-dwelling-fits-off" in OS.get_cmdline_user_args()
    _verify_fits()
    var quick = FIELD.instantiate()
    quick.map_size = "local"
    quick.map_seed = 442217
    quick.map_biome = "temperate"
    quick.strategic_region_metadata = ""
    root.add_child(quick)
    quick.set_process(false)
    quick.set_physics_process(false)
    var actual := {"quick":_signature(quick,"Quick tactical")}
    quick.free()
    var main := MAIN.instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    game.save_system = SaveSystem.new("user://rural_dwelling_fit_campaign")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    check(game.order_formation(FORMATION,SITE),"Campaign fixture orders the formation")
    check(game.negotiate("gbr","war"),"Campaign fixture sets up battle")
    GameState.Forces.settle(game.game_state.formations[OTHER],game.formation_location(FORMATION),game.game_state.simulation_unix_time)
    if game.intercept(FORMATION):
        var field = game.battle_host.field
        field.set_process(false)
        field.set_physics_process(false)
        actual["campaign"]=_signature(field,"Dynamic campaign")
    else:
        check(false,"Campaign fixture opens real dynamic battle")
    main.free()
    if not failed:
        var stamp := JSON.stringify(actual)
        var snapshot := "user://rural_dwelling_fit_baseline.json"
        if art_off:
            var dest := FileAccess.open(snapshot,FileAccess.WRITE)
            check(dest!=null,"Write baseline file")
            if dest:
                dest.store_string(stamp)
                dest.close()
        else:
            check(FileAccess.file_exists(snapshot) and FileAccess.get_file_as_string(snapshot)==stamp,
                "Fit art must not change facade routing, terrain/objectives, cover, colliders, or garrison")
    print("Rural dwelling fit failures: ",int(failed))
    quit(int(failed))

func _signature(field, label: String) -> Dictionary:
    var sig := footprint_signature(field,label)
    var chosen := {}
    var lots := []
    for entry in field.obstacles:
        if not entry.has("garrison"):
            continue
        var body := entry.node as Node3D
        var col := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
        var size := (col.shape as BoxShape3D).size
        for part in body.get_children():
            if part.has_meta("rural_dwelling_fit"):
                var kind := str(part.get_meta("rural_dwelling_fit"))
                var wanted := FIT.archetype(size)
                check(not art_off and wanted>=0 and FIT.FAMILY[wanted]==kind and _inside(part,size),
                    label+" actual art must fit its existing collision footprint")
                check(body.get_meta("visual_architecture","")=="brick","Only intended brick cottage lots can use size fits")
                chosen[kind] = chosen.get(kind,0)+1
                lots.append([v(entry.position),part.get_meta("rural_source_recipe")])
            elif part.has_meta("rural_facade_id"):
                lots.append([v(entry.position),part.get_meta("rural_facade_id")])
    if art_off:
        check(chosen.is_empty(),label+" diagnostic leaves all art unchanged")
    else:
        check(chosen.size()==2,label+" displays both actual fitted generator dwelling families")
    print(label," dwelling fits ",chosen)
    sig["facades"]=lots
    return sig

func _inside(part: MeshInstance3D, size: Vector3) -> bool:
    var b := part.mesh.get_aabb()
    return part.transform.is_equal_approx(Transform3D.IDENTITY) and b.position.x>=-size.x*.5-.003 \
        and b.end.x<=size.x*.5+.003 and b.position.z>=-size.z*.5-.003 and b.end.z<=size.z*.5+.003 \
        and b.end.y<=size.y+.003 and b.position.y<0.0 and part.mesh.get_surface_count()==1

func _entry(mesh: Mesh, z: float) -> float:
    var a := mesh.surface_get_arrays(0)
    var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
    var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
    var origin := Vector3(.19,.17,z)
    var nearest := INF
    for i in range(0,ids.size(),3):
        var h = Geometry3D.ray_intersects_triangle(origin,Vector3.DOWN,pts[ids[i]],pts[ids[i+1]],pts[ids[i+2]])
        if h!=null:
            nearest=minf(nearest,origin.distance_to(h))
    return .17-nearest

func _head_depth(mesh: Mesh, x: float, height: float, sign_z: float) -> float:
    var a := mesh.surface_get_arrays(0)
    var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
    var ids: PackedInt32Array = a[Mesh.ARRAY_INDEX]
    var origin := Vector3(x,height,9.*sign_z)
    var nearest := INF
    for i in range(0,ids.size(),3):
        var h = Geometry3D.ray_intersects_triangle(origin,Vector3.FORWARD*sign_z,
            pts[ids[i]],pts[ids[i+1]],pts[ids[i+2]])
        if h!=null:
            nearest=minf(nearest,origin.distance_to(h))
    return 9.-nearest



func _window_lock(stock: Mesh, fit: Mesh, half_x: float, half_z: float) -> bool:
    var a: PackedVector3Array = stock.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    var b: PackedVector3Array = fit.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
    if a.size()!=b.size():return false
    for i in a.size():
        var before := a[i]
        var after := b[i]
        if not is_equal_approx(before.y,after.y):
            return false
        if absf(before.x)<.70 and not is_equal_approx(before.x,after.x):
            return false
        if absf(before.z)<.80 and not is_equal_approx(before.z,after.z):
            return false
        if absf(before.x)>1.45 and not is_equal_approx(before.x+signf(before.x)*half_x,after.x):
            return false
        if absf(before.z)>1.51 and not is_equal_approx(before.z+signf(before.z)*half_z,after.z):
            return false
    return true

func _croft_gable_solid(mesh: Mesh, outer: float, side: float) -> bool:
    var data := mesh.surface_get_arrays(0)
    var pts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
    var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
    # Correct offset ridge is Blender +Y / Godot -Z. Cast just beneath
    # the verge, through the patch that was open before the sign fix.
    var origin := Vector3(9.*side,4.165,-.255)
    var nearest := INF
    for i in range(0,ids.size(),3):
        var hit = Geometry3D.ray_intersects_triangle(origin,-Vector3.RIGHT*side,
            pts[ids[i]],pts[ids[i+1]],pts[ids[i+2]])
        if hit!=null:
            nearest=minf(nearest,origin.distance_to(hit))
    return absf((9.-nearest)-(outer-.095))<.005



func _verify_fits() -> void:
    var source := SOURCE.instantiate()
    var prior_atlas: Texture2D
    var shapes := [
        [Vector3(6.13,5.05,5.72),Vector3(6.53,5.65,6.14),Vector3(7.24,5.96,6.77)],
        [Vector3(7.37,6.16,6.62),Vector3(7.98,6.65,7.34),Vector3(8.83,7.17,8.43)]
    ]
    for i in range(shapes.size()):
        var base := source.find_child(FIT.TEMPLATES[i],true,false) as MeshInstance3D
        check(base and base.mesh and base.mesh.get_surface_count()==1,"Authoring template single opaque surface")
        if not base:
            continue
        for size in shapes[i]:
            var fit := FIT.make(size)
            check(fit and _inside(fit,size),"No roof extends outside or above its matched collider")
            if not fit:
                continue
            var again := FIT.make(size)
            check(again and fit.mesh==again.mesh,"Geometry and materials are reused for the same fit bin")
            if again:again.free()
            var target: Vector2 = fit.get_meta("rural_dwelling_fit_dimensions")
            var half_shift: Vector2 = (target-FIT.NOMINAL[i])*.5
            check(_window_lock(base.mesh,fit.mesh,half_shift.x,half_shift.y),"All fixture coordinates retain rigid dimensions")
            var outer := fit.mesh.get_aabb().end.z
            for edge in [-1.,1.]:
                var threshold := _entry(fit.mesh,edge*(outer-.028))
                check(threshold>=.040 and threshold<=.10,"Ground touching opposed entry threshold, not a floating slab")
                var openings := [Vector2(-1.85,2.28),Vector2(0.,2.22),Vector2(1.87,2.25)] if i==0 else [
                    Vector2(-2.30,2.34),Vector2(0.,2.28),Vector2(2.32,2.33),
                    Vector2(-2.30,4.30),Vector2(0.,4.30),Vector2(2.32,4.32)]
                for opening in openings:
                    var x: float = FIT._axis(opening.x+.157,half_shift.x,FIT.WIDTH_MORPH[i]).x * -edge
                    var head := _head_depth(fit.mesh,x,opening.y-.034,edge)
                    check(head>outer-.28 and head<outer-.17,"Each facade head rail is physically backed, not a sky slit")
            if i==0:
                for e in [-1.,1.]:
                    check(_croft_gable_solid(fit.mesh,fit.mesh.get_aabb().end.x,e),
                        "Offset croft gable actually meets the roof on both ends, with no gap")
            var mat := fit.mesh.surface_get_material(0) as StandardMaterial3D
            check(mat and mat.albedo_texture and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,
                "Fitted family shares one opaque atlas")
            if mat and mat.albedo_texture:
                var tex := mat.albedo_texture.get_image()
                check(tex and tex.get_size()==Vector2i(1024,1024) and tex.has_mipmaps(),"Same real mipmapped 1K atlas")
                if prior_atlas:check(mat.albedo_texture==prior_atlas,"Both shapes share the same atlas resource")
                prior_atlas=mat.albedo_texture
            fit.free()
    source.free()
    for no_fit in [Vector3(5.5,4.2,5.1),Vector3(7.8,5.8,7.2),Vector3(9.2,7.,8.2),Vector3(6.6,4.9,6.2)]:
        var skipped := FIT.make(no_fit)
        check(skipped==null,"Undersize, oversize or too-low lots retain original visual")
        if skipped:skipped.free()
