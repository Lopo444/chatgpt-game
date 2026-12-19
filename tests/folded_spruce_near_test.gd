extends SceneTree
const GEN := preload("res://src/tactical/generation/procedural_battlefield.gd")
const FOLD := preload("res://src/tactical/generation/folded_spruce_near.gd")
const STOCK := preload("res://assets/models/terrain/ter_spruce_mature_v01.glb")
const ABI := "user://folded_spruce_optin_signature.json"
const CA := {"adm0":"usa","latitude":38.5800018310547,"longitude":-121.48999786377,
    "name":"California","region_id":"region_usa","road":true,"territory_id":"region_usa_california"}
const CA_TREE := Vector3(66.39521,-.478844,129.2371)
var errors := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool,message: String) -> void:
    if not ok:
        errors += 1
        printerr(message)

func run() -> void:
    var args := OS.get_cmdline_user_args()
    var switch_on := FOLD.FLAG in args
    var performance := "--quality=performance" in args
    var portable := OS.get_environment("FIELD_PORTABLE")=="1"
    var missing := "--expect-folded-asset-missing" in args
    var compare := portable and not performance
    var configuration := [
        ["California sector","sector","temperate",1735689600,CA,"clear"],
        ["Quick temperate","local","temperate",442217,{},"clear"],
        ["Quick snow weather","small","temperate",81212,{},"snow"],
        ["Quick snow biome","small","snow",81217,{},"snow"],
        ["Quick forest biome","small","forest",64402,{},"clear"],
        ["Quick desert biome","small","desert",81215,{},"clear"]]
    var signatures := []
    var shared: Mesh
    var defaults := STOCK.instantiate()
    var plate := defaults.find_child("MatureSpruce",true,false) as MeshInstance3D
    var reference := plate.mesh
    var stock_alpha := FOLD._rgba(reference.surface_get_material(1).albedo_texture)
    defaults.free()
    check(stock_alpha!=null,"Bundled stock reference atlas decodes")
    for row: Array in configuration:
        var floor := Node3D.new()
        root.add_child(floor)
        var g := GEN.new()
        if row[0]=="California sector":
            g.crop_date=1735689600
        g.saved_weather={"state":row[5],"hour":11.8162593841553}
        var field := g.generate(floor,row[1],row[2],row[3],"",row[4])
        var stands := []
        var folded := 0
        var near_total := 0
        var far_total := 0
        var shadow_total := 0
        var ca_near := false
        for item in g.root.get_children():
            if not item is MultiMeshInstance3D:
                continue
            var node := item as MultiMeshInstance3D
            var name := String(node.name)
            if not(name.begins_with("ForestCanopies") or name.begins_with("ForestTrunks")
                    or name.begins_with("CrownShadows")):
                continue
            var batch := node.multimesh
            stands.append([name,batch.instance_count,str(node.custom_aabb),node.visibility_range_begin,
                node.visibility_range_end,node.cast_shadow])
            if name.begins_with("ForestCanopiesFar"):
                far_total+=batch.instance_count
            if name.begins_with("CrownShadows"):
                shadow_total+=batch.instance_count
            if not name.begins_with("ForestCanopiesNear"):
                check(not batch.mesh.has_meta(FOLD.META),"No folded asset in far, trunk or shadow batch")
                continue
            near_total+=batch.instance_count
            if row[0]=="California sector" and node.custom_aabb.has_point(CA_TREE):
                ca_near=true
                check(name=="ForestCanopiesNear_75_135" and batch.instance_count==21
                    and absf(node.visibility_range_end-(76.96 if performance else 131.72))<.05,
                    "Exact California close batch, count and legacy range")
            if batch.mesh.has_meta(FOLD.META):
                folded+=batch.instance_count
                if not shared:
                    shared=batch.mesh
                    check_asset(shared as ArrayMesh,reference as ArrayMesh,stock_alpha)
                check(shared==batch.mesh,"All folded instances/maps share one immutable prepared template")
        var should_show: bool = switch_on and not missing and portable and not performance \
            and row[2]=="temperate" and row[5]!="snow"
        check(folded==(near_total if should_show else 0),String(row[0])+" folded selection differs from pilot scope")
        if row[2]=="desert":
            check(near_total==0,"Desert legacy route remains outside the near spruce pilot")
        else:
            check(near_total>0 and near_total==far_total and near_total==shadow_total,
                String(row[0])+" near/far/shadow population preserved")
        var obstacle_data := []
        for item: Dictionary in field.obstacles:
            var entry: Array = [str(item.position),item.radius,item.kind,item.destroyed]
            if item.has("garrison"):
                var body: StaticBody3D = item.node
                var shape := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
                entry.append_array([str(body.transform),str(shape.transform),str(shape.shape.size),
                    str(item.garrison.entrances),str(item.garrison.openings),item.garrison.capacity])
            obstacle_data.append(entry)
        var tree_slots := []
        for p in g.tree_slots:
            var links: Array = g.tree_slots[p]
            var ids := []
            for link in links:
                ids.append(link[1])
            tree_slots.append([str(p),ids])
        if row[0]=="California sector":
            check(ca_near,"Exact review near batch present")
            var samples: Array = g.trunks.get(Vector2i(6,12),[])
            check(samples.any(func(p:Vector3):return Vector2(p.x,p.z).distance_to(Vector2(CA_TREE.x,CA_TREE.z))<.001),
                "Exact source-tracked California tree position")
        signatures.append([row[0],stands,obstacle_data,str(g.rng.state),str(g.trunks),tree_slots,
            str(g.district.accepted),str(g.district.roads),str(field.objective_positions)])
        print(row[0]," near=",near_total," folded=",folded," far=",far_total," shadow=",shadow_total)
        floor.free()
    if compare and not switch_on:
        var out := FileAccess.open(ABI,FileAccess.WRITE)
        check(out!=null,"Can record independent stock world signature")
        if out:
            out.store_string(JSON.stringify(signatures))
            out.close()
    elif compare:
        check(FileAccess.file_exists(ABI) and FileAccess.get_file_as_string(ABI)==JSON.stringify(signatures),
            "A/B exact terrain layout, roots, related variant ids, distances, cover obstacles, RNG/collider/ports")
    check(FOLD.attempted==(portable and switch_on and not performance),
        "Disabled / private / Performance paths do not attempt loading the scratch asset")
    print("Folded spruce cold preparation us=",FOLD.prepare_usec,
        " single atlas bytes including mips=",FOLD.atlas_payload_bytes," failures=",errors)
    quit(int(errors>0))

