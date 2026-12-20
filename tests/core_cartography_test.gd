extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const MAP := preload("res://src/ui/tactical_minimap_cartography.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func want(ok: bool, label: String) -> void:
    if not ok:
        failures+=1
        printerr(label)

func run() -> void:
    var field = FIELD.instantiate()
    field.map_seed=81214
    field.map_size="local"
    field.strategic_region_metadata=""
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    var hud = field.hud
    var plan = field.battlefield_generator.district
    var terrain := MAP.build(plan,field.map_biome)
    var stock_map_count: int = hud.map.get_child_count()
    want(hud.map_land is ImageTexture and terrain.get_size()==Vector2i(96,96)
        and terrain.get_data().size()==27648,"Terrain bake exceeded its resource bound.")
    want(terrain.get_data()==MAP.build(plan,field.map_biome).get_data(),"Repeated terrain bake diverged at the same seed.")
    want(terrain.get_data()!=MAP.build(plan,"snow").get_data(),"Climate did not affect the static palette.")
    var roads: Array = plan.roads
    for view in [Vector2i(1280,720),Vector2i(1920,1080)]:
        root.size=view
        await process_frame
        hud.map.size = Vector2(158,128) if view.x==1280 else Vector2(216,174)
        var p: Vector3 = field.blue_spawn
        var expected: Vector2 = (Vector2(p.x,p.z)/field.battlefield_half+Vector2.ONE)*hud.map.size*.5
        want(hud.project(p)==expected,"Projection changed when the layout resized.")
        var batches := MAP.road_batches(roads,field.battlefield_half,hud.map.size)
        want(batches[0].size()+batches[1].size()==roads.size()*2,"A seeded road segment disappeared or doubled.")
        for layer: Control in [hud.map_intel,hud.map_roads,hud.map_pins]:
            want(layer.mouse_filter==Control.MOUSE_FILTER_IGNORE and layer.get_parent()==hud.map,"Static map intercepted input or detached a live layer.")
    var active_land: ImageTexture=hud.map_land
    var enemies: Array = field.units.filter(func(u): return u.team==1 and u.deployed())
    want(not enemies.is_empty(),"No deployed enemy for the visibility test.")
    var enemy: TacticalUnit=enemies[0]
    var key := str(enemy.tactical_id)
    field.intel.contacts[0].erase(key)
    want(not hud.map_unit_visible(enemy),"Unobserved enemy appeared on map.")
    hud.map.hide()
    field.intel.contacts[0][key]={"state":"observed"}
    hud.map.show()
    want(hud.map_unit_visible(enemy),"Map reveal didn't use latest simulation visibility.")
    field.intel.contacts[0].erase(key)
    want(not hud.map_unit_visible(enemy),"Stale observation leaked a position.")
    var buildings: Array=field.obstacles.filter(func(it): return it.has("garrison") and not it.destroyed)
    want(not buildings.is_empty() and hud.map_structure_visible(buildings[0]),"Expected a visible generated footprint.")
    field.damage_structure(field.obstacles.find(buildings[0]),100,false)
    want(not hud.map_structure_visible(buildings[0]),"Destroyed structure stayed in live map data.")
    want(active_land==hud.map_land and hud.map.get_child_count()==stock_map_count,"Visibility, resize or destruction rebuilt or duplicated the map.")
    field.free()
    print("Core cartography failures=",failures)
    quit(int(failures!=0))
