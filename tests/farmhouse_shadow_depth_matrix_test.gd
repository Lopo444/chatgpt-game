extends SceneTree
const GEN := preload("res://src/tactical/generation/procedural_battlefield.gd")
const FIX := preload("res://src/tactical/generation/farmhouse_shadow_depth.gd")
const DAMAGE := preload("res://src/tactical/structure_damage.gd")
const CA := {"adm0":"usa","latitude":38.5800018310547,"longitude":-121.48999786377,"region_id":"region_usa","territory_id":"region_usa_california","road":true,"name":"California"}
var failures:=0
func _initialize():
    run.call_deferred()
func check(ok:bool,label:String):
    if not ok:
        failures += 1
        printerr(label)
func run():
    var want := "--farmhouse-shadow-depth" in OS.get_cmdline_user_args() and "--quality=performance" not in OS.get_cmdline_user_args() and OS.get_environment("FIELD_PORTABLE")=="1"
    for state: String in ["clear","overcast","rain","grazing"]:
        var w:=Node3D.new()
        root.add_child(w)
        var g:=GEN.new()
        g.saved_weather={"state":"clear" if state=="grazing" else state,"hour":7.0 if state=="grazing" else 11.8162593841553}
        var info:=g.generate(w,"sector","temperate",1735689600,"",CA)
        print("method=",RenderingServer.get_current_rendering_method()," sun=",is_instance_valid(g.farmhouse_shadow_sun)," quality=",g.landscape.preset," climate=",g.biome," optional=",g.landscape.optional_art)
        var jobs:=0
        var found:=false
        var list:Array=[]
        for ob:Dictionary in g.obstacles:
            if ob.kind!="building":continue
            var b:Node3D=ob.node
            var facade:=b.get_node_or_null("FarmhouseExterior") as MeshInstance3D
            list.append([b.name,b.transform,ob.radius,ob.garrison.entrances,ob.garrison.openings])
            if not facade:continue
            var proxy:=facade.get_node_or_null(NodePath(FIX.NAME)) as MeshInstance3D
            check(facade.get_child_count()==0,"Proxy must stay out of normal facade child listing")
            if proxy:
                jobs+=1
                check(b.name=="GeneratedBuilding_5","Unexpected caster")
                check(facade.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and proxy.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"Two shadows or none")
                check(proxy.mesh==facade.mesh and proxy.material_override==facade.material_override and proxy.global_basis.is_equal_approx(facade.global_basis),"Changed art or materials")
                var diff:=proxy.global_position-facade.global_position
                check(diff.is_equal_approx(-g.farmhouse_shadow_sun.global_basis.z.normalized()*FIX.DEPTH) or diff.distance_to(-g.farmhouse_shadow_sun.global_basis.z.normalized()*FIX.DEPTH)<.00001,"Bad emission shift")
                print("LIVE ",state," ",b.name," shift=",diff," proxy=",proxy.get_path())
                b.hide()
                check(not proxy.is_visible_in_tree(),"Proxy should hide on full destruction")
                b.show()
            elif b.name=="GeneratedBuilding_5":
                check(facade.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"Stock caster altered")
            if b.name=="GeneratedBuilding_5":
                found=true
                var box:=b.find_children("*","CollisionShape3D",false,false)[0] as CollisionShape3D
                check(box!=null and not box.disabled,"Collider failed")
                list.append([facade.transform,facade.mesh.get_aabb(),box.transform,box.shape.size])
                ob.garrison.damage(15)
                DAMAGE.apply(ob,null)
                check(facade.get_node_or_null(NodePath(FIX.NAME))==null and facade.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"Pre-breach saved damage must restore original caster")
                check(is_equal_approx(facade.material_override.get_shader_parameter("damage"),.15),"Saved damage repaint changed")
        if OS.get_environment("FIELD_PORTABLE")=="1":
            check(found,"Exact farmhouse missing")
        check(jobs==(1 if want and state in ["clear","overcast"] else 0),"Wrong capture scope")
        print("SHADOW ",state," proxies=",jobs," signature=",str(list).sha256_text())
        w.free()
        await process_frame
    print("SHADOW failures=",failures)
    quit(int(failures>0))
