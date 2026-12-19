extends "res://tests/rural_interior_layout_test.gd"

const SASH := preload("res://src/tactical/generation/paired_sash_croft.gd")
const ABI := "user://paired_sash_croft_abi.json"
var enabled := false
var negative := false

func run() -> void:
    enabled = "--paired-sash-crofts" in OS.get_cmdline_user_args()
    negative = "--expect-old-sash-art" in OS.get_cmdline_user_args()
    check(not SASH.can_fit(Vector3(6.74,6.,6.34)) and not SASH.can_fit(Vector3(6.8,6.,6.52)),
        "A real fixed-size exterior must not be squeezed into an unrelated lot")
    print("Exact target hash bucket: ",SASH.bucket(1735689600,Vector2(57.641674,119.678627)))
    var quick_signatures := []
    var quick_pairs := 0
    for seed in [442217,442218,442219,81214]:
        var field = FIELD.instantiate()
        field.map_size = "local"
        field.map_seed = seed
        field.strategic_region_metadata = ""
        root.add_child(field)
        field.set_process(false)
        field.set_physics_process(false)
        var inspected := inspect_field(field,"Quick "+str(seed))
        quick_signatures.append(inspected.signature)
        quick_pairs += inspected.eligible.size()
        field.free()

    var main := MAIN.instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    game.save_system = SaveSystem.new("user://paired_sash_croft_test_campaign")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    check(game.order_formation(FORMATION,SITE),"Campaign route accepted")
    check(game.negotiate("gbr","war"),"Campaign fixture war")
    GameState.Forces.settle(game.game_state.formations[OTHER],game.formation_location(FORMATION),
        game.game_state.simulation_unix_time)
    if not game.intercept(FORMATION):
        check(false,"Real campaign tactical scene")
        main.free()
        quit(1)
        return
    var key: String = game.battle_hosts.keys().front()
    var field = game.battle_host.field
    game.set_paused(true)
    field.set_process(false)
    field.set_physics_process(false)
    var campaign := inspect_field(field,"California campaign")
    var target := int(campaign.witness)
    if target<0:
        check(false,"Expected exact accepted California witness #47")
        main.free()
        quit(1)
        return
    var body: StaticBody3D = field.obstacles[target].node
    var part := croft(body)
    check(part!=null and part.get_meta("rural_source_recipe","")==SASH.STYLE
        and body.global_position.distance_to(Vector3(57.641674,-1.087071,119.678627))<.004,
        "Exact accepted market smallholding and source pose")
    check(part!=null and part.has_meta(SASH.META)==(enabled and not negative),
        "Exact lot #47 uses candidate only when explicitly allowed")
    var signature := JSON.stringify([quick_signatures,campaign.signature])
    if not enabled:
        field.damage_structure(target,45,false)
        var out := FileAccess.open(ABI,FileAccess.WRITE)
        check(out!=null,"Can persist pre-art invariants")
        if out:
            out.store_string(JSON.stringify({"layout":signature,"damage":JSON.stringify(damage(field,target))}))
            out.close()
        check(game.save_game(1),"Write a test-only old-art campaign save with damaged croft")
    elif FileAccess.file_exists(ABI):
        var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(ABI))
        check(old.layout==signature,"Layout, marker/collider, routes, terrain/RNG and cover agree")
        var pristine_material: Material = part.get_active_material(0)
        if not negative:
            var texture := (pristine_material as StandardMaterial3D).albedo_texture
            var pixels := texture.get_image()
            check(pixels and pixels.get_size()==Vector2i(1024,1024) and pixels.has_mipmaps(),
                "Shared V2 atlas has a full cached mip chain")
        var peer := material_peer(field,target,pristine_material)
        field.damage_structure(target,45,false)
        check(old.damage==JSON.stringify(damage(field,target)),"Damage updates identical saved/physical state")
        if part and not negative:
            check(part.get_active_material(0) is ShaderMaterial and part.get_active_material(0)!=pristine_material,
                "Damaged model obtains a unique shader override")
            if peer:
                check(peer.get_active_material(0)==pristine_material,"Undamaged peer retains original material")
        check(game.load_game(1),"Old save reloads on a fresh field")
        if game.battle_hosts.has(key):
            game.enter_battle(key)
            var recreated = game.battle_host.field
            if old.damage!=JSON.stringify(damage(recreated,target)):
                print("Saved damage before=",old.damage," after=",JSON.stringify(damage(recreated,target)))
            check(recreated!=field and old.damage==JSON.stringify(damage(recreated,target)),
                "Reload reconstructs identical damage and collision in fresh field")
            var recreated_part := croft(recreated.obstacles[target].node)
            check(recreated_part!=null and recreated_part.has_meta(SASH.META)==not negative,
                "Reload preserves opt-in/fallback solely from current visual setting")
        else:
            check(false,"Missing saved campaign host")
    else:
        check(false,"Run the baseline before enabled mode")
    print("Quick eligible total=",quick_pairs," California eligible=",campaign.eligible," failures=",int(failed))
    main.free()
    quit(int(failed))

