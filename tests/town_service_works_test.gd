extends "res://tests/rural_facade_integration_test.gd"

const FIT := preload("res://src/tactical/generation/town_service_works.gd")
const ENGAGEMENT := preload("res://src/military/engagement.gd")
var off := false

func run() -> void:
    off = "--town-works-off" in OS.get_cmdline_user_args()
    _fit_checks()
    var quick = FIELD.instantiate()
    quick.map_size="local"
    quick.map_seed=86277
    quick.map_biome="urban"
    quick.strategic_region_metadata="res://tests/urban_region.json"
    root.add_child(quick)
    quick.set_process(false)
    quick.set_physics_process(false)
    var a := _inspect(quick,"Quick urban")
    quick.free()

    var main := MAIN.instantiate()
    root.add_child(main)
    var game: GameManager = main.get_node("GameManager")
    game.save_system=SaveSystem.new("user://town_service_works_campaign")
    game.set_process(false)
    game.start_new_game("usa")
    await process_frame
    check(game.order_formation(FORMATION,SITE),"Accept genuine campaign formation route")
    check(game.negotiate("gbr","war"),"Enable normal campaign engagement fixture")
    # The current subdivision schema does not populate climate, so this test
    # supplies known urban metadata before opening the actual campaign host.
    var site := game.formation_location(FORMATION)
    check(not site.is_empty(),"Campaign location resolved from the real map")
    if site.is_empty():
        main.free()
        quit(1)
        return
    site["climate"]="urban"
    site["strategic_tags"]=["industrial"]
    for id in [FORMATION,OTHER]:
        GameState.Forces.settle(game.game_state.formations[id],site,game.game_state.simulation_unix_time)
    var key := ENGAGEMENT.begin(game.game_state,[FORMATION,OTHER],site)
    game._open_field(key)
    game.enter_battle(key)
    var battle = game.battle_host.field
    game.set_paused(true)
    battle.set_process(false)
    battle.set_physics_process(false)
    var b := _inspect(battle,"Campaign urban host")
    var frozen := JSON.stringify({"quick":a.layout,"campaign":b.layout})
    var marker_path := "user://town_service_works_abi.json"
    if b.targets.size()<2:
        check(false,"Actual campaign requires two fit-eligible works")
    elif off:
        var out := FileAccess.open(marker_path,FileAccess.WRITE)
        check(out!=null,"Can persist old pre-art layout and fixture indices")
        if out:
            out.store_string(JSON.stringify({"layout":frozen,"a":b.targets[0],"b":b.targets[1]}))
            out.close()
        battle.damage_structure(int(b.targets[0]),45,false)
        check(game.save_game(1),"Save actual old-look campaign, including one damaged workshop")
    else:
        var old = JSON.parse_string(FileAccess.get_file_as_string(marker_path))
        check(old is Dictionary and old.get("layout","")==frozen,
            "Visual-only substitution preserves all positions, collision, garrison, cover, terrain and objectives")
        if old is Dictionary and old.has("a") and old.has("b"):
            _check_pair(battle,int(old.a),int(old.b),false)
            battle.damage_structure(int(old.a),45,false)
            _check_pair(battle,int(old.a),int(old.b),true)
            check(game.load_game(1),"Old save opens with current art and no schema addition")
            if game.battle_hosts.has(key):
                game.enter_battle(key)
                var restored = game.battle_host.field
                check(restored!=battle,"Load constructs a fresh campaign field")
                _check_pair(restored,int(old.a),int(old.b),true)
                print("Old save restored two same-role workshops, one individually fractured. Expected targets: ",old.a,"/",old.b)
            else:
                check(false,"Campaign host from original battle restored")
    main.free()
    print("Shared immutable fit cache entries after both actual fields and reload: ",FIT.fits_by_parcel.size())
    check(FIT.fits_by_parcel.size()<=FIT.CACHE_LIMIT,"Bounded visual fit cache")
    print("Town works checks failures: ",int(failed))
    quit(int(failed))