func check_asset(mesh: ArrayMesh,stock: ArrayMesh,stock_alpha: Image) -> void:
    var i := FOLD._needle(mesh)
    check(i>=0,"One authored cutout with stock scissor/triangle budget")
    if i<0:
        return
    var m := mesh.surface_get_material(i) as StandardMaterial3D
    var original := stock.surface_get_material(1) as StandardMaterial3D
    var new_data := mesh.surface_get_arrays(i)
    var stock_bark := stock.surface_get_arrays(0)
    var bark := mesh.surface_get_arrays(1-i)
    check(mesh.get_surface_count()==2 and mesh.surface_get_array_index_len(1-i)==248*3
        and mesh.surface_get_array_index_len(i)==672*3 and mesh.get_aabb().is_equal_approx(stock.get_aabb()),
        "Same two-surface, total triangles and AABB")
    check(bark[Mesh.ARRAY_VERTEX]==stock_bark[Mesh.ARRAY_VERTEX]
        and bark[Mesh.ARRAY_INDEX]==stock_bark[Mesh.ARRAY_INDEX]
        and bark[Mesh.ARRAY_TEX_UV]==stock_bark[Mesh.ARRAY_TEX_UV],"Exact stock bark positions, indices and UVs")
    check(new_data[Mesh.ARRAY_VERTEX]!=stock.surface_get_arrays(1)[Mesh.ARRAY_VERTEX],
        "Approved folded sprays differ without changing bark")
    var image := m.albedo_texture.get_image()
    check(image and image.get_size()==Vector2i(1024,1024) and image.has_mipmaps()
        and FOLD._same_alpha(stock_alpha,image) and m.albedo_texture!=original.albedo_texture
        and m.texture_filter==BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
        and m.cull_mode==BaseMaterial3D.CULL_DISABLED and m.roughness==original.roughness,
        "One shared mipmapped RGB atlas; original alpha, stock sampler, cull and roughness retained")
