extends SceneTree
## Exercises the art-only room planner and actual Quick and campaign shell hook.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const MAIN := preload("res://scenes/main.tscn")
const ROOM := preload("res://src/tactical/generation/rural_room_layout.gd")
const PILOT := preload("res://src/tactical/generation/rural_interior_pilot.gd")
const FORMATION := "formation_usa_line"
const OTHER := "formation_gbr_line"
const SITE := Vector2(-121.49,38.58)
var failed := false

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, reason: String) -> void:
    if not ok:
        failed = true
        printerr(reason)

func fixture_plans() -> void:
    var names := {}
    for i in 36:
        var footprint := Vector2(5.5+float(i%6)*1.1,5.5+float(i%4)*1.6)
        var lot := Vector2(i*5,i*i%73)
        var layout := ROOM.furnish(footprint,3135,lot)
        check(layout==ROOM.furnish(footprint,3135,lot),"Same lot and seed must match exactly")
        var rect: Rect2 = layout.room
        var aisle: Rect2 = layout.aisle
        check(is_equal_approx(aisle.size.x,1.4) and is_zero_approx(aisle.get_center().x)
            and is_equal_approx(aisle.size.y,rect.size.y),"Centered aisle runs from door to door")
        var kinds := {}
        for a in layout.props.size():
            var piece: Dictionary = layout.props[a]
            var box: Rect2 = piece.bounds
            kinds[piece.kind] = kinds.get(piece.kind,0)+1
            check(rect.encloses(box) and not aisle.intersects(box),"Furniture/partition fits outside the clear aisle")
            for b in a:
                check(not box.intersects(layout.props[b].bounds),"Furniture and partition footprints do not collide")
        check(kinds.table==1 and kinds.chair==2 and kinds.partition==1,"Expected seating and partition")
        var feature: String = ["hearth","work_rack","shelf"][layout.variant]
        check(kinds.get(feature,0)==1,"Distinct room furnishing: "+feature)
        if layout.variant==0:
            check(kinds.get("counter",0)==1 and kinds.get("return",0)==1,"Kitchen has a continuous L counter")
        if not names.has(layout.id):
            var surface := ROOM.mesh_for(layout)
            check(surface.get_surface_count()==1,"Room shares a single mesh surface")
            var tris := (surface.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3.
            check(tris<=1100,"Room mesh remains below its prototype budget")
            print("Plan ",layout.id," triangles=",tris)
        names[layout.id] = true
    check(names.size()==3,"All three seeded room layouts encountered")
    check(ROOM.furnish(Vector2(5.49,7.),42,Vector2.ZERO).is_empty(),"Compact rooms below fit limit use no art")
    if "--interior-export" in OS.get_cmdline_user_args():
        var wrote := {}
        for i in 24:
            var layout := ROOM.furnish(Vector2(7.5,6.75),3142,Vector2(i*3,11))
            if wrote.has(layout.id):
                continue
            var node := MeshInstance3D.new()
            node.name = layout.id
            node.mesh = ROOM.mesh_for(layout)
            var preview := StandardMaterial3D.new()
            preview.vertex_color_use_as_albedo = true
            node.material_override = preview
            var doc := GLTFDocument.new()
            var state := GLTFState.new()
            var err := doc.append_from_scene(node,state)
            if err==OK:
                err = doc.write_to_filesystem(state,ProjectSettings.globalize_path(
                    "user://meridian_room_"+String(layout.id).replace(" ","_")+".glb"))
            node.free()
            check(err==OK,"Headless room geometry export")
            wrote[layout.id] = true
        check(wrote.size()==3,"Export all three room templates")

func prove_field(field, label: String) -> void:
    var generator = field.battlefield_generator
    var world: Node3D = generator.root
    var slots: Dictionary = world.get_meta(PILOT.ROOT_SLOTS,{})
    var snapshot: Dictionary = field.damage.snapshot(field)
    if not PILOT.requested:
        check(slots.is_empty(),label+" normal mode instantiates no room pilots")
        return
    check(slots.size()>=2 and slots.size()<=3,label+" covers two to three opted-in generated homes")
    var triangle_count := 0
    for id in slots:
        var pilot = slots[id]
        var collider := pilot.building.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
        var shape := collider.shape as BoxShape3D
        var plan: Dictionary = pilot.plan
        var measured: Rect2 = plan.room
        check(is_equal_approx(measured.size.x,shape.size.x-ROOM.WALL_MARGIN*2.) and
            is_equal_approx(measured.size.y,shape.size.z-ROOM.WALL_MARGIN*2.),label+" furnishing plan uses actual lot dimensions")
        var before_mask: int = pilot.building.collision_mask
        var before_layer: int = pilot.building.collision_layer
        var render_layer: int = pilot.facade.layers
        var obstruction: Array[Vector3] = field.navigation.route(pilot.building.position+Vector3(16,0,0),
            pilot.building.position+Vector3(-16,0,0),"infantry")
        pilot.show_cutaway(true)
        check(pilot.showing and pilot.room.mesh.get_surface_count()==1 and pilot.facade.layers==0,label+" one cutaway surface")
        check(pilot.room.get_parent()==world and pilot.room.get_child_count()==0,label+" room stays outside gameplay building tree")
        check(pilot.building.collision_mask==before_mask and pilot.building.collision_layer==before_layer and
            not collider.disabled and collider.shape==shape,label+" original live blocker is identical")
        var tris := int((pilot.room.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3.)
        var view_bounds: AABB = pilot.room.mesh.get_aabb()
        check(tris<=1100,label+" actual mesh remains within the display budget")
        check(view_bounds.position.x>=measured.position.x-.001 and view_bounds.position.z>=measured.position.y-.001 and
            view_bounds.end.x<=measured.end.x+.001 and view_bounds.end.z<=measured.end.y+.001,
            label+" no furniture leaks past the room cutaway footprint")
        triangle_count += tris
        check(obstruction==field.navigation.route(pilot.building.position+Vector3(16,0,0),
            pilot.building.position+Vector3(-16,0,0),"infantry"),label+" navigation unchanged in cutaway")
        pilot.show_cutaway(false)
        check(pilot.facade.layers==render_layer and not pilot.room.visible,label+" exterior restored")
    check(field.damage.snapshot(field)==snapshot,label+" damage/save state unchanged")
    print(label," pilot rooms=",slots.size()," aggregate triangles=",triangle_count)

func run() -> void:
    fixture_plans()
    var field = FIELD.instantiate()
    field.map_size = "local"
    field.map_seed = 442217
    field.strategic_region_metadata = ""
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    prove_field(field,"Quick")
    field.free()

    var main := MAIN.instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    game.save_system = SaveSystem.new("user://rural_room_fixture")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    check(game.order_formation(FORMATION,SITE),"Campaign fixture deploys")
    check(game.negotiate("gbr","war"),"Campaign fixture initializes")
    GameState.Forces.settle(game.game_state.formations[OTHER],game.formation_location(FORMATION),
        game.game_state.simulation_unix_time)
    if game.intercept(FORMATION):
        var active = game.battle_host.field
        active.set_physics_process(false)
        active.set_process(false)
        prove_field(active,"Campaign")
    else:
        check(false,"Actual campaign host can open")
    main.free()
    if not failed:
        print("Rural room pilot checks passed.")
    quit(int(failed))
