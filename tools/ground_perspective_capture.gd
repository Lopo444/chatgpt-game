extends "res://tools/land_capture.gd"
## Same camera, seed and time for texture filtering comparisons.
var out := ""
var label := "ground"
var automatic_bench := false

func run() -> void:
    root.borderless = true
    root.size = Vector2i(1920,1080)
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    out = OS.get_environment("MERIDIAN_CAPTURES")
    if out.is_empty():
        out = ProjectSettings.globalize_path("user://ground_perspective")
    DirAccess.make_dir_recursive_absolute(out)
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-label="):
            label = arg.get_slice("=",1).validate_filename()
    automatic_bench = "--bench-ground" in OS.get_cmdline_user_args()
    level("temperate",442218,"local")
    var g = f.battlefield_generator
    var row: Vector2 = g.landscape.rows
    var forward := Vector3(row.x,0.,row.y)
    var sideways := forward.cross(Vector3.UP)
    var point := Vector3.ZERO
    var best := INF
    for x in range(-235,236,9):
        for z in range(-235,236,9):
            var p := Vector3(x,0.,z)
            var valid := 0
            for step in [0.,9.,18.,30.,43.]:
                var zone: Color = g.district.sample(p+forward*step)
                if zone.a>.27 and zone.a<.45 and zone.r<.055:
                    valid += 1
            if valid!=5:
                continue
            var h: float = f.terrain_height_at(p)
            var score := absf(h-f.terrain_height_at(p+forward*30.))*4. + p.length()*.014
            if score<best:
                point = p
                best = score
    assert(best<INF)
    point.y = f.terrain_height_at(point)
    camera(point+Vector3.UP*1.68,point+forward*25.-Vector3.UP*1.0)
    await snapshot("in_game")
    # Fixed-camera isolation: changing crop geometry is not part of this pass.
    if g.ground_cover:
        g.ground_cover.hide()
    await snapshot("bare")
    camera(point+Vector3.UP*.85,point+forward*19.-Vector3.UP*.49)
    await snapshot("shallow")
    camera(point+Vector3.UP*43.+sideways*12.-forward*20.,point+forward*33.)
    await snapshot("rts")
    if automatic_bench:
        await measure(point,forward,sideways)
    print("Ground perspective comparisons complete.")
    quit()

func snapshot(name: String) -> void:
    for i in 8:
        await RenderingServer.frame_post_draw
    var im := root.get_texture().get_image()
    var path := out.path_join(label+"_"+name)
    assert(im.save_png(path+".png")==OK)
    im.resize(800,450,Image.INTERPOLATE_LANCZOS)
    assert(im.save_png(path+"_small.png")==OK)

func measure(p: Vector3, axis: Vector3, cross_axis: Vector3) -> void:
    var samples := PackedFloat64Array()
    for i in 225:
        var eye := p+axis*float(i)*.07+cross_axis*sin(float(i)*.027)*2.1
        eye.y=f.terrain_height_at(eye)+1.68
        camera(eye,eye+axis*23.-Vector3.UP*2.)
        var start := Time.get_ticks_usec()
        await RenderingServer.frame_post_draw
        if i>=45:
            samples.append((Time.get_ticks_usec()-start)*.001)
    samples.sort()
    print("GROUND ",label," renderer=",RenderingServer.get_current_rendering_method(),
        " median_ms=",samples[90]," p95_ms=",samples[170])
