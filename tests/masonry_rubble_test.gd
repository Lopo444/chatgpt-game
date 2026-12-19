extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const OLD := preload("res://assets/models/buildings/bld_ruin_v02.glb")
const RUBBLE := preload("res://assets/models/buildings/bld_historic_rubble_v01.glb")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        printerr(note)

func run() -> void:
    var old := OLD.instantiate()
    var art := RUBBLE.instantiate()
    var old_mesh := old.find_child("Rubble",true,false) as MeshInstance3D
    var part := art.find_child("HistoricMasonryDebris",true,false) as MeshInstance3D
    if not old_mesh or not part:
        old.free()
        art.free()
        printerr("Missing legacy or authored visual rubble mesh")
        quit(1)
        return
    var box := part.mesh.get_aabb()
    var base := old_mesh.mesh.get_aabb()
    for axis in range(3):
        check(is_equal_approx(part.position[axis],0.0) and box.position[axis]>=base.position[axis]-.002
            and box.end[axis]<=base.end[axis]+.002,"Replacement exceeds original rubble extent, axis "+str(axis))
    check(absf(box.size.x-base.size.x)<.04 and absf(box.size.z-base.size.z)<.04
          and absf(box.end.y-base.end.y)<.015,"Replacement should retain the visual bounds closely")
    var geometry := part.mesh.surface_get_arrays(0)
    var tris := (geometry[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
    check(tris<=2850 and part.mesh.get_surface_count()==1 and part.transform.is_equal_approx(Transform3D.IDENTITY),
        "Rubble must preserve pivot and mesh budget")
    check(art.find_children("*","CollisionObject3D",true,false).is_empty(),"Cosmetic ruin must have no colliders")
    var surface := part.mesh.surface_get_material(0) as StandardMaterial3D
    if surface and surface.albedo_texture:
        var albedo := surface.albedo_texture.get_image()
        check(albedo and albedo.get_size()==Vector2i(1024,1024) and albedo.has_mipmaps(),"Missing atlas or actual mip chain")
    else:
        check(false,"Missing portable atlas material")
    print("Rubble triangles=",tris," old bounds=",base," new bounds=",box)
    var mesh := part.mesh
    art.free()
    old.free()
    OS.set_environment("FIELD_PORTABLE","1")
    var field = FIELD.instantiate()
    field.map_size = "large"
    field.map_biome = "temperate"
    field.map_seed = 81214
    field.strategic_region_metadata = ""
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    var candidate := -1
    for i in range(field.obstacles.size()):
        if field.obstacles[i].has("garrison"):
            candidate = i
            break
    check(candidate>=0,"Expected a seed-generated building")
    if candidate>=0:
        var item: Dictionary = field.obstacles[candidate]
        var source := item.node as Node3D
        var stage := source.get_parent()
        var box_shape := (source.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D).shape as BoxShape3D
        var visual_scale := Vector3(box_shape.size.x/8.,1.,box_shape.size.z/8.)
        var expected := Transform3D(source.global_basis.scaled(visual_scale),source.global_position)
        var prior_count: int = field.obstacles.size()
        field.notify_structure_destroyed(candidate,false)
        await process_frame
        var ruin := stage.get_node_or_null("Ruins") as Node3D
        check(ruin and ruin.global_transform.is_equal_approx(expected) and not source.visible,
            "Ruin must exactly reuse the selected shell origin, facing and scale")
        var ruin_mesh := ruin.find_child("HistoricMasonryDebris",true,false) as MeshInstance3D if ruin else null
        check(ruin_mesh and ruin_mesh.mesh==mesh,"Production handler did not instantiate the authored mesh")
        check(field.obstacles.size()==prior_count+1,"Existing separate low minor obstacle missing or duplicated")
        if field.obstacles.size()==prior_count+1:
            var low: Dictionary = field.obstacles.back()
            var collider := low.node.get_child(0) as CollisionShape3D
            var cylinder := collider.shape as CylinderShape3D if collider else null
            check(low.kind=="rubble" and cylinder and is_equal_approx(cylinder.radius,1.12) and is_equal_approx(cylinder.height,.69),
                "Separate low rubble collider contract changed")
        field.notify_structure_destroyed(candidate,false)
        check(field.obstacles.size()==prior_count+1,"Existing one-shot guard changed")
        var marks: Dictionary = field.damage.snapshot(field)
        var restored = FIELD.instantiate()
        restored.map_size = field.map_size
        restored.map_biome = field.map_biome
        restored.map_seed = field.map_seed
        restored.strategic_region_metadata = ""
        root.add_child(restored)
        restored.set_process(false)
        restored.set_physics_process(false)
        restored.damage.restore(restored,marks,true)
        await process_frame
        var reloaded_item: Dictionary = restored.obstacles[candidate]
        var reloaded_node := reloaded_item.node as Node3D
        var reloaded_visual := reloaded_node.get_parent().get_node_or_null("Ruins") as Node3D
        var reloaded_mesh := reloaded_visual.find_child("HistoricMasonryDebris",true,false) as MeshInstance3D if reloaded_visual else null
        check(reloaded_mesh and reloaded_mesh.mesh==mesh and reloaded_item.destroyed
              and restored.obstacles.size()==prior_count+1,
            "Saved visual ruins should reconstruct with one unchanged low pile")
        restored.free()
    field.free()
    print("Historic masonry rubble failures: ",failures)
    quit(int(failures>0))
