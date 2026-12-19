extends "res://tools/land_capture.gd"
## Matched, moving-camera benchmark. Uses local Bavaria geography, no battle simulation.
var root_point := Vector3.ZERO
var stream_flow := Vector3.FORWARD
var turn := Vector3.RIGHT

func sample_view(label: String, rts: bool) -> void:
    var times := PackedFloat64Array()
    for i in 235:
        var k := float(i)/235.
        var anchor := root_point + stream_flow * lerpf(-11.,18.,k)
        if rts:
            camera(anchor+Vector3(32.,58.,25.),anchor+stream_flow*13.)
        else:
            var eye := anchor + turn*(5.+2.5*sin(k*TAU))
            eye.y = f.terrain_height_at(eye)+1.68
            camera(eye,anchor+stream_flow*8.+Vector3.UP*.5)
        var start := Time.get_ticks_usec()
        await RenderingServer.frame_post_draw
        if i>=55:
            times.append((Time.get_ticks_usec()-start)*.001)
    times.sort()
    print("SAMPLE ",label," median=",times[90]," p95=",times[170]," max=",times[179],
        " draw_calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
        " texture_mib=",Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED)/1048576.)

func run() -> void:
    root.borderless = true
    root.size = Vector2i(1920,1080)
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    level("temperate",442217,"bavaria")
    var g = f.battlefield_generator
    var hash_obstacles := []
    for obstacle in f.obstacles:
        var node = obstacle.get("node")
        hash_obstacles.append([obstacle.position,obstacle.get("kind",""),obstacle.radius,node.get_meta("architecture","") if is_instance_valid(node) else ""])
    print("LAYOUT ",hash([g.district.roads,g.district.water_lines,g.objective_positions,hash_obstacles])," site_count=",g.district.accepted.size())
    var best := -INF
    for seg in g.district.water_lines:
        var xy: Vector2 = seg.a.lerp(seg.b,.5)
        if xy.length() > g.half_extent*.75:
            continue
        var score: float = minf(seg.a.distance_to(seg.b),40.) - xy.length()*.02
        if score > best:
            best = score
            root_point = Vector3(xy.x,0.,xy.y)
            root_point.y = f.terrain_height_at(root_point)
            var axis: Vector2 = seg.a.direction_to(seg.b)
            stream_flow = Vector3(axis.x,0.,axis.y)
            turn = stream_flow.cross(Vector3.UP)
    if best == -INF:
        push_error("No regional creek to measure.")
        quit(1)
        return
    for i in 2:
        await sample_view("fps_"+str(i+1),false)
        await sample_view("rts_"+str(i+1),true)
    print("Material benchmark complete.")
    quit()