func _inspect(field, label: String) -> Dictionary:
    var gen = field.battlefield_generator
    var works := {}
    for lot in gen.district.sites:
        if lot.size()>5 and lot[5]=="works":
            works[lot[0]]=true
    var signature := []
    var targets := []
    var accepted := 0
    var active := 0
    for i in field.obstacles.size():
        var entry: Dictionary = field.obstacles[i]
        if not entry.has("garrison"):
            continue
        var body: StaticBody3D = entry.node
        var collider := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
        var dim := (collider.shape as BoxShape3D).size
        var slots = entry.garrison
        var cover: Dictionary = entry.cover
        var site := Vector2(entry.position.x,entry.position.z)
        var expected: bool = works.has(site) and FIT.fits(dim)
        var original := []
        for marker in body.find_children("*","Marker3D",true,false):
            original.append([str(body.get_path_to(marker)),v(body.to_local(marker.global_position))])
        signature.append([v(entry.position),v(body.rotation),v(dim),v(collider.position),entry.radius,
            body.get_meta("architecture",""),slots.capacity,vector_list(slots.entrances),vector_list(slots.openings),
            v(cover.position),cover.influence,cover.damage_factor,v(cover.facing),original])
        if works.has(site):
            accepted+=1
        if expected:
            targets.append(i)
        var skin := body.get_node_or_null("TownServiceWorksVisual") as MeshInstance3D
        if skin:
            active+=1
            check(not off and expected and _inside(skin,dim),label+" fit art only on accepted explicit works")
            var count := 0
            for child in body.get_children():
                if child is MeshInstance3D and child.has_meta("town_service_works"):
                    count+=1
            check(count==1,label+" never duplicates a workshop")
        elif expected:
            check(off,label+" missing fit-eligible workshop")
    check(accepted>1 and targets.size()>1,label+" creates actual nonzero accepted works and two safe fixtures")
    check(active==(0 if off else targets.size()),label+" no incidental industrial/depot appearance change")
    print(label," buildings=",signature.size()," real works lots=",accepted," fit=",targets.size()," new visual count=",active)
    return {"targets":targets,"layout":{"positions":signature,"terrain":hash(field.terrain_services.surface_vertices),
        "objectives":vector_list(field.procedural_objectives)}}

func _inside(part: MeshInstance3D, size: Vector3) -> bool:
    var a := part.mesh.get_aabb()
    return part.mesh.get_surface_count()==1 and part.get_child_count()==0 and part.transform.is_equal_approx(Transform3D.IDENTITY) \
        and a.position.x>=-size.x*.5-.002 and a.end.x<=size.x*.5+.002 and a.position.z>=-size.z*.5-.002 \
        and a.end.z<=size.z*.5+.002 and a.end.y<=size.y+.002 and size.y-a.end.y<=.711 and a.position.y<0.

func _check_pair(field, a: int, b: int, damaged: bool) -> void:
    var aa: Dictionary = field.obstacles[a]
    var bb: Dictionary = field.obstacles[b]
    var first := aa.node.get_node_or_null("TownServiceWorksVisual") as MeshInstance3D
    var second := bb.node.get_node_or_null("TownServiceWorksVisual") as MeshInstance3D
    check(first and second and aa.garrison.entrances.size()>=2 and aa.garrison.openings.size()>=4,
        "Persistent actual works retain old central markers")
    for row in [aa,bb]:
        var count := 0
        for child in row.node.get_children():
            if child is MeshInstance3D and child.has_meta("town_service_works"):
                count+=1
        check(count==1,"Repeated generation and old-save reconstruction have exactly one workshop shell per lot")
    if not first or not second:
        return
    var shared := first.mesh.surface_get_material(0) as StandardMaterial3D
    var original := second.get_active_material(0) as StandardMaterial3D
    check(shared and original and shared==original and shared.albedo_texture==original.albedo_texture,
        "Actual workshops share one immutable atlas/material; peer is never damaged")
    check(aa.garrison.integrity==(55 if damaged else 100) and bb.garrison.integrity==100,
        "Per-site integrity and old save reconstruction are isolated")
    if damaged:
        var finish := first.get_active_material(0) as ShaderMaterial
        check(finish and shared and finish.get_shader_parameter("paint")==shared.albedo_texture
            and is_equal_approx(finish.get_shader_parameter("breach"),1.),
            "Existing facade shader still fractures the selected painted shell on reload only")
    else:
        check(first.get_active_material(0)==original,"Fresh scene starts with shared, undamaged art")

func _front(mesh: Mesh,x: float,y: float,side: float) -> float:
    var surface := mesh.surface_get_arrays(0)
    var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
    var ids: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
    var nearest := -INF
    for i in range(0,ids.size(),3):
        var hit = Geometry3D.ray_intersects_triangle(Vector3(x,y,9.*side),Vector3.FORWARD*side,
            points[ids[i]],points[ids[i+1]],points[ids[i+2]])
        if hit!=null:
            nearest=maxf(nearest,(hit as Vector3).z*side)
    return nearest

