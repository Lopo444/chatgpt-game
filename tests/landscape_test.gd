extends SceneTree

var failed := false

func _initialize() -> void:
    run.call_deferred()

func check(condition: bool, reason: String) -> void:
    if not condition and not failed:
        printerr(reason)
        failed = true

func sample(climate: String, number: int, inspect: bool) -> Array:
    var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    f.map_seed = number
    f.map_size = "local"
    f.map_biome = climate
    if climate!="temperate":
        f.strategic_region_metadata = ""
    root.add_child(f)
    f.set_physics_process(false)
    var g = f.battlefield_generator
    var d = g.district
    var sky = g.landscape
    var counts := {}
    var houses := []
    for o in f.obstacles:
        if not o.has("garrison"):
            continue
        var kind: String = o.node.get_meta("architecture","legacy")
        counts[kind] = counts.get(kind,0)+1
        houses.append([o.node.transform,kind])
    var road_hash := hash([d.roads,d.accepted])
    var signature := [road_hash,hash(houses),hash(g.trunks),g.objective_positions.duplicate(),sky.sky_state,sky.sun_hour]
    if inspect:
        check(g.biome==climate and houses.size()>5 and d.roads.size()>2,"Missing district "+climate)
        if sky.detailed:
            if climate=="urban":
                check(counts.has("apartments") and counts.has("works"),"Missing mixed use")
            else:
                check(counts.has("farm") and counts.has("brick") and counts.has("barn"),"Missing rural mix")
        for site in d.accepted:
            check(d.clear(site[0],site[1]),"Road or deployment conflict")
        for u in f.units:
            check(g.terrain_services.route_weight(u.position,u.kind=="vehicle")>0,"Invalid deployment")
            check(not f.obstacles.any(func(o):return o.position.distance_to(u.position)<o.radius),"Blocked deployment")
        var trees := 0
        for group in g.trunks.values():
            for p in group:
                trees+=1
                check(d.clear(Vector2(p.x,p.z),1.8),"Tree on road")
        check(trees>30 and g.trunks.size()>5,"Empty woods")
        for x in range(-480,480,6):
            var p := Vector3(x,0,sin(x*.03)*410)
            var h: float = f.terrain_height_at(p)
            check(is_finite(h) and absf(h-f.terrain_height_at(p+Vector3.RIGHT*.25))<.1,"Height discontinuity")
        check(g.objective_positions.size()==3,"Missing objective")
        for kind in ["infantry","vehicle"]:
            for point in g.objective_positions+[f.red_spawn]:
                var path = f.navigation.route(f.blue_spawn,point,kind)
                check(not path.is_empty() and path[-1].distance_to(point)<15.,"Unreachable "+kind+" "+climate+" "+str(point))
        print(climate," ",number," ",counts," trees ",trees," layout ",road_hash," ",sky.sky_state)
    f.free()
    return signature

func run() -> void:
    var layouts := {}
    for pair in [["temperate",442217],["forest",64402],["urban",86277]]:
        var first := sample(pair[0],pair[1],true)
        await process_frame
        check(first==sample(pair[0],pair[1],false),"Seed drift "+pair[0])
        layouts[first[0]] = true
        await process_frame
    check(layouts.size()==3,"Reused layout")
    if not failed:
        print("Landscape tests passed.")
    quit(int(failed))
