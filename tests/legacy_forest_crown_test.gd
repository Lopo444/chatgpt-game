extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const OLD := preload("res://assets/models/terrain/ter_crown_v01.glb")
const NEW := "res://assets/models/terrain/ter_crown_opaque_v01.glb"
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, label: String) -> void:
    if not ok:
        failures += 1
        printerr(label)

# MultiMesh's null rendering backend does not retain individual instance
# transforms. Observe the actual script's CPU values before submission
# in an isolated script instance, without touching the production source.
func cpu_trace(row: Array, art_path: String) -> Array:
    var source := FileAccess.get_file_as_string("res://src/tactical/generation/procedural_battlefield.gd")
    source = source.replace("class_name ProceduralBattlefieldGenerator", "var test_crown_trace := []")
    source = source.replace("res://assets/models/terrain/ter_crown_v01.glb",art_path).replace(NEW,art_path)
    var far := "        index_tree(batch, i, t.origin)"
    var fallback := "        canopy_multimesh.set_instance_transform("
    if source.count(far)!=1 or source.count(fallback)!=1:
        check(false,"Expected the same two Crown generator CPU submission points")
        return []
    source = source.replace(far,
        "        test_crown_trace.append([label, begin, end, height, t, t.translated_local(Vector3.UP * height)])\n"+far)
    source = source.replace(fallback,
        "        test_crown_trace.append([\"legacy\", tree_transform, trunk_transform, canopy_transform])\n"+fallback)
    var test_script := GDScript.new()
    test_script.source_code = source
    if test_script.reload()!=OK:
        check(false,"Could not run isolated real CPU forest generation trace")
        return []
    var parent := Node3D.new()
    root.add_child(parent)
    var probe = test_script.new()
    probe.generate(parent,row[0],row[1],row[2],"")
    var results: Array = probe.test_crown_trace.duplicate(true)
    parent.free()
    return results

func digest(row: Array, source_mesh: Mesh) -> Dictionary:
    var field = FIELD.instantiate()
    field.map_size = row[0]
    field.map_biome = row[1]
    field.map_seed = row[2]
    field.strategic_region_metadata = ""
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    var gen = field.battlefield_generator
    var batches := {}
    var near := 0
    var far := 0
    var fallback := 0
    var shadows := 0
    var trunks := 0

    for node in gen.root.get_children():
        var batch := node as MultiMeshInstance3D
        if not batch:
            continue
        var label := str(batch.name)
        if not label.begins_with("ForestCanopies") and not label.begins_with("ForestTrunks") and not label.begins_with("CrownShadows"):
            continue

        var palette := ""
        if label.begins_with("ForestCanopiesNear"):
            near += batch.multimesh.instance_count
            check(batch.visibility_range_end>0 and batch.visibility_range_end<=144.0,"Close spruce LOD changed")
            check(batch.multimesh.mesh.get_surface_count()==2,"Mature spruce close mesh changed")
        elif label.begins_with("CrownShadows"):
            shadows += batch.multimesh.instance_count

            check(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"Shadow proxy cast changed")
        elif label.begins_with("ForestTrunks"):
            trunks += batch.multimesh.instance_count

            check(batch.multimesh.mesh is CylinderMesh,"Original trunk mesh changed")
        else:

            var fallback_path: bool = row[1]=="desert"
            if fallback_path:
                fallback += batch.multimesh.instance_count
                check(label=="ForestCanopies" and batch.visibility_range_begin==0.0,"Fallback batch usage changed")
            else:
                far += batch.multimesh.instance_count
                check(batch.visibility_range_begin>0.0 and batch.visibility_range_begin<=144.0
                    and is_equal_approx(batch.visibility_range_end,1200.),"Far visibility contract changed")
                check(batch.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"Far crown must not cast another shadow")
            check(batch.multimesh.mesh==source_mesh,"Production batch did not use the requested crown asset")
            var mat := batch.material_override as StandardMaterial3D
            var tint := Color(.35,.41,.17).lightened(.65) if fallback_path else (
                Color(.66,.72,.65) if row[1]=="snow" else Color(.55,.64,.48))
            check(mat and mat.vertex_color_use_as_albedo and mat.albedo_color.is_equal_approx(tint)
                and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not mat.albedo_texture,
                "Opaque instance palette/material compatibility changed")
            if mat:
                palette=str(mat.albedo_color)

        batches[label]=[str(batch.custom_aabb),batch.visibility_range_begin,batch.visibility_range_end,
            batch.visibility_range_begin_margin,batch.visibility_range_end_margin,int(batch.cast_shadow),palette,batch.multimesh.instance_count]
    if row[1]=="desert":
        check(fallback>0 and fallback==trunks and near==0 and far==0 and shadows==0,"Expected real portable fallback trees")
    else:
        check(near>0 and near==far and near==trunks and near==shadows and fallback==0,"Expected real mature/far paired batches")
    var sites := []
    for obstacle in gen.obstacles:
        if obstacle.get("kind")=="forest_cluster":
            sites.append([str(obstacle.position),obstacle.radius,str(obstacle.destroyed)])
    var slots := []
    for p in gen.tree_slots:
        slots.append([str(p),gen.tree_slots[p].size()])
    print("Forest ",row," near=",near," far=",far," fallback=",fallback," trunks=",trunks,
        " shadows=",shadows," existing terrain blockers=",sites.size())
    field.free()
    await process_frame
    return {"batches":batches,"sites":sites,"slots":slots}