func _ray(mesh: Mesh, from: Vector3, direction: Vector3) -> float:
    var surface := mesh.surface_get_arrays(0)
    var points: PackedVector3Array = surface[Mesh.ARRAY_VERTEX]
    var ids: PackedInt32Array = surface[Mesh.ARRAY_INDEX]
    var nearest := INF
    for i in range(0,ids.size(),3):
        var hit = Geometry3D.ray_intersects_triangle(from,direction,
            points[ids[i]],points[ids[i+1]],points[ids[i+2]])
        if hit!=null:
            nearest=minf(nearest,from.distance_to(hit))
    return nearest

func _roof_shell(mesh: Mesh) -> void:
    var aabb := mesh.get_aabb()
    var lift := aabb.end.y-FIT.TEMPLATE_TOP
    var dz := (aabb.size.z-FIT.NOMINAL.y)*.5
    for source_y in [-3.7,-1.68,-.84,.43,.72,1.68,3.7]:
        var at_z := -FIT._fitted(source_y,dz,FIT.DEPTH_STRIP).x
        var base_y: float = 3.66+.111*(source_y+4.35) if source_y<.58 else 5.102-.098*(source_y-.58)
        var expected_wall := aabb.end.x-.08
        for s in [-1.0,1.0]:
            var edge := _ray(mesh,Vector3(9.*s,base_y+lift-.192,at_z),-Vector3.RIGHT*s)
            check(absf(9.-edge-expected_wall)<.007,"Sidewall joins under roof at extreme fitted aspect")
        for x_frac in [-.92,-.48,0.,.48,.92]:
            var roof := 8.-_ray(mesh,Vector3(aabb.end.x*x_frac,8.,at_z),Vector3.DOWN)
            check(is_finite(roof) and absf(roof-base_y-lift)<.10,"Continuous actual high/low roof coverage after fitting")



func _service_end_soffits(mesh: Mesh) -> void:
    var aabb := mesh.get_aabb()
    var lift := aabb.end.y-FIT.TEMPLATE_TOP
    for s in [-1.,1.]:
        var z: float = (aabb.end.z-.043)*s
        var source_y: float = -4.35*s
        var end_y: float = 3.66 if source_y<0. else 5.102-.098*(source_y-.58)
        for frac in [-.94,-.70,-.35,0.,.35,.70,.94]:
            var x: float = aabb.end.x*frac
            var ray_y := end_y+lift-.37
            var underside := ray_y+_ray(mesh,Vector3(x,ray_y,z),Vector3.UP)
            check(absf(underside-(end_y+lift-.127))<.020,
                "Opaque return hits from below before roof sheet at both service/front eaves")
            var wall := _front(mesh,x,end_y+lift-.112,s)
            check(wall>aabb.end.z-.13,"End facade overlaps its opaque eave return")

func _fit_checks() -> void:
    var common: StandardMaterial3D
    var reference: Mesh
    for size in [Vector3(9.16,5.16,7.64), Vector3(9.07,5.17,10.57), Vector3(10.91336,6.1759,8.457541),Vector3(11.04631,6.506021,10.16691),Vector3(12.96,6.53,10.51),Vector3(12.98,6.53,7.55)]:
        var visible := FIT.make(size)
        var twin := FIT.make(size)
        check(visible and twin and _inside(visible,size),"Fit and roof height safety envelope")
        if visible and twin:
            var mat := visible.mesh.surface_get_material(0) as StandardMaterial3D
            check(visible.mesh==twin.mesh,"Same fit bin shares immutable mesh")
            if reference:
                check(reference!=visible.mesh and common==mat,"Different fit bands share one material surface")
            reference=visible.mesh
            common=mat
            _roof_shell(visible.mesh)
            _service_end_soffits(visible.mesh)
            var images := mat.albedo_texture.get_image() if mat and mat.albedo_texture else null
            check(images and images.get_size()==Vector2i(1024,1024) and images.has_mipmaps(),
                "Existing one texture / mip chain is kept on all fit bands")
            for side in [-1.,1.]:
                var edge := visible.mesh.get_aabb().end.z
                var closed := _front(visible.mesh,.49,1.70,side)
                var lintel := _front(visible.mesh,.49,3.09,side)
                check(closed>edge-.38 and closed<edge-.21 and lintel>edge-.095,"Wide service shutter is closed and physically inset")
        if visible:visible.free()
        if twin:twin.free()
    check(not FIT.fits(Vector3(10.,7.1,9.)) and not FIT.fits(Vector3(8.2,5.6,8.)),
        "Too tall and too narrow lot retain their pre-existing art")
