extends SceneTree
## Bridge visual safety: original authored placement, route and one flat collider.
const GEN := preload("res://src/tactical/generation/procedural_battlefield.gd")
const TERRAIN := preload("res://src/tactical/generation/terrain_services.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        printerr(note)

func y_of_deck(mesh: Mesh, x: float, z: float) -> float:
    var first := -INF
    var data := mesh.surface_get_arrays(0)
    var v: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = data[Mesh.ARRAY_INDEX]
    for i in range(0,indices.size(),3):
        var hit = Geometry3D.ray_intersects_triangle(Vector3(x,2,z), Vector3.DOWN,
            v[indices[i]],v[indices[i+1]],v[indices[i+2]])
        if hit != null:
            first = maxf(first,(hit as Vector3).y)
    return first

func run() -> void:
    var used := {}
    var common: Mesh
    for row in [["small",81210],["large",81212],["huge",32221]]:
        var world := Node3D.new()
        root.add_child(world)
        var generator := GEN.new()
        generator.coordinated = false
        generator.generate(world,row[0],"coastal",row[1],"")
        var terrain = generator.terrain_services
        var bridges: Array[Node] = []
        for item in generator.root.get_children():
            if item is StaticBody3D and item.has_node("BridgeDeck"):
                bridges.append(item)
        var expect: int = 2 if row[0]=="small" else (3 if row[0]=="large" else 4)
        check(bridges.size()==expect and terrain.bridge_features.size()==expect,
            "Seeded bridge count or registration changed "+str(row))
        for i in bridges.size():
            var body := bridges[i] as StaticBody3D
            var deck := body.get_node("BridgeDeck") as MeshInstance3D
            var feature: Dictionary = terrain.bridge_features[i]
            var collider_nodes := body.find_children("*","CollisionShape3D",false,false)
            check(collider_nodes.size()==1,"Bridge changed the number of collision shapes")
            var collider := collider_nodes[0] as CollisionShape3D
            var shape := collider.shape as BoxShape3D
            check(shape.size.is_equal_approx(Vector3(24,.70,7)) and collider.position==Vector3.ZERO,
                "Original deck collision dimensions or anchor changed")
            check(body.collision_layer==1 and body.position.is_equal_approx(feature.get("position",Vector3.INF))
                and is_equal_approx(body.rotation.y,feature.get("rotation",INF)) and feature.get("size",Vector2.ZERO)==Vector2(24,7),
                "Original body alignment or route bounds changed")
            check(is_equal_approx(body.position.y,terrain.elevation_at(body.position)+.35),
                "Existing terrain elevation relationship changed")
            check(deck.has_meta("authored_rural_bridge") and deck.mesh.get_surface_count()==1,
                "Expected one shared authored material surface")
            if common == null:
                common = deck.mesh
            else:
                check(common==deck.mesh,"Generated crossings must share the authored resource")
            check(is_equal_approx(terrain.route_weight(body.position,true),1.1)
                and is_equal_approx(terrain.movement_multiplier(body.position,"vehicle"),.82)
                and terrain.rain_surface(body.position)==TERRAIN.RainSurface.HARD
                and not terrain.blocks_movement(body.position),
                "Legacy bridge movement and weather classifications changed")
            check(terrain.blocks_movement(body.to_global(Vector3(0,0,5))),
                "Water immediately beside the bridge should still block the old route")
            used[roundi(body.rotation.y*10.0)] = true
        print("Rural bridge ",row," count=",bridges.size())
        world.free()
        await process_frame
    check(used.size()==2,"Expected both legacy orientations")
    if common:
        var bounds := common.get_aabb()
        var data := common.surface_get_arrays(0)
        var tris := (data[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
        check(tris<=1850,"Single-span bridge exceeded art budget")
        check(is_equal_approx(bounds.size.x,24.) and is_equal_approx(bounds.size.z,7.),
            "Authoring changed the playable crossing envelope")
        check(bounds.end.y<=.55 and bounds.position.y<-.9,
            "Bridge requires low curbs and visual-only supports")
        for x in [-11.99,-7.71,-2.11,2.17,7.05,11.99]:
            for z in [-3.10,-1.5,0.,1.5,3.10]:
                check(absf(y_of_deck(common,x,z)-.35)<=.001,
                    "Wearing surface moved or ended before bridge approach")
        var mat := common.surface_get_material(0) as StandardMaterial3D
        check(mat and mat.albedo_texture and mat.albedo_texture.get_width()==1024,
            "Expected one 1K atlas for all bridge surfaces")
        print("Rural bridge mesh triangles=",tris," bounds=",bounds)
    print("Rural bridge test failures: ",failures)
    quit(int(failures>0))
