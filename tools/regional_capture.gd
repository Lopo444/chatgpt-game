extends "res://tools/land_capture.gd"
## Stage a unit on a road near occupied parcels. Both shots use the live
## tactical scene, existing meshes and camera controls, with the HUD hidden.
var directory: String

func capture_view(label: String) -> void:
    for i in 16:
        await RenderingServer.frame_post_draw
    var pic := root.get_texture().get_image()
    var path := directory.path_join(label)
    if pic.save_png(path+".png")!=OK:
        push_error("Cannot save "+path)
        quit(1)
    pic.resize(768,432,Image.INTERPOLATE_LANCZOS)
    pic.save_png(path+"_small.png")
    print("Captured ",label)

func village(label: String) -> void:
    var g = f.battlefield_generator
    var d = g.district
    var best := -INF
    var here := Vector2.ZERO
    var axis := Vector2.RIGHT
    for road in d.roads:
        var length: float = road.a.distance_to(road.b)
        var mid: Vector2 = (road.a+road.b)*.5
        if length<24. or mid.length()>g.half_extent*.82 or road.w<4.:
            continue
        var score: float = minf(length,80.)*.04+road.w*.38
        for lot in d.accepted:
            var dist: float = mid.distance_to(lot[0])
            if dist<64.:
                score += 1.-dist/64.
        if score>best:
            best = score
            axis = road.a.direction_to(road.b)
            here = mid-axis*minf(26.,length*.36)
    var p := Vector3(here.x,0,here.y)
    var ahead := Vector3(axis.x,0,axis.y)
    var u = f.units.filter(func(x):return x.team==0 and x.kind=="infantry")[0]
    place(u,p)
    f.hud.select_all(u)
    f.orders.command(KEY_V)
    f.orders.yaw = atan2(-axis.x,-axis.y)+.12
    f.orders.pitch = -.074
    f.orders.command(KEY_I)
    f.orders.camera_step(.64)
    print(label," ",g.landscape.preset," ",g.biome," ",d.accepted.size()," buildings ",g.report.counts," ",g.landscape.sky_state)
    await capture_view(label+"_fps")
    f.orders.leave()
    var target: Vector3 = u.position+ahead*46.
    camera(target-ahead*109.+Vector3.UP*91.+ahead.cross(Vector3.UP)*58.,target)
    await capture_view(label+"_rts")
    camera(target+Vector3(147,218,230),target)
    await capture_view(label+"_district")

func run() -> void:
    root.borderless = true
    root.size = Vector2i(1920,1080)
    directory = OS.get_environment("MERIDIAN_CAPTURES")
    if directory.is_empty():
        directory = ProjectSettings.globalize_path("user://regional_captures")
    DirAccess.make_dir_recursive_absolute(directory)
    for spec in [["bavaria","temperate",442217],["ukraine","temperate",86277],["woodland","forest",64402],["winter","snow",20301],["arid","desert",33803]]:
        if spec[0] not in OS.get_cmdline_user_args():
            continue
        level(spec[1],spec[2],spec[0] if spec[0] in ["bavaria","ukraine"] else "local")
        await village(spec[0])
    if f:
        f.free()
    quit()
