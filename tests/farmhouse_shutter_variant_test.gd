extends SceneTree
const G := preload("res://src/tactical/generation/procedural_battlefield.gd")
const P := preload("res://src/tactical/generation/farmhouse_shutter_variant.gd")
const CA := {"adm0":"usa","latitude":38.5800018310547,"longitude":-121.48999786377,"region_id":"region_usa","territory_id":"region_usa_california","road":true,"name":"California"}
var fails:=0
func check(ok:bool, message:String):
    if not ok:
        fails+=1
        printerr(message)
func _initialize():
    run.call_deferred()
func run():
    var want:bool="--farmhouse-shutter-variant" in OS.get_cmdline_user_args() and OS.get_environment("FIELD_PORTABLE")=="1"
    var exists:=P.source_available()
    print("MODE want=",want," asset=",exists)
    for row in [["CA","sector","temperate",1735689600,CA,1],["Quick","local","temperate",81214,{},0],["Snow","local","snow",442217,{},-1],["Old","local","temperate",81214,{},-1]]:
        var w:=Node3D.new()
        root.add_child(w)
        var g:=G.new()
        if row[0]=="Old":
            g.restore_layout({"district_version":4,"legacy_layout":false},{})
        g.generate(w,row[1],row[2],row[3],"",row[4])
        var signature:Array=[g.rng.state]
        var samples:Array=[]
        var picked:=0
        var changed:=0
        var witness:=false
        for e:Dictionary in g.obstacles:
            if e.kind!="building":continue
            var b:StaticBody3D=e.node
            var v:=b.get_node_or_null("FarmhouseExterior") as MeshInstance3D
            var col:=b.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D
            signature.append([b.name,b.transform,col.transform,col.shape.size,e.radius,e.garrison.entrances,e.garrison.openings])
            if v==null:continue
            signature.append([v.transform,v.mesh.get_aabb(),v.mesh.get_surface_count(),v.mesh.surface_get_array_index_len(0),v.material_override.shader.resource_path])
            var hold:bool=row[0]=="CA" and b.name=="GeneratedBuilding_5"
            var selected:bool=row[0] not in ["Snow","Old"] and not hold and P.selected(row[3],b.position,g.terrain_services.region.name)
            var visible_change:bool=v.has_meta("farmhouse_shutter_variant")
            if selected:picked+=1
            if visible_change:
                changed+=1
                if samples.size()<2:samples.append(b.name)
                check(v.mesh==P.approved,"Sites must share one mesh")
            else:check(v.mesh==g.farmhouse_mesh,"Ungated or missing-art site changed mesh")
            check(visible_change==(selected and want and exists),"Unexpected changed site: "+str(b.name))
            if b.name=="GeneratedBuilding_"+str(row[5]):
                witness=selected
                print("WITNESS ",row[0]," ",b.name," pos ",b.position," region ",g.terrain_services.region.name," picked ",selected," changed ",visible_change)
        check(witness or row[0] in ["Snow","Old"],"Exact seeded selection changed")
        print("MATRIX ",row[0]," candidates=",picked," changes=",changed," signature=",str(signature).sha256_text()," samples=",samples)
        w.free()
        await process_frame
    var stock_scene:=load("res://assets/models/buildings/bld_farmhouse_plaster_v01.glb") as PackedScene
    var root_mesh:=stock_scene.instantiate()
    var stock:=root_mesh.get_node("Farmhouse") as MeshInstance3D
    var malformed:=PackedScene.new()
    stock.position.y+=.12
    malformed.pack(root_mesh)
    check(P.accept(malformed,stock.mesh)==null,"Shifted mesh should fail locked transform")
    check(P.accept(null,stock.mesh)==null,"Missing resource must fail closed")
    root_mesh.free()
    print("FAILURES ",fails)
    quit(int(fails>0))