func croft(body: StaticBody3D) -> MeshInstance3D:
    for child in body.get_children():
        if child is MeshInstance3D and child.get_meta("rural_dwelling_fit","")=="stone_croft":
            return child
    return null

func inspect_field(field,label: String) -> Dictionary:
    var gen = field.battlefield_generator
    var props := []
    var eligible := []
    var active := []
    var witness := -1
    for i in field.obstacles.size():
        var entry: Dictionary = field.obstacles[i]
        if not entry.has("garrison"):
            continue
        var body: StaticBody3D = entry.node
        var collider := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
        var dim := (collider.shape as BoxShape3D).size
        var source := croft(body)
        if body.name=="GeneratedBuilding_47":
            witness=i
            print(label," #47 origin=",body.global_position," yaws=",body.rotation.y," seed=",field.map_seed," size=",dim,
                " fit=",source!=null," recipe=",source.get_meta("rural_source_recipe","") if source else "",
                " visual=",body.get_meta("visual_architecture",""))
        if source and source.get_meta("rural_source_recipe","")==SASH.STYLE:
            var grade := SASH.within_grade(field.terrain_services,body.position,body.basis,dim)
            var chosen := SASH.chosen(field.map_seed,Vector2(body.position.x,body.position.z))
            if body.name=="GeneratedBuilding_47" and label=="California campaign":
                print("Lot #47 input: ",dim," grade=",grade," hash accepted=",chosen," source=",source.name)
            if grade and chosen and SASH.can_fit(dim):
                eligible.append(i)
            if source.has_meta(SASH.META):
                active.append(i)
        var marker_rows := []
        for marker: Marker3D in body.find_children("*","Marker3D",true,false):
            marker_rows.append([str(body.get_path_to(marker)),str(body.to_local(marker.global_position))])
        props.append([str(body.name),str(body.transform),str(dim),str(collider.transform),entry.radius,
            entry.garrison.capacity,str(entry.garrison.entrances),str(entry.garrison.openings),marker_rows,
            str(entry.cover),str(body.get_meta("visual_architecture",""))])
    check(active==(eligible if enabled and not negative else []),label+" changes only eligible footprint/name matches")
    var route = field.navigation.route(field.blue_spawn,field.red_spawn,"infantry")
    var terrain_samples := []
    for x in range(-36,37,12):
        for z in range(-36,37,12):
            var p := Vector3(x,0.,z)
            terrain_samples.append([field.terrain_height_at(p),str(gen.district.sample(p))])
    print(label," total=",props.size()," eligible=",eligible," active=",active)
    return {"signature":[props,str(gen.district.accepted),str(gen.district.roads),str(gen.rng.state),
        str(route),str(field.procedural_objectives),terrain_samples],"eligible":eligible,"witness":witness}

func damage(field,index: int) -> Array:
    var entry: Dictionary = field.obstacles[index]
    var boxes := []
    for shape: CollisionShape3D in entry.node.find_children("*","CollisionShape3D",false,false):
        var id: String = "original" if boxes.is_empty() else str(shape.name)
        boxes.append([id,str(shape.transform),str((shape.shape as BoxShape3D).size),shape.disabled])
    return [entry.garrison.integrity,entry.garrison.blocked,str(entry.get("quadrant",Vector2.ONE)),
        str(entry.get("pieces",{})),boxes,str(field.damage.snapshot(field))]

func material_peer(field,target: int, material: Material) -> MeshInstance3D:
    for i in field.obstacles.size():
        if i==target or not field.obstacles[i].has("garrison"):
            continue
        var candidate := croft(field.obstacles[i].node)
        if candidate and candidate.get_active_material(0)==material:
            return candidate
    # Same cached import must also remain immutable when a unique fit is alone in a map.
    var ghost := MeshInstance3D.new()
    ghost.mesh=(croft(field.obstacles[target].node)).mesh
    root.add_child(ghost)
    ghost.call_deferred("queue_free")
    return ghost
