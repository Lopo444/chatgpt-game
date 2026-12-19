extends SceneTree
const G := preload("res://src/tactical/generation/procedural_battlefield.gd")
const P := preload("res://src/tactical/generation/estate_tall_casement.gd")
const V := preload("res://src/tactical/generation/village_house.gd")
const CA := {"adm0":"usa","latitude":38.5800018310547,"longitude":-121.48999786377,"region_id":"region_usa","territory_id":"region_usa_california","road":true,"name":"California"}
var failures:=0
func _initialize():
    run.call_deferred()
func check(ok:bool,msg:String):
    if not ok:
        failures+=1
        printerr(msg)
func slot(p:Vector3)->String:
    var along:float
    var face:int
    if absf(p.z)>absf(p.x):
        face=0 if p.z>0. else 2
        along=p.x
    else:
        face=1 if p.x>0. else 3
        along=-p.z
    if p.y<.799 or p.y>2.908 or maxf(absf(p.x),absf(p.z))<3.798 or maxf(absf(p.x),absf(p.z))>4.131:
        return ""
    for center:float in [-2.43,0.,2.43]:
        if center==0. and face%2==0:
            continue
        if absf(along-center)<=.751:
            return str(face)+":"+str(center)
    return ""
func shell(mesh:Mesh,pilot:bool)->Array:
    var a:=mesh.surface_get_arrays(0)
    var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
    var u:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
    var c:PackedColorArray=a[Mesh.ARRAY_COLOR]
    var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
    var fixed:=PackedStringArray()
    var slots:Dictionary={}
    for i in range(0,ix.size(),3):
        var ids:Array[int]=[ix[i],ix[i+1],ix[i+2]]
        var a0:=ids[0]; var b0:=ids[1]; var c0:=ids[2]
        var center:Vector3=(p[a0]+p[b0]+p[c0])/3.
        var there:=slot(center)
        var paint:=c[a0].a
        var marked:bool=absf(paint-.163)<.004 or absf(paint-.225)<.005 if pilot else absf(paint-.15)<.006 or absf(paint-.21)<.006
        if marked and not there.is_empty():
            slots[there]=slots.get(there,0)+1
            continue
        var values:Array[String]=[]
        for j in ids:
            values.append("%s|%s|%s|%s" % [p[j],n[j],u[j],c[j]])
        var ordered:Array[String] = [values[0]+values[1]+values[2],values[1]+values[2]+values[0],values[2]+values[0]+values[1]]
        ordered.sort()
        fixed.append(ordered[0])
    fixed.sort()
    return [":".join(fixed).sha256_text(),slots]
func run():
    var args:=OS.get_cmdline_user_args()
    var active:bool="--estate-tall-casement" in args and "--quality=performance" not in args and OS.get_environment("FIELD_PORTABLE")=="1"
    var avail:=P.source_available()
    var original:=V.new().make(1,false,true,6,true,false)
    var candidate:=V.new().make(1,false,true,6,true,true)
    var stock_again:=V.new().make(1,false,true,6,true,false)
    var stock:=shell(original.mesh,false)
    var next:=shell(candidate.mesh,avail)
    check(original.mesh==stock_again.mesh and not stock_again.has_meta("estate_tall_casement"),"Mixed cache contaminated")
    check(candidate.has_meta("estate_tall_casement")==avail and (candidate.mesh!=original.mesh)==avail,"Asset fallback does not preserve shared stock")
    check(stock[0]==next[0],"Protected roof, sills, walls, & doors changed")
    check(stock[1].size()==10 and next[1].size()==10,"Missing stock/variant apertures")
    for k in stock[1]:
        check(stock[1][k]==72 and next[1].get(k,0)==72,"Window triangle budget/slot changed "+str(k))
    var piece:=P.part()
    if piece:
        var a:=piece.surface_get_arrays(0)
        var missing_color := ArrayMesh.new()
        a[Mesh.ARRAY_COLOR]=null
        missing_color.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        check(not P.valid_mesh(missing_color),"Same-size missing color import accepted")
        var clipped:=ArrayMesh.new()
        a=piece.surface_get_arrays(0)
        var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
        for i in vertices.size():vertices[i].z+=.05
        a[Mesh.ARRAY_VERTEX]=vertices
        clipped.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
        check(not P.valid_mesh(clipped),"Out-of-envelope import accepted")
    print("CACHE stock / candidate / stock ok=",original.mesh==stock_again.mesh," protected hash=",stock[0]," avail=",avail," 10 x 72=",stock[1])
    original.free();candidate.free();stock_again.free()
    for row in [["CA","sector","temperate",1735689600,CA,69],["Quick","local","temperate",442217,{},19],["v4","local","temperate",442217,{},-1],["snow","local","snow",442217,{},-1]]:
        var w:=Node3D.new()
        root.add_child(w)
        var g:=G.new()
        if row[0]=="v4":g.restore_layout({"district_version":4,"legacy_layout":false},{})
        g.generate(w,row[1],row[2],row[3],"",row[4])
        var sig:Array=[g.rng.state,g.objective_positions]
        var changed:=0
        var eligible:=0
        var witness:=false
        var chosen:Dictionary={}
        for e:Dictionary in g.obstacles:
            if e.kind!="building":continue
            var body:=e.node as StaticBody3D
            var col:=body.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D
            var site:=body.position
            sig.append([body.name,body.transform,col.transform,col.shape.size,e.radius,e.garrison.entrances,e.garrison.openings,
                g.terrain_services.route_weight(site,false),g.terrain_services.route_weight(site,true),g.terrain_services.elevation_at(site)])
            var m:=body.get_node_or_null("Masonry") as MeshInstance3D
            if not m:continue
            var mat:=m.material_override as ShaderMaterial
            var selected:bool=m.get_meta("rural_facade_id","")=="v1/estate_cottage" and row[0] in ["CA","Quick"]
            if selected:eligible+=1
            var mark:=m.has_meta("estate_tall_casement")
            check(mark==(selected and active and avail),"Out-of-scope window choice "+str(body.name))
            check(not mat or (mat.get_shader_parameter("estate_tall_casement")==true)==mark,"Mismatched material dispatch")
            if mark:changed+=1
            if mark:
                var key:=str(m.get_meta("rural_roof_id"))
                if not chosen.has(key):chosen[key]=m.mesh
                check(m.mesh==chosen[key],"Window geometry not shared")
            sig.append([m.mesh.get_aabb(),m.mesh.get_surface_count(),m.mesh.surface_get_array_index_len(0),m.get_meta("rural_facade_id",""),m.get_meta("rural_roof_id","")])
            if body.name=="GeneratedBuilding_"+str(row[5]):
                witness=selected
                print("WITNESS ",row[0]," ",body.name," variant=",mark," eligible=",selected)
        if row[5]>=0 and OS.get_environment("FIELD_PORTABLE")=="1":check(witness,"Actual modular case missing")
        var sha:=HashingContext.new()
        sha.start(HashingContext.HASH_SHA256)
        sha.update(g.district.raster.get_data())
        print("CASE ",row[0]," eligible=",eligible," changed=",changed," layout/ports/RNG=",str(sig).sha256_text()," raster=",sha.finish().hex_encode())
        w.free()
        await process_frame
    print("FAILURES ",failures)
    quit(int(failures>0))
