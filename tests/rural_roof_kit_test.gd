extends "res://tests/rural_facade_integration_test.gd"
## Roof-only A/B keeps the nine resolved facade recipes active in both worlds.
const KIT := preload("res://src/tactical/generation/village_house.gd")
const ASSET := preload("res://assets/models/buildings/bld_rural_roof_kit_v01.glb")
var stock_only := false

func run() -> void:
    stock_only = "--rural-roofs-off" in OS.get_cmdline_user_args()
    _geometry()
    var quick = FIELD.instantiate()
    quick.map_size = "local"
    quick.map_seed = 442217
    quick.map_biome = "temperate"
    quick.strategic_region_metadata = ""
    root.add_child(quick)
    quick.set_process(false)
    quick.set_physics_process(false)
    var live := {"quick":_world(quick,"Quick tactical")}
    quick.free()
    var main := MAIN.instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    game.save_system = SaveSystem.new("user://rural_roof_campaign_fixture")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    check(game.order_formation(FORMATION,SITE),"Campaign formation enters fixture")
    check(game.negotiate("gbr","war"),"Campaign fixture enables battle")
    GameState.Forces.settle(game.game_state.formations[OTHER],game.formation_location(FORMATION),
        game.game_state.simulation_unix_time)
    if game.intercept(FORMATION):
        var active = game.battle_host.field
        active.set_process(false)
        active.set_physics_process(false)
        live["campaign"] = _world(active,"Dynamic campaign")
    else:
        check(false,"Campaign fixture reached actual generated battle")
    main.free()
    if not failed:
        var frozen := JSON.stringify(live)
        var file := "user://rural_roof_layout_baseline.json"
        if stock_only:
            var out := FileAccess.open(file,FileAccess.WRITE)
            check(out!=null,"Write roof-only disabled baseline")
            if out:
                out.store_string(frozen)
                out.close()
        else:
            check(FileAccess.file_exists(file) and FileAccess.get_file_as_string(file)==frozen,
                "Roof choices must not change facade IDs, routes, terrain, objectives, cover, collision or garrison")
    print("Rural roof checks failures: ",int(failed))
    quit(int(failed))

func _world(field, label: String) -> Dictionary:
    var snap := footprint_signature(field,label)
    var roofs := {}
    var ids := []
    for entry in field.obstacles:
        if not entry.has("garrison"):
            continue
        for node in entry.node.find_children("*","MeshInstance3D",true,false):
            if not node.has_meta("rural_facade_id") or not node.is_visible_in_tree():
                continue
            var variant := str(node.get_meta("rural_roof_id",""))
            var facade := str(node.get_meta("rural_facade_id"))
            roofs[variant]=null
            var expected := "gable"
            if not stock_only:
                for recipe in range(CATALOG.RECIPES.size()):
                    if facade==CATALOG.identifier(recipe):
                        expected=KIT.ROOF_IDS[KIT.ROOF_BY_RECIPE[recipe]]
                        break
            check(variant==expected,label+" must choose the same bounded roof variant for "+facade)
            check(node.mesh.get_surface_count()==1 and node.get_child_count()==0,
                label+" roof does not add fixture nodes or draw surfaces")
            ids.append([v(entry.position),facade])
    check(roofs.size()==(1 if stock_only else 3),label+" visibly generates the expected silhouette families")
    print(label," roof variants: ",roofs.keys())
    snap["facades"]=ids
    return snap

func _fit(mesh: Mesh, origin: Vector3, direction: Vector3, only_tiles := false) -> float:
    var d := mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
    var cols: PackedColorArray = d[Mesh.ARRAY_COLOR]
    var ids: PackedInt32Array = d[Mesh.ARRAY_INDEX]
    var nearest := INF
    for i in range(0,ids.size(),3):
        if only_tiles and (cols[ids[i]].a<.3 or cols[ids[i]].a>.7):
            continue
        var hit = Geometry3D.ray_intersects_triangle(origin,direction,
            vertices[ids[i]],vertices[ids[i+1]],vertices[ids[i+2]])
        if hit != null:
            nearest=minf(nearest,origin.distance_to(hit))
    return nearest

func _facade_sign(mesh: Mesh) -> Array:
    var data := mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
    var uv: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
    var paint: PackedColorArray = data[Mesh.ARRAY_COLOR]
    var ids: PackedInt32Array = data[Mesh.ARRAY_INDEX]
    var compare := []
    for i in range(0,ids.size(),3):
        var a := ids[i]
        var b := ids[i+1]
        var c := ids[i+2]
        if maxf(vertices[a].y,maxf(vertices[b].y,vertices[c].y))>=3.32:
            continue
        for n in [a,b,c]:
            compare.append([vertices[n],normals[n],uv[n],paint[n]])
    return compare

