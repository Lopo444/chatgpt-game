extends SceneTree

const MAP := preload("res://scenes/tactical/rts_demo.tscn")
const SOURCE := preload("res://assets/models/terrain/ter_spruce_mature_v01.glb")

var failures: Array[String] = []

func _initialize() -> void:
    smoke.call_deferred()

func check(ok: bool, note: String) -> void:
    if not ok:
        failures.append(note)
        printerr(note)

func smoke() -> void:
    var asset := SOURCE.instantiate()
    var tree := asset.find_child("MatureSpruce", true, false) as MeshInstance3D
    check(tree != null, "Missing mature spruce mesh")
    var mesh: Mesh = tree.mesh
    check(mesh.get_surface_count() == 2, "Expected bark and needles only")
    var tris := 0
    var has_cutout := false
    for idx in range(mesh.get_surface_count()):
        var arrays := mesh.surface_get_arrays(idx)
        tris += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
        var material := mesh.surface_get_material(idx) as StandardMaterial3D
        check(material.albedo_texture != null, "Missing material atlas")
        if material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
            has_cutout = true
            check(material.albedo_texture.get_width() == 1024, "Unexpected needle atlas size")
    check(tris<=950 and has_cutout, "Budget or masked material regression")
    asset.free()
    for row in [["small","temperate",81210], ["huge","forest",81213],
            ["large","snow",81212], ["small","desert",81215]]:
        var field = MAP.instantiate()
        field.map_size = row[0]
        field.map_biome = row[1]
        field.map_seed = row[2]
        field.strategic_region_metadata = ""
        root.add_child(field)
        field.set_physics_process(false)
        var g = field.battlefield_generator
        var near := 0
        var far := 0
        var shadow := 0
        for prop in g.root.get_children():
            if prop is not MultiMeshInstance3D:
                continue
            var batch := prop as MultiMeshInstance3D
            if batch.multimesh.mesh.get_surface_count()==2 and batch.visibility_range_begin==0 and batch.visibility_range_end<200.0 and String(batch.name).contains("ForestCanopies"):
                var aabb: AABB = batch.custom_aabb
                check(aabb.has_volume(), "Near forest batch does not cover roots")
                near += batch.multimesh.instance_count
            if String(batch.name).contains("ForestCanopies") and batch.visibility_range_begin>0:
                far += batch.multimesh.instance_count
            if String(batch.name).contains("CrownShadows"):
                shadow += batch.multimesh.instance_count
        if row[1]=="desert":
            check(near==0, "Mature spruce leaked into desert")
        else:
            check(near>0 and far==near and shadow==near, "Tree batch LOD or shadow count mismatch "+str(row)+" "+str([near,far,shadow]))
            for p: Vector2 in g.tree_slots:
                var variants: Array = g.tree_slots[p]
                check(variants.size()==4, "Tree damage indexing does not own all variants")
        print("Spruce generated ",row," near=",near," far=",far," shadow=",shadow," tris=",tris)
        field.free()
        await process_frame
    print("Spruce checks failures: ",failures.size())
    quit(0 if failures.is_empty() else 1)
