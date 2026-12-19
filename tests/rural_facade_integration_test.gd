extends SceneTree
## Compare live Quick and dynamic campaign generation with and without the cosmetic kit.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const MAIN := preload("res://scenes/main.tscn")
const CATALOG := preload("res://src/tactical/generation/rural_facade_catalog.gd")
const FORMATION := "formation_usa_line"
const OTHER := "formation_gbr_line"
const SITE := Vector2(-121.49,38.58)
var failed := false
var baseline := false
var export_preview := false
var snapshot_path := "user://rural_facade_layout_baseline.json"

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, note: String) -> void:
    if not ok:
        failed = true
        printerr(note)

func v(p: Vector3) -> Array:
    return [p.x,p.y,p.z]

func vector_list(points: Array) -> Array:
    return points.map(func(p: Vector3) -> Array: return v(p))

func footprint_signature(field, label: String) -> Dictionary:
    var signature := []
    var distinct := {}
    var generator = field.battlefield_generator
    for entry in field.obstacles:
        if not entry.has("garrison"):
            continue
        var body: StaticBody3D = entry.node
        var collision := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
        var size := (collision.shape as BoxShape3D).size
        var hold = entry.garrison
        var kit_hits := body.find_children("*","MeshInstance3D",true,false).filter(
            func(node: Node) -> bool: return node.has_meta("rural_facade_id") and node.visible)
        var cover: Dictionary = entry.cover
        signature.append([v(entry.position),entry.radius,v(size),v(collision.position),
            v(body.rotation),hold.capacity,vector_list(hold.entrances),vector_list(hold.openings),
            v(cover.position),cover.influence,cover.damage_factor,v(cover.facing)])
        for mesh in kit_hits:
            var identifier: String = mesh.get_meta("rural_facade_id")
            check(not baseline,label+" baseline must have the kit disabled")
            check(mesh.mesh.get_surface_count()==1,label+" integrated facade remains one surface")
            check(hold.entrances.size()>=2 and hold.openings.size()>=4,label+" gameplay ports remain")
            distinct[identifier] = null
    check(signature.size()>=12,label+" actual generated building coverage")
    if not baseline:
        check(distinct.size()>=3,label+" exposes at least three actual generated facade recipes")
    print("Rural facade ",label," structures=",signature.size()," recipes=",distinct.keys())
    return {"seed":generator.seed_value,"version":generator.district_version,
        "layout":signature,"terrain_signature":hash(field.terrain_services.surface_vertices),
        "objectives":vector_list(field.procedural_objectives)}

func export_recipe(source: MeshInstance3D, label: String) -> void:
    # ShaderMaterial scripts do not convert to glTF. Keep UV and vertex color
    # channels intact for a headless Blender preview to rebind its materials.
    var model := MeshInstance3D.new()
    model.name = label
    model.mesh = source.mesh
    model.scale = source.scale
    var fallback := StandardMaterial3D.new()
    fallback.vertex_color_use_as_albedo = true
    model.material_override = fallback
    var gltf := GLTFDocument.new()
    var state := GLTFState.new()
    var path := ProjectSettings.globalize_path("user://rural_facade_"+label+".glb")
    var export_result := gltf.append_from_scene(model,state)
    if export_result==OK:
        export_result = gltf.write_to_filesystem(state,path)
    model.free()
    check(export_result==OK,"Export "+path)


func export_recipes(field) -> void:
    if baseline or not export_preview:
        return
    var captured := {}
    var selected := [CATALOG.identifier(0),CATALOG.identifier(1),CATALOG.identifier(2)]
    for entry in field.obstacles:
        if not entry.has("garrison"):
            continue
        var body: StaticBody3D = entry.node
        for part in body.find_children("*","MeshInstance3D",true,false):
            if not part.has_meta("rural_facade_id") or not part.is_visible_in_tree():
                continue
            var id: String = part.get_meta("rural_facade_id")
            if id not in selected or captured.has(id):
                continue
            var name_slug := id.replace("/","_")
            export_recipe(part,name_slug)
            captured[id] = true
            if captured.size()==selected.size():
                return
    check(false,"Missing a representative aperture family in the generated preview")

func run() -> void:
    var args := OS.get_cmdline_user_args()
    baseline = "--rural-facades-off" in args
    export_preview = "--facade-export" in args
    for arg in args:
        if arg.begins_with("--facade-baseline="):
            snapshot_path = arg.trim_prefix("--facade-baseline=")
    var field = FIELD.instantiate()
    field.map_size = "local"
    field.map_seed = 442217
    field.map_biome = "temperate"
    field.strategic_region_metadata = ""
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    field.hud.hide()
    field.objectives.hide()
    var actual := {"quick":footprint_signature(field,"Quick tactical")}
    export_recipes(field)
    field.free()

    var main := MAIN.instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    game.save_system = SaveSystem.new("user://rural_facade_campaign_fixture")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    check(game.order_formation(FORMATION,SITE),"Campaign formation deploys")
    check(game.negotiate("gbr","war"),"Campaign fixture request accepted")
    GameState.Forces.settle(game.game_state.formations[OTHER],game.formation_location(FORMATION),
        game.game_state.simulation_unix_time)
    if game.intercept(FORMATION):
        var facade_field = game.battle_host.field
        facade_field.set_process(false)
        facade_field.set_physics_process(false)
        actual["campaign"] = footprint_signature(facade_field,"Dynamic campaign")
    else:
        check(false,"Open the actual campaign field host")
    main.free()
    if failed:
        quit(1)
        return
    var encoded := JSON.stringify(actual)
    if baseline:
        var file := FileAccess.open(snapshot_path,FileAccess.WRITE)
        if not file:
            check(false,"Write comparison baseline")
        else:
            file.store_string(encoded)
            file.close()
    else:
        check(FileAccess.file_exists(snapshot_path),"Run the diagnostic baseline first")
        check(FileAccess.get_file_as_string(snapshot_path)==encoded,
            "Tactical/campaign terrain, objective positions, collision, cover, and garrison data must match baseline exactly")
    if not failed:
        print("Actual Quick/campaign rural facade test passed.")
    quit(int(failed))
