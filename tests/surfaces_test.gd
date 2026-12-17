extends SceneTree
const S = preload("res://src/tactical/generation/surface_library.gd")
var failed := false

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        failed = true
        printerr(message)

func run() -> void:
    var detailed := OS.get_environment("FIELD_PORTABLE")!="1" and FileAccess.file_exists(S.ROOT+"inventory.json")
    check(S.texture("missing.png")==null,"Missing surface")
    check((S.texture("blood.png")!=null)==detailed,"Mode mismatch")
    if detailed:
        var inventory = JSON.parse_string(FileAccess.get_file_as_string(S.ROOT+"inventory.json"))
        check(inventory.size()==30,"Incomplete library")
        for key in inventory:
            if key not in ["blood","overcast_soil_puresky"]:
                check(S.texture(key+"_color.jpg")!=null and S.texture(key+"_data.png")!=null,key)
        check(S.texture("sky.hdr")!=null,"Sky")
        var count := 0
        for file in DirAccess.get_files_at("res://assets/local_detail"):
            if file.ends_with(".glb"):
                count+=1
                check(load("res://assets/local_detail/"+file) is PackedScene,file)
        check(count==19,"Model count")
    var battle = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    root.add_child(battle)
    var soldier = battle.units.filter(func(u):return u.kind=="infantry")[0]
    var pos: Vector3 = soldier.global_position
    battle.camera.global_position = pos+Vector3.UP*8
    var fx = battle.effects
    fx.set_blood(0,false)
    soldier.take_hit(1)
    check(fx.live.is_empty(),"Off")
    fx.set_blood(1,false)
    soldier.take_hit(0)
    check(fx.live.is_empty(),"Zero damage")
    soldier.take_hit(1)
    check(fx.live.size()==1,"Reduced")
    fx.set_blood(2,false)
    for i in 130:
        fx.impact(pos,true,true,false)
        fx.burst(pos,true)
    check(fx.live.size()<=96 and fx.live.size()>1,"Pool")
    fx.advance(60)
    check(fx.live.is_empty(),"Expiry")
    fx.impact(pos,true,true,false)
    check(fx.live.size()==(2 if detailed else 1),"Fatal decal availability")
    fx.set_blood(0,false)
    check(fx.live.is_empty(),"Remove existing blood")
    var tested := false
    for i in battle.obstacles.size():
        var entry = battle.obstacles[i]
        if not entry.has("garrison"):
            continue
        var mapped = entry.node.find_children("*","MeshInstance3D",true,false).filter(func(mesh):return mesh.material_override is ShaderMaterial)
        if detailed and mapped.is_empty():
            continue
        battle.damage_structure(i,30)
        check(entry.garrison.integrity==70,"Damage")
        if detailed:
            check(is_equal_approx(mapped[0].material_override.get_shader_parameter("damage"),0.3),"Damage shader")
        battle.damage_structure(i,70,false)
        check(entry.garrison.integrity==0 and not entry.node.visible,"Destruction")
        check(fx.live.is_empty(),"Silent restoration")
        tested = true
        break
    check(tested,"Missing test structure")
    battle.free()
    if not failed:
        print("Surface tests passed.")
    quit(int(failed))
