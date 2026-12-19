extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ENTRY := preload("res://src/tactical/entry_zone.gd")
const GEN := preload("res://src/tactical/generation/procedural_battlefield.gd")
var failures: Array[String] = []

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, reason: String) -> void:
    if not ok:
        failures.append(reason)
        printerr(reason)

func run() -> void:
    var styles := {}
    for row in [["small","temperate",81210],["small","urban",81211],["large","snow",81212],
            ["huge","forest",81213],["local","temperate",81214],["sector","desert",81215]]:
        var field = FIELD.instantiate()
        field.map_size = row[0]
        field.map_biome = row[1]
        field.map_seed = row[2]
        field.strategic_region_metadata = ""
        root.add_child(field)
        field.set_physics_process(false)
        var g = field.battlefield_generator
        check(g.district_version==GEN.DISTRICT_VERSION and g.district.roads.size()>=5,"No layout for "+str(row))
        check(field.procedural_objectives.size()==3,"Missing objectives "+str(row))
        for unit in field.units:
            check(ENTRY.clear(field,unit.position,unit.kind),"Invalid deployment "+str(row))
        for who in ["infantry","vehicle"]:
            for target in field.procedural_objectives+[field.red_spawn]:
                var route = field.navigation.route(field.blue_spawn,target,who)
                check(not route.is_empty() and route[-1].distance_to(target)<15.,"Disconnected "+who+" "+str(row))
        var label: String = g.district.layout_style
        styles[label] = true
        print(row," ",label," lots=",g.district.accepted.size()," roads=",g.district.roads.size())
        field.free()
        await process_frame
    check(styles.size()==4,"Not all new layouts exercised")
    print("Procedural matrix failures: ",failures.size())
    quit(0 if failures.is_empty() else 1)
