extends SceneTree
## Headless geometry and cache contract; no renderer, scene changes or imports required.
const KIT := preload("res://src/tactical/generation/village_house.gd")
const CATALOG := preload("res://src/tactical/generation/rural_facade_catalog.gd")
const MASONRY := preload("res://src/tactical/generation/masonry.gdshader")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(valid: bool, note: String) -> void:
    if not valid:
        failures += 1
        printerr(note)

func face_depth(mesh: Mesh, x: float, y: float, yaw := 0.) -> float:
    var data := mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
    var basis := Basis(Vector3.UP,yaw)
    var origin := basis*Vector3(x,y,8.)
    var direction := basis*Vector3.FORWARD
    var nearest := -INF
    for i in range(0,indices.size(),3):
        var hit = Geometry3D.ray_intersects_triangle(origin,direction,vertices[indices[i]],
            vertices[indices[i+1]],vertices[indices[i+2]])
        if hit != null:
            nearest = maxf(nearest,(basis.inverse()*Vector3(hit)).z)
    return nearest

func verify_window(mesh: Mesh, recipe: int, side: bool) -> void:
    var profile := CATALOG.profile(recipe,false,side)
    var info := CATALOG.aperture(profile,false)
    var x := -2.43
    var y := info.get_center().y-.12
    var yaw := PI*.5 if side else 0.
    var recessed := face_depth(mesh,x+info.size.x*.267,y,yaw)
    var beside := face_depth(mesh,x+info.end.x+.14,y,yaw)
    check(recessed>3.78 and recessed<3.95,"%s window reveal at %.3f" % [CATALOG.identifier(recipe),recessed])
    check(is_equal_approx(beside,4.),"%s window has masonry beside aperture" % CATALOG.identifier(recipe))
    check(is_equal_approx(face_depth(mesh,x,info.end.y+.26,yaw),4.),
        "%s window has masonry above aperture" % CATALOG.identifier(recipe))
    var center := info.get_center().y
    if profile==CATALOG.WINDOW_NARROW:
        check(face_depth(mesh,x,center+.15,yaw)>face_depth(mesh,x,center-.23,yaw)+.048,
            "Narrow window has one actual raised sash rail")
    elif profile==CATALOG.WINDOW_TALL:
        check(face_depth(mesh,x,center-.29,yaw)>face_depth(mesh,x+info.size.x*.25,center-.29,yaw)+.048 and
            face_depth(mesh,x+info.size.x*.25,center+.44,yaw)>face_depth(mesh,x+info.size.x*.25,center+.66,yaw)+.048,
            "Tall window has a lower mullion and a separate raised transom")
    else:
        var clear_center := face_depth(mesh,x,center,yaw)
        for direction in [-1,1]:
            check(face_depth(mesh,x+direction*info.size.x*.157,center,yaw)>clear_center+.048,
                "Wide casement has two actual muntins and three lights")

func landing_cheek(mesh: Mesh, z: float, side: float) -> Vector3:
    var arrays := mesh.surface_get_arrays(0)
    var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    var eye := Vector3(1.49,1.70,z)
    var direction := eye.direction_to(Vector3(side,.025,z))
    var nearest := Vector3.INF
    for i in range(0,indices.size(),3):
        var hit = Geometry3D.ray_intersects_triangle(eye,direction,verts[indices[i]],verts[indices[i+1]],verts[indices[i+2]])
        if hit != null and eye.distance_squared_to(hit)<eye.distance_squared_to(nearest):
            nearest = hit
    return nearest


