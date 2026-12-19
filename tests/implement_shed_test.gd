extends SceneTree
## Live portable tactical + normally selected campaign A/B, with synthetic contact setup only.
const MAIN := preload("res://scenes/main.tscn")
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const SHED := preload("res://src/tactical/generation/implement_shed.gd")
const DAMAGE := preload("res://src/tactical/structure_damage.gd")
var failures := 0
var off := false
var exporting := false
var shared: Mesh
var atlas: Texture2D

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, msg: String) -> void:
    if not ok:
        failures += 1
        printerr(msg)

func fit() -> void:
    for sample in [
        [Vector3(7.50,4.60,5.70),true], [Vector3(7.49,4.60,5.70),false],
        [Vector3(7.51,4.61,5.71),true], [Vector3(7.50,4.60,5.69),false],
        [Vector3(13.00,7.20,10.50),true], [Vector3(12.99,7.19,10.49),true],
        [Vector3(13.01,7.20,10.50),false], [Vector3(13.0,7.21,10.5),false],
        [Vector3(13.0,7.20,10.51),false], [Vector3(8.99,6.0,10.0),false],
        [Vector3(9.0,6.0,10.0),true], [Vector3(9.01,6.0,10.0),true]]:
        var size: Vector3 = sample[0]
        check(SHED.eligible(size)==sample[1],"Eligibility/dimension boundary: "+str(size))
        var mesh := SHED.make(size)
        check((mesh!=null)==sample[1],"Source or eligibility fallback: "+str(size))
        if mesh:
            envelope(mesh,size)
            mesh.free()
    var trial := Vector3(10.,6.,8.)
    var samples := [Vector2(.12499,0),Vector2(.12501,0),Vector2(-.12499,0),Vector2(-.12501,0),
        Vector2(27.003,44.998),Vector2(28.999,-.2)]
    var flags := {}
    for p in samples:
        flags[p]=SHED.selected(999,p,trial)
    samples.reverse()
    for p in samples:
        check(flags[p]==SHED.selected(999,p,trial),"Hash does not depend on visit order")
    check(SHED.selected(999,samples.back(),trial)==SHED.selected(999,Vector2.ZERO,trial),
        "Just below quarter-metre rounding remains in same cell")
    check(SHED.selected(999,samples[4],trial)==SHED.selected(999,Vector2(.25,0),trial),
        "Just above quarter-metre rounding maps to the adjacent cell")

func envelope(mesh: MeshInstance3D,size: Vector3) -> void:
    var aabb := mesh.mesh.get_aabb()
    var size_world := aabb.size*mesh.scale
    check(absf(size_world.x-size.x)<.004 and absf(size_world.z-size.z)<.004 and
        absf(aabb.end.y*mesh.scale.y-size.y)<.004 and aabb.position.y*mesh.scale.y<-.3,
        "Exact footprint, grounded apron and collider roof datum: "+str(size))
    var roof_low := INF
    var data := mesh.mesh.surface_get_arrays(0)
    for vertex: Vector3 in data[Mesh.ARRAY_VERTEX]:
        if vertex.y>4.72 and absf(vertex.z)>4.06:
            roof_low=minf(roof_low,vertex.y)
    check(roof_low<INF and (aabb.end.y-roof_low)*mesh.scale.y<1.02,
        "Measured roof outer edge gap remains much less than the original gable")
    check(mesh.mesh.get_surface_count()==1 and data[Mesh.ARRAY_INDEX].size()/3<=3000 and
        data[Mesh.ARRAY_COLOR].size()>0,"One opaque vertex-coloured mesh and triangle budget")
    var tex := mesh.material_override.get_shader_parameter("shed_atlas") as Texture2D
    check(tex and tex.get_width()<=1024 and tex.get_height()<=1024,"One atlas at <=1K")
    if not shared:
        shared=mesh.mesh
        atlas=tex
    check(mesh.mesh==shared and tex==atlas,"Models share one immutable source mesh and atlas")

func matching_mesh(body: Node3D) -> MeshInstance3D:
    for part in body.get_children():
        if part is MeshInstance3D and part.is_visible_in_tree() and part.has_meta("authored_barn"):
            return part
    return null

