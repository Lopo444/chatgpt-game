extends SceneTree
## Regression: a runtime edit crossing an exact tile seam must rebuild both
## adjacent tiles without mutating a third tile that used the same template.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")

func _initialize() -> void:
    run.call_deferred()

func signature(pair: Array) -> PackedByteArray:
    return var_to_bytes([pair[0].mesh.surface_get_arrays(0),pair[1].shape.get_faces(),pair[0].cast_shadow])

func run() -> void:
    var field = FIELD.instantiate()
    field.map_seed = 81210
    field.map_biome = "temperate"
    field.map_size = "local"
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    var t: TacticalTerrainServices = field.terrain_services
    var relief = t.relief
    var a := Vector2i(12,12)
    var b := Vector2i(24,12)
    var control := Vector2i(36,12)
    var witness := signature(relief.parts[control])
    var old_a := signature(relief.parts[a])
    var old_b := signature(relief.parts[b])
    var center: Vector2 = Vector2(24,18.5)*relief.pitch-Vector2.ONE*t.half_extent
    var p := Vector3(center.x,0.,center.y)
    var original := t.surface_height(p)
    relief.apply([{"p":[p.x,original,p.z],"scale":1.,"material":"soil","angle":0.,"phase":0.}])
    await physics_frame
    await physics_frame
    var hit: Dictionary = field.get_world_3d().direct_space_state.intersect_ray(
        PhysicsRayQueryParameters3D.create(p+Vector3.UP*40.,p-Vector3.UP*40.,1))
    var ok := signature(relief.parts[control]) == witness
    ok = ok and signature(relief.parts[a]) != old_a and signature(relief.parts[b]) != old_b
    ok = ok and original-t.surface_height(p)>.7 and not hit.is_empty()
    if not hit.is_empty():
        ok = ok and absf(hit.position.y-t.surface_height(p))<.03
    var edits: int = relief.samples.size()
    field.free()
    if ok:
        print("BEDROCK seam rebuild and untouched template sibling passed")
    else:
        printerr("BEDROCK seam rebuild failed: ",hit," edits=",edits)
    quit(0 if ok else 1)
