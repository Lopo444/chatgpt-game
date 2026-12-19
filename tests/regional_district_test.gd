extends SceneTree
## Versioned site replay and regional plan tests, independent of the private extracts.
const Scene = preload("res://scenes/tactical/rts_demo.tscn")
const Generator = preload("res://src/tactical/generation/procedural_battlefield.gd")
const Entry = preload("res://src/tactical/entry_zone.gd")
var failed := false

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, reason: String) -> void:
    if not ok and not failed:
        printerr(reason)
        failed = true

func sample(region: String, number: int, version := Generator.DISTRICT_VERSION) -> Array:
    var f = Scene.instantiate()
    f.map_seed = number
    f.map_size = "huge"
    f.map_biome = region if region in ["snow","desert","forest"] else "temperate"
    check(f.set_campaign_location({"region_id":region,"latitude":0.,"longitude":0.}),"Invalid location")
    if version != Generator.DISTRICT_VERSION:
        var fixture := {"version":2,"map_size":"huge","seed":number,"impacts":[],"holes":[],"walls":[],"removed":[],
            "district_version":version,"profile":region,"legacy_layout":false,"clear_routes":true}
        f.campaign = {"snapshot":{},"terrain_changes":fixture,"counters":[],"blue_count":0}
    root.add_child(f)
    f.set_physics_process(false)
    var g = f.battlefield_generator
    var d = g.district
    check(g.terrain_services.region.name==region,"Profile "+region)
    var graph := {}
    for road in d.roads:
        for at in [road.a,road.b]:
            if not graph.has(at):
                graph[at] = []
            graph[at].append(road.b if at==road.a else road.a)
    var queue := [d.hubs.front()]
    var seen := {}
    while queue:
        var p = queue.pop_back()
        if not seen.has(p):
            seen[p] = true
            queue.append_array(graph[p])
    check(seen.size()==graph.size() and d.hubs.all(func(p):return seen.has(p)),"Isolated road or farm")
    for u in f.units:
        check(Entry.clear(f,u.position,u.kind),"Unsafe deployment "+region)
    for kind in ["infantry","vehicle"]:
        for goal in f.procedural_objectives+[f.red_spawn]:
            var path = f.navigation.route(f.blue_spawn,goal,kind)
            check(not path.is_empty() and path[-1].distance_to(goal)<15.,"No "+kind+" route in "+region)
    var marks = JSON.parse_string(JSON.stringify(f.damage.snapshot(f)))
    check(f.damage.valid(marks) and marks.profile==region and marks.district_version==version,"Missing generator record")
    var next := Generator.new()
    next.restore_layout({},marks)
    check(next.district_version==version and next.saved_profile==region,"Lost generation after withdrawal")
    if version>=3:
        var wrong_profile: Dictionary = marks.duplicate(true)
        wrong_profile.profile = "missing"
        check(not f.damage.valid(wrong_profile),"Unknown v3 terrain profile accepted")
    marks.district_version = 99
    check(not f.damage.valid(marks),"Unknown version accepted")
    var heights: PackedVector3Array = f.terrain_services.surface_vertices
    var low := INF
    var high := -INF
    for p in heights:
        high = maxf(high,p.y)
        low = minf(low,p.y)
    var signature := [hash([d.roads,d.accepted]),hash(heights),hash(g.trunks),hash(f.procedural_objectives),
        high-low,d.layout_style,d.accepted.size()]
    print(region," ",number," ",signature," hubs ",d.hubs.size()," buildings ",d.accepted.size())
    f.free()
    return signature

func old_site() -> void:
    var f = Scene.instantiate()
    f.map_seed = 442217
    f.map_size = "local"
    var marks := {"version":2,"map_size":"local","seed":442217,"impacts":[],"holes":[],"walls":[],"removed":[]}
    f.campaign = {"snapshot":{},"terrain_changes":marks,"counters":[],"blue_count":0}
    root.add_child(f)
    f.set_physics_process(false)
    var d = f.battlefield_generator.district
    var signature := hash([d.roads,d.accepted])
    print("Previous district ",signature)
    check(signature==1626491162 and d.accepted.size()==214,"6E reference district changed")
    var building = f.obstacles.filter(func(o):return o.has("garrison"))[0]
    var tree = f.obstacles.filter(func(o):return o.get("kind")=="forest_cluster")[0]
    var a: int = f.obstacles.find(building)
    var b: int = f.obstacles.find(tree)
    var positions := [building.position,tree.position]
    var p := Vector3(22,0,25)
    f.damage_structure(a,42,false)
    f.damage.fell(f,b)
    f.damage.crater(f,p)
    var floor_y: float = f.terrain_height_at(p)
    var saved = JSON.parse_string(JSON.stringify(f.damage.snapshot(f)))
    check(saved.district_version==1,"Upgraded an old district")
    for key in ["profile","district_version","legacy_layout","clear_routes"]:
        saved.erase(key)
    f.free()
    f = Scene.instantiate()
    f.map_seed = 442217
    f.map_size = "local"
    f.campaign = {"snapshot":{},"terrain_changes":saved,"counters":[],"blue_count":0}
    root.add_child(f)
    check(f.obstacles[a].position==positions[0] and f.obstacles[a].garrison.integrity==58,"Old building moved")
    check(f.obstacles[b].position==positions[1] and f.obstacles[b].destroyed,"Old tree moved")
    check(absf(f.terrain_height_at(p)-floor_y)<.002,"Old impact moved")
    f.free()

func run() -> void:
    var bavaria := sample("bavaria",442217)
    var ukraine := sample("ukraine",442217)
    check(bavaria[4]>ukraine[4]*1.8 and bavaria[0]!=ukraine[0],"No regional distinction")
    check(bavaria==sample("bavaria",442217),"Bavaria drift")
    check(ukraine==sample("ukraine",442217),"Ukraine drift")
    check(ukraine[0]!=sample("ukraine",442218)[0],"Seed ignored")
    check(ukraine[5]!=sample("ukraine",442219)[5],"Road topology did not vary")
    var prior := sample("bavaria",442217,2)
    # Captured on a94a51f before the new planner. Gameplay edges and object IDs
    # from existing saves must still agree, including height and objective anchors.
    check(prior.slice(0,4)==[2819999035,1795469412,2307381954,981215841],"v2 reference moved")
    var prior_v3 := sample("bavaria",442217,3)
    check(prior_v3.slice(0,4)==[3301237519,4190469061,4053864174,1557810047],"v3 reference moved")
    var prior_v4 := sample("bavaria",442217,4)
    check(prior_v4.slice(0,4)==[3301237519,4190469061,2867547636,1557810047],"v4 reference moved")
    for region in ["forest","snow","desert"]:
        sample(region,64402)
    old_site()
    if not failed:
        print("Regional district tests passed.")
    quit(int(failed))