func run() -> void:
    OS.set_environment("FIELD_PORTABLE","1")
    var fixture_mode := OS.get_environment("MERIDIAN_CROWN_TEST_LEGACY")=="1"
    var snapshots := OS.get_environment("MERIDIAN_CROWN_SNAPSHOT")
    var art := OLD if fixture_mode else load(NEW)
    var legacy := OLD.instantiate()
    var assembly = art.instantiate() if art else null
    var old_mesh := legacy.find_child("Crown",true,false) as MeshInstance3D
    var part := assembly.find_child("Crown",true,false) as MeshInstance3D if assembly else null
    if not old_mesh or not part:
        printerr("Missing old/new Crown scenes")
        quit(1)
        return
    var bounds := old_mesh.mesh.get_aabb()
    var aabb := part.mesh.get_aabb()
    check(part.transform.is_equal_approx(Transform3D.IDENTITY) and bounds.is_equal_approx(aabb),
        "Crown bounds or root transform differ from stock")
    var mesh := part.mesh
    var render_data := mesh.surface_get_arrays(0)
    var colors: PackedColorArray = render_data[Mesh.ARRAY_COLOR]
    var count := (render_data[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
    check(mesh.get_surface_count()==1 and count==(588 if fixture_mode else 542) and colors.size()==(render_data[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(),
        "Require exactly one surface, old budget, and per-vertex foliage colors")
    var m := mesh.surface_get_material(0) as StandardMaterial3D
    check(m and m.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not m.albedo_texture,
        "No transparent rendering or texture dependency should enter the Crown proxy")
    print("Crown ",count," triangles; old=",bounds," new=",aabb)
    assembly.free()
    legacy.free()
    var data := {}
    for row in [["large","forest",81213],["large","snow",81212],["large","desert",81212]]:
        data[row[1]] = await digest(row,mesh)
        if not fixture_mode:
            var a := cpu_trace(row,"res://assets/models/terrain/ter_crown_v01.glb")
            var b := cpu_trace(row,NEW)
            check(not a.is_empty() and a==b,"Exact pre-submission transforms changed for "+str(row))
            print("Equal old/new pre-submission transforms in ",row[1],": ",a.size())
    if not snapshots.is_empty():
        if fixture_mode:
            var file := FileAccess.open(snapshots,FileAccess.WRITE)
            check(file!=null,"Could not save legacy comparison")
            if file:
                file.store_string(JSON.stringify(data,"",true,true))
                file.close()
        else:
            var prior := FileAccess.get_file_as_string(snapshots)
            check(not prior.is_empty() and prior==JSON.stringify(data,"",true,true),
                "Seeded transform, LOD, palette, or blocker comparison differs from baseline")
    print("Legacy crown regression failures: ",failures)
    quit(int(failures>0))