func export_mesh(mesh: MeshInstance3D, label: String, field) -> void:
    var exporter := GLTFDocument.new()
    var doc := GLTFState.new()
    var replica := MeshInstance3D.new()
    replica.mesh=mesh.mesh
    replica.scale=mesh.scale
    var parcel := Node3D.new()
    parcel.name="MatchedCampaignLot"
    parcel.add_child(replica)
    var grid := SurfaceTool.new()
    grid.begin(Mesh.PRIMITIVE_TRIANGLES)
    for ix in range(-12,12):
        for iz in range(-13,13):
            for vertex in [Vector2(ix,iz),Vector2(ix+1,iz),Vector2(ix+1,iz+1),
                           Vector2(ix,iz),Vector2(ix+1,iz+1),Vector2(ix,iz+1)]:
                var p := Vector3(vertex.x*.53,0.,vertex.y*.52)
                var world := mesh.get_parent_node_3d().to_global(p)
                p.y=field.terrain_services.elevation_at(world)-mesh.global_position.y
                grid.add_vertex(p)
    grid.generate_normals()
    var grade := MeshInstance3D.new()
    grade.name="SampledParcelGrade"
    grade.mesh=grid.commit()
    var soil := StandardMaterial3D.new()
    soil.albedo_color=Color(.43,.35,.25)
    soil.roughness=.92
    soil.cull_mode=BaseMaterial3D.CULL_DISABLED
    grade.mesh.surface_set_material(0,soil)
    parcel.add_child(grade)
    check(exporter.append_from_scene(parcel,doc)==OK,"Export setup "+label)
    check(exporter.write_to_filesystem(doc,ProjectSettings.globalize_path("user://shed_"+label+".glb"))==OK,
        "Export "+label)
    parcel.free()

func signature(field, label: String) -> Dictionary:
    var gen = field.battlefield_generator
    var gen_state: int = gen.rng.state
    var rows := []
    var barns := 0
    var sheds := 0
    var selected: Array[Dictionary] = []
    var witness := Vector2(70.87257,102.1527)
    var target := {}
    var target_distance := INF
    for entry in gen.obstacles:
        if entry.kind!="building":
            continue
        var body: StaticBody3D = entry.node
        var collider := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
        var size := (collider.shape as BoxShape3D).size
        var hold = entry.garrison
        var cover: Dictionary = entry.cover
        rows.append([entry.position,entry.radius,size,collider.position,body.rotation,
            hold.capacity,hold.entrances,hold.openings,cover.position,cover.influence,cover.damage_factor,cover.facing])
        var vis := matching_mesh(body)
        if vis:
            barns += 1
            var pos := Vector2(body.position.x,body.position.z)
            var flag := vis.has_meta("implement_shed")
            var expected: bool = SHED.selected(gen.seed_value,pos,size)
            check(flag==(not off and expected),"Stable branch choice "+label+str(pos))
            if flag:
                sheds += 1
                selected.append(entry)
                envelope(vis,size)
                var weather := vis.material_override as ShaderMaterial
                check(is_equal_approx(float(weather.get_shader_parameter("wet")),gen.landscape.wet) and
                    is_equal_approx(float(weather.get_shader_parameter("snow")),gen.landscape.snow),
                    "Shed binds the field weather uniforms")
                # Buried footing should cross actual yard grade around the parcel.
                for corner in [Vector2(-1,-1),Vector2(1,-1),Vector2(-1,1),Vector2(1,1)]:
                    var ground := body.to_global(Vector3(.47*size.x*corner.x,0.,.47*size.z*corner.y))
                    var surface: float = field.terrain_services.elevation_at(ground)-body.global_position.y
                    check(surface>-.59*vis.scale.y-.03 and surface<.5*vis.scale.y+.03,
                        "Footing grade crossing at real "+label+" lot "+str(pos))
            if expected and pos.distance_squared_to(witness)<target_distance:
                target_distance=pos.distance_squared_to(witness)
                target=entry
    check(barns>=8 and (sheds==0 if off else (sheds>=3 and sheds<barns)),label+" both barn families / baseline")
    var snap: Dictionary = field.damage.snapshot(field)
    var nav = field.navigation.route(Vector3(-25,0,-25),Vector3(30,0,35),"infantry")
    if exporting and not target.is_empty() and label=="Campaign":
        export_mesh(matching_mesh(target.node),"campaign_off" if off else "campaign_on",field)
    var damages := {}
    if not target.is_empty():
        target.garrison.damage(47)
        DAMAGE.apply(target,null)
        var paint := matching_mesh(target.node).material_override as ShaderMaterial
        check(is_equal_approx(float(paint.get_shader_parameter("breach")),1.),"Selected style retains fracture")
        for neighbor in selected:
            if neighbor.node!=target.node:
                var other := matching_mesh(neighbor.node).material_override as ShaderMaterial
                var other_breach = other.get_shader_parameter("breach")
                check(other!=paint and (other_breach==null or is_zero_approx(float(other_breach))),
                    "Damage does not transfer across shared shed atlas/mesh")
        damages = field.damage.snapshot(field)
    print(label," biome=",gen.biome," seed=",gen.seed_value," lots=",rows.size()," barns=",barns,
        " sheds=",sheds," selected witness=",target.get("position")," size=",
        target.node.find_children("*","CollisionShape3D",false,false).front().shape.size if not target.is_empty() else "")
    return {"lots":rows,"seed":gen.seed_value,"rng":gen_state,"terrain":hash(field.terrain_services.surface_vertices),
        "objectives":field.procedural_objectives,"nav":nav,"save":snap,"damage":damages}

