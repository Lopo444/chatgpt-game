extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const HOUSE := preload("res://src/tactical/generation/village_house.gd")
const DAMAGE := preload("res://src/tactical/structure_damage.gd")

var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, reason: String) -> void:
    if not ok:
        failures += 1
        printerr(reason)

func front_hit(mesh: Mesh, x: float, y: float) -> float:
    var first := -1.e9
    var arrays := mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    for i in range(0,indices.size(),3):
        var hit = Geometry3D.ray_intersects_triangle(Vector3(x,y,6),Vector3.FORWARD,
            vertices[indices[i]],vertices[indices[i+1]],vertices[indices[i+2]])
        if hit != null:
            first = maxf(first,(hit as Vector3).z)
    return first

func run() -> void:
    var plain := HOUSE.new().make(2,false)
    var authored := HOUSE.new().make(2,false,true)
    var other := HOUSE.new().make(2,false,true)
    check(authored.has_meta("authored_village_trim") and authored.mesh==other.mesh,
        "Authored one-surface village mesh should be cached")
    check(authored.mesh.get_surface_count()==1,"Do not increase per-house draw surfaces")
    var arrays := authored.mesh.surface_get_arrays(0)
    var count: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
    var old_count: int = (plain.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
    check(count <= 5500, "Authored house exceeds a 5500 triangle budget")
    var channels := {}
    for c: Color in arrays[Mesh.ARRAY_COLOR]:
        channels[roundi(c.a*100.)] = true
    check(channels.has(15) and channels.has(21), "Missing authored material and glass vertex tags")
    var door_before := front_hit(plain.mesh,.23,.97)
    var door_after := front_hit(authored.mesh,.23,.97)
    var window_before := front_hit(plain.mesh,2.69,1.74)
    var window_after := front_hit(authored.mesh,2.69,1.74)
    check(door_before>4.05 and door_after>3.72 and door_after<3.98,
        "Expected a true doorway recess, got "+str([door_before,door_after]))
    check(window_before>4.05 and window_after>3.72 and window_after<3.98,
        "Expected a true window recess, got "+str([window_before,window_after]))
    check(is_equal_approx(front_hit(authored.mesh,1.2,1.85),4.0), "Wall footprint changed")
    check(authored.mesh.get_aabb().size.x < 9.2 and authored.mesh.get_aabb().size.z < 10.0,
        "Trim protrudes beyond expected footprint")
    print("Village trim shared tris=",count," baseline=",old_count," door_z=",door_after," window_z=",window_after)
    plain.free()
    authored.free()
    other.free()
    for row in [["temperate",81214],["snow",442217]]:
        var field = FIELD.instantiate()
        field.map_size = "local"
        field.map_biome = row[0]
        field.map_seed = row[1]
        field.strategic_region_metadata = ""
        root.add_child(field)
        field.set_process(false)
        field.set_physics_process(false)
        var portals: Array = []
        var farm_count := 0
        for entry in field.battlefield_generator.obstacles:
            if entry.kind != "building":
                continue
            var body: StaticBody3D = entry.node
            for part in body.get_children():
                if part is not Node3D or not part.visible:
                    continue
                if part.has_meta("authored_farmhouse"):
                    farm_count += 1
                if part.has_meta("authored_village_trim"):
                    var colliders := body.find_children("*","CollisionShape3D",false,false)
                    check(colliders.size()==1,"Urban facade must not introduce collision")
                    if colliders.size()==1:
                        var collider := colliders[0] as CollisionShape3D
                        check(part.scale.is_equal_approx((collider.shape as BoxShape3D).size/Vector3(8,6.4,8)),
                            "Generated layout is not using unchanged reference dimensions")
                    check(entry.garrison.entrances.size()>=2 and entry.garrison.openings.size()>=4,
                        "Generated garrison sockets lost")
                    var paint := (part as MeshInstance3D).material_override as ShaderMaterial
                    check(paint!=null and paint.get_shader_parameter("trim_atlas_enabled"),"Trim branch not bound")
                    if paint:
                        var atlas:=paint.get_shader_parameter("trim_atlas") as Texture2D
                        check(atlas and atlas.get_width()==1024,"Expected one 1K atlas")
                    portals.append([entry,paint])
        check(not portals.is_empty() and farm_count>0,"Village facade and original authored farmhouse must coexist")
        if not portals.is_empty():
            var target: Dictionary = portals[0][0]
            target.garrison.damage(47)
            DAMAGE.apply(target,null)
            check(is_equal_approx(float(portals[0][1].get_shader_parameter("breach")),1.),
                "Authored trim did not participate in normal fracture")
            if portals.size()>1:
                var other_paint := portals[1][1] as ShaderMaterial
                check(other_paint!=portals[0][1] and other_paint.get_shader_parameter("breach") in [null,0.,0],
                    "Damage propagated to a neighboring facade")
        print("Generated ",row[0]," new trims=",portals.size()," original farmhouses=",farm_count)
        field.free()
        await process_frame
    print("Village trim test failures: ",failures)
    quit(int(failures>0))
