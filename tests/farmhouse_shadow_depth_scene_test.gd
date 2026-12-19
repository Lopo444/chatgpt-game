extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const FIX := preload("res://src/tactical/generation/farmhouse_shadow_depth.gd")
const CA := {"adm0":"usa","latitude":38.5800018310547,"longitude":-121.48999786377,"region_id":"region_usa","territory_id":"region_usa_california","road":true,"name":"California"}
var failures:=0
func _initialize():
    run.call_deferred()
func check(ok:bool,label:String):
    if not ok:
        failures += 1
        printerr(label)
func run():
    var expect:bool="--farmhouse-shadow-depth" in OS.get_cmdline_user_args()
    for damage_first:bool in [true,false]:
        var field = FIELD.instantiate()
        field.map_size="sector"
        field.map_biome="temperate"
        field.map_seed=1735689600
        field.strategic_region_metadata=""
        check(field.set_campaign_location(CA),"California configure")
        root.add_child(field)
        field.set_process(false)
        field.set_physics_process(false)
        var index:int=field.obstacles.find_custom(func(e):return e.node.name=="GeneratedBuilding_5")
        check(index>=0,"Exact farmhouse missing")
        if index>=0:
            var ob:Dictionary=field.obstacles[index]
            var facade:=ob.node.get_node("FarmhouseExterior") as MeshInstance3D
            check((facade.get_node_or_null(NodePath(FIX.NAME))!=null)==expect,"Scene generation proxy mismatch")
            if damage_first:
                field.damage_structure(index,15,false)
                check(ob.garrison.integrity==85 and facade.cast_shadow==1 and facade.get_node_or_null(NodePath(FIX.NAME))==null,"Stock damage/integrity or caster restore changed")
            field.notify_structure_destroyed(index,false)
            check(ob.destroyed and not ob.node.visible and facade.get_node_or_null(NodePath(FIX.NAME))==null and facade.cast_shadow==1,"Full destruction did not retire pilot")
            print("SCENE destroy after_partial=",damage_first," integrity=",ob.garrison.integrity," proxy_released=",facade.get_node_or_null(NodePath(FIX.NAME))==null)
        field.free()
        await process_frame
    print("SCENE failures=",failures)
    quit(int(failures>0))