func run() -> void:
    var args := OS.get_cmdline_user_args()
    off = "--implement-sheds-off" in args
    exporting = "--shed-export" in args
    fit()
    var field := FIELD.instantiate()
    field.map_size="local"
    field.map_biome="temperate"
    field.map_seed=81214
    field.strategic_region_metadata=""
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    var sig := {"Quick":signature(field,"Quick")}
    field.free()
    var main := MAIN.instantiate()
    root.add_child(main)
    var gm: GameManager = main.get_node("GameManager")
    gm.save_system=SaveSystem.new("user://shed_harness")
    gm.set_process(false)
    gm.start_new_game("usa")
    await process_frame
    if gm.order_formation("formation_usa_line",Vector2(-121.49,38.58)) and gm.negotiate("gbr","war"):
        GameState.Forces.settle(gm.game_state.formations.formation_gbr_line,gm.formation_location("formation_usa_line"),
            gm.game_state.simulation_unix_time)
        if gm.intercept("formation_usa_line"):
            var actual = gm.battle_host.field
            actual.set_process(false)
            actual.set_physics_process(false)
            sig["Campaign"]=signature(actual,"Campaign")
    check(sig.has("Campaign"),"Actual campaign intercept opens")
    main.free()
    var path := "user://implement_shed_ab.json"
    var encoded := JSON.stringify(sig)
    if off:
        var f := FileAccess.open(path,FileAccess.WRITE)
        if f:
            f.store_string(encoded)
        else:
            check(false,"Writable A/B baseline")
    else:
        check(FileAccess.get_file_as_string(path)==encoded,
            "Quick and campaign preserve exact terrain, RNG, collider, markers, garrison, cover, nav, and damage/save")
    if not off:
        # Exercise private art after both portable fields warmed the shared source.
        var environment := OS.get_environment("FIELD_PORTABLE")
        OS.set_environment("FIELD_PORTABLE","0")
        var private := FIELD.instantiate()
        private.map_size="local"
        private.map_biome="temperate"
        private.map_seed=81214
        private.strategic_region_metadata=""
        root.add_child(private)
        var private_gen = private.battlefield_generator
        if private_gen.landscape.keep_private_shell_layout:
            var replacements := 0
            var existing := 0
            for entry in private_gen.obstacles:
                if entry.kind=="building":
                    var body: StaticBody3D = entry.node
                    if body.has_node("RegionalShell"):
                        existing += 1
                    var vis := matching_mesh(body)
                    if vis and vis.has_meta("implement_shed"):
                        replacements += 1
            check(existing>0 and replacements==0,"Warm mesh cannot leak into the existing private shell route")
            print("Private cache exclusion: ",existing," regional shells, ",replacements," sheds")
        else:
            print("Private art bundle absent: used portable and diagnostic-off routes")
        private.free()
        OS.set_environment("FIELD_PORTABLE",environment)
    print("Implement shed failures=",failures)
    quit(int(failures>0))