func _gable_outward(mesh: Mesh) -> bool:
    var d := mesh.surface_get_arrays(0)
    var verts: PackedVector3Array = d[Mesh.ARRAY_VERTEX]
    var norms: PackedVector3Array = d[Mesh.ARRAY_NORMAL]
    var ids: PackedInt32Array = d[Mesh.ARRAY_INDEX]
    var ends := 0
    for i in range(0,ids.size(),3):
        var a := verts[ids[i]]
        var b := verts[ids[i+1]]
        var c := verts[ids[i+2]]
        if not (is_equal_approx(absf(a.x),4.) and is_equal_approx(a.x,b.x) and is_equal_approx(a.x,c.x)
                and is_equal_approx(maxf(a.y,maxf(b.y,c.y)),5.91)):
            continue
        # Godot triangle front faces are clockwise. Cross product and
        # explicit outward normal must face opposite directions.
        if (b-a).cross(c-a).dot(norms[ids[i]])>=0.0:
            return false
        ends+=1
    return ends==2



func _geometry() -> void:
    var source := ASSET.instantiate()
    for name in ["RuralRoofHip","RuralRoofHalfHip"]:
        var unit := source.find_child(name,true,false) as MeshInstance3D
        check(unit and unit.mesh and unit.mesh.get_surface_count()==1 and unit.transform.is_equal_approx(Transform3D.IDENTITY),
            "Each Blender template shares one reference-space material lane surface")
        if unit and unit.mesh:
            var template_mat := unit.mesh.surface_get_material(0) as StandardMaterial3D
            check(template_mat and not template_mat.albedo_texture,"Geometry-only roof adds no new atlas")
    source.free()
    for i in range(CATALOG.RECIPES.size()):
        var old := KIT.new().make(i%4,false,true,i,false)
        var new := KIT.new().make(i%4,false,true,i)
        var again := KIT.new().make((i+2)%4,false,true,i)
        var key := CATALOG.identifier(i)
        var original := old.mesh.get_aabb()
        var bounds := new.mesh.get_aabb()
        check(original.position.distance_to(bounds.position)<.001 and original.end.distance_to(bounds.end)<.001,
            key+" exact original cottage exterior envelope")
        check(old.get_meta("rural_facade_id")==key and new.get_meta("rural_facade_id")==key
            and _facade_sign(old.mesh)==_facade_sign(new.mesh),key+" identical facade, foundation and apertures")
        check(new.mesh==again.mesh and new.get_child_count()==0 and new.mesh.get_surface_count()==1,key+" cached single mesh")
        var original_n := (old.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
        var new_n := (new.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
        check(new_n<=float(original_n)*1.15,key+" no more than 15 percent change in total mesh tris")
        var variant := str(new.get_meta("rural_roof_id"))
        var end_y := 8.-_fit(new.mesh,Vector3(3.85,8.,0.),Vector3.DOWN,true)
        if variant=="gable":
            check(new.mesh==old.mesh,key+" unchanged stock gable mesh")
            check(_gable_outward(new.mesh),key+" both original-shaped gable end faces point out")
        else:
            for x in [-4.14,-3.88,-2.0,0.,2.,3.88,4.14]:
                for z in [-4.1,-3.95,-1.65,-.31,.31,1.65,3.95,4.1]:
                    var roof_y := 8.-_fit(new.mesh,Vector3(x,8.,z),Vector3.DOWN,true)
                    check(is_finite(roof_y) and roof_y>3.64 and roof_y<6.06,key+" continuous pitched roof surface")
            for side in [-1.,1.]:
                for x in [-3.90,.42,3.90]:
                    var fascia := _fit(new.mesh,Vector3(x,3.58,side*9.),Vector3.FORWARD*side)
                    check(absf(fascia-(9.-4.337587))<.005,key+" fixed continuous fascia above walls")
                var gable_join := _fit(new.mesh,Vector3(side*9.,4.64,0.33),-Vector3.RIGHT*side)
                if variant=="half_hip":
                    check(is_equal_approx(gable_join,5.),key+" clipped gable retains continuous wall infill")
            check((end_y>3.85 and end_y<4.30) if variant=="hip" else (end_y>5.22 and end_y<5.59),
                key+" measurably distinct roof at the end")
        print(key," ",variant," tris ",original_n," → ",new_n,"; end height ",end_y)
        old.free()
        new.free()
        again.free()