func run() -> void:
    var legacy := KIT.new().make(2,false,true)
    var explicit := KIT.new().make(2,false,true,-1)
    check(legacy.mesh==explicit.mesh and not legacy.has_meta("rural_facade_id"),"Unset recipe keeps original art path")
    var major := legacy.mesh.get_aabb()
    legacy.free()
    explicit.free()

    var seen := {}
    var picked := {}
    var signatures := {}
    var windows := {}
    var doors := {}
    var largest := 0
    for i in 128:
        var p := Vector2(i*7-482,i*i%99-48)
        var chosen := CATALOG.choose(81214,p)
        check(chosen==CATALOG.choose(81214,p+Vector2(.021,-.031)),"Quarter-metre seed cell stable")
        check(chosen==CATALOG.choose(81214,p),"Same seed and lot")
        picked[chosen] = true
    for id in range(CATALOG.RECIPES.size()):
        var home := KIT.new().make(id%4,false,true,id)
        var reloaded := KIT.new().make((id+1)%4,false,true,id)
        var mesh := home.mesh
        var bounds := home.get_aabb()
        var tag := CATALOG.identifier(id)
        check(home.get_meta("rural_facade_id","")==tag and not seen.has(tag),"Unique stable recipe metadata")
        check(mesh==reloaded.mesh,"One cache entry even when older color index differs")
        seen[tag] = true
        check(mesh.get_surface_count()==1 and home.get_child_count()==0,"Facade stays a single render surface")
        check(is_equal_approx(bounds.position.x,major.position.x) and
            is_equal_approx(bounds.end.x,major.end.x) and
            is_equal_approx(bounds.end.y,major.end.y) and
            is_equal_approx(bounds.position.y,major.position.y) and
            bounds.position.z>=major.position.z-.001 and bounds.end.z<=major.end.z+.001,"Shell footprint envelope unchanged")
        var data := mesh.surface_get_arrays(0)
        var idx: PackedInt32Array = data[Mesh.ARRAY_INDEX]
        var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
        var tris := floori(idx.size()/3.)
        largest = maxi(largest,tris)
        check(tris<=5500,"Triangle budget %s = %s" % [tag,tris])
        signatures[hash(verts)] = true # position data only; material colors cannot pass this check
        verify_window(mesh,id,false)
        verify_window(mesh,id,true)
        var door := CATALOG.profile(id,true,false)
        var cut := CATALOG.aperture(door,true)
        check(is_zero_approx(cut.get_center().x),"Centered gameplay door unchanged")
        var depth := face_depth(mesh,0.,1.19)
        check(depth>3.69 and depth<4.16,"%s centered door is present and bounded at %.3f" % [tag,depth])
        check(face_depth(mesh,cut.end.x+.38,1.19)>3.98,"%s door doesn't consume neighbor masonry" % tag)
        if door==CATALOG.DOOR_TRANSOM:
            for z in [4.15,4.43]:
                var apron_hit := landing_cheek(mesh,z,.845)
                check(apron_hit.is_finite() and absf(apron_hit.x-.845)<.012 and absf(apron_hit.y-.025)<.02,
                    "Modular transom treads have a continuous grounded apron: "+tag)
        else:
            var cheek := (cut.size.x+.15)*.5
            var sill_hit := landing_cheek(mesh,4.17,cheek)
            check(sill_hit.is_finite() and absf(sill_hit.x-cheek)<.012 and absf(sill_hit.y-.025)<.02,
                "Modular procedural sill meets its visual foundation: "+tag)
        doors[door] = true
        windows[CATALOG.profile(id,false,false)] = true
        windows[CATALOG.profile(id,false,true)] = true
        var paint := ShaderMaterial.new()
        paint.shader = MASONRY
        home.material_override = paint
        KIT.bind_trim(home)
        check(paint.get_shader_parameter("trim_atlas_enabled")==true and paint.get_shader_parameter("trim_atlas") is Texture2D,
            "Existing trim shader binding is preserved")
        home.free()
        reloaded.free()
    var fallback := KIT.new().make(2,false,true,-1)
    check(not fallback.has_meta("rural_facade_id") and fallback.get_aabb()==major,"Original visual still intact after all recipes")
    fallback.free()
    check(picked.size()==CATALOG.RECIPES.size(),"Seed coverage includes all named elevations")
    check(signatures.size()==seen.size(),"Named elevations differ in geometry, not just tint")
    check(windows.size()==3 and doors.size()==3,"Three different window and door profiles")
    print("Rural facade: %s recipes, %s window types, %s door types, maximum %s triangles; %s failures" %
        [seen.size(),windows.size(),doors.size(),largest,failures])
    quit(int(failures>0))
