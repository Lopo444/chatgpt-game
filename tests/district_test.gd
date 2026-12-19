extends SceneTree
var failed := false
func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        if not failed:
            printerr(message)
        failed = true

func run() -> void:
    var previous := []
    var sizes := ["local","sector","sector","bavaria","ukraine"]
    if "wide" in OS.get_cmdline_user_args():
        sizes.append_array(["region","theater"])
    for key in sizes:
        var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
        field.map_size = key
        root.add_child(field)
        field.set_physics_process(false)
        if DisplayServer.get_name()!="headless":
            await RenderingServer.frame_post_draw
        var plan = field.battlefield_generator.district
        var nav = field.navigation
        var terrain = field.terrain_services
        var buildings = field.obstacles.filter(func(o):return o.has("garrison"))
        check(buildings.size()>0 and plan.roads.size()>2,"Empty sector "+key)
        check(nav.grid_size<=384,"Unbounded route grid")
        if key=="sector":
            var signature := [plan.accepted,plan.roads,field.procedural_objectives]
            if previous.size():
                check(signature==previous,"Seed drift")
            previous = signature
        if key in ["bavaria","ukraine"]:
            var expected := OS.get_environment("FIELD_PORTABLE")!="1" and FileAccess.file_exists("res://assets/local_detail/geography/"+key+".json")
            check(expected==(not plan.origin.is_empty()),"Source selection")
            if expected:
                check(plan.origin.epsg==(32632 if key=="bavaria" else 32635),"UTM zone")
        var closed := 0
        var conflicts := 0
        var water := 0
        var footprints := 0
        for i in buildings.size():
            var o: Dictionary = buildings[i]
            var center := Vector2(o.position.x,o.position.z)
            check(terrain._slope_at(o.position)<.096,"Slope")
            for r in plan.roads:
                if Geometry2D.get_closest_point_to_segment(center,r.a,r.b).distance_to(center)<o.radius+r.w*.5:
                    conflicts+=1
            for j in i:
                if o.position.distance_to(buildings[j].position)<o.radius+buildings[j].radius:
                    footprints+=1
            var open := false
            for door in o.garrison.entrances.size():
                var p: Vector3 = field.doorway_point(o,door)
                if terrain.route_weight(p,false)<=0:
                    continue
                if field.obstacles.any(func(a):return p.distance_to(a.position)<a.radius+.45):
                    continue
                open = true
            if not open:
                closed+=1
        for u in field.units:
            if terrain.route_weight(u.position,u.kind=="vehicle")<=0:
                water+=1
            check(not field.obstacles.any(func(a):return u.position.distance_to(a.position)<a.radius),"Spawn collision "+key)
        var trees := 0
        # Dummy rendering returns identity transforms. Always check source
        # positions, and additionally verify GPU batches on an actual renderer.
        for group in field.battlefield_generator.trunks.values():
            for p in group:
                if plan.sample(p).r>.24:
                    trees+=1
        var batches = field.find_children("ForestCanopies*","MultiMeshInstance3D",true,false)
        for stand in batches if DisplayServer.get_name()!="headless" else []:
            for i in stand.multimesh.instance_count:
                var p: Vector3 = stand.multimesh.get_instance_transform(i).origin
                if plan.sample(p).r>.24:
                    trees+=1
        print(key," buildings ",buildings.size()," conflicts ",conflicts," overlap ",footprints," blocked ",closed," water ",water," tree_road ",trees)
        check(conflicts+footprints+closed+water+trees==0,"Spatial conflict "+key)
        for kind in ["infantry","vehicle"]:
            for target in field.procedural_objectives+[field.red_spawn]:
                var path = nav.route(field.blue_spawn,target,kind)
                check(not path.is_empty() and path[-1].distance_to(target)<18.,"No route "+key+" "+kind+" "+str(target))
        for i in 10:
            field.show_tracer(Vector3.ZERO,Vector3.RIGHT*32,0,"service_rifle",i+1)
        check(field.tracers.size()==2 and field.tracers[0].fraction<.05,"Rifle cadence")
        field._clean_tracers(.5)
        check(field.tracers.is_empty(),"Expiry")
        field.free()
        if DisplayServer.get_name()!="headless":
            await RenderingServer.frame_post_draw
        await process_frame
    if not failed:
        print("District tests passed.")
    quit(int(failed))
