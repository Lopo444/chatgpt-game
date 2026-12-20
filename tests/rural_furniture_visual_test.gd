extends SceneTree
const ROOMS := preload("res://src/tactical/generation/rural_room_layout.gd")
const SIG := preload("res://tests/mesh_triangle_signature.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, description: String) -> void:
    if not ok:
        failures += 1
        printerr(description)

func run() -> void:
    var seen := {}
    for i in 256:
        var plan := ROOMS.furnish(Vector2(7.4,6.46),1735689600,Vector2(13.+i*5.,146.4-i*2.))
        if seen.has(plan.variant):
            continue
        seen[plan.variant]=true
        var standard := ROOMS.mesh_for(plan)
        var furniture := ROOMS.furniture_mesh_for(plan)
        expect(standard!=null and furniture!=null and furniture.get_surface_count()==1,
            "A single mesh for each existing furniture recipe")
        if not standard or not furniture:
            continue
        var room_triangles := SIG.triangle_keys(standard)
        var furniture_triangles := SIG.triangle_keys(furniture)
        var available := {}
        for key in room_triangles:
            available[key] = available.get(key,0)+1
        var same := true
        for key in furniture_triangles:
            if available.get(key,0)<=0:
                same = false
                break
            available[key] -= 1
        expect(same and furniture_triangles.size()<room_triangles.size(),
            "Every furniture triangle matches the full cutaway, preserving normals, colors and dimensions")
        expect(absf(furniture.get_aabb().position.y-.09)<.0001 and absf(standard.get_aabb().position.y)<.0001,
            "The detachable art retains the .09 floor-base offset without adding another visual floor")
        if seen.size()==3:
            break
    expect(seen.size()==3 and ROOMS.furniture_mesh_for({})==null,
        "All three recipes can emit a detached furnishing mesh; empty plan refuses")
    print("Detached room furnishing visual failures=",failures)
    quit(int(failures>0))
