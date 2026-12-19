extends "res://tools/land_capture.gd"
## Rendered lighting check. Use --weather=clear --hour=7.35 for the shaft benchmark.

func run() -> void:
    DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
    Engine.max_fps = 0
    level("forest",64402,"sector" if "--lighting-sector" in OS.get_cmdline_user_args() else "local")
    var g = f.battlefield_generator
    var sky = g.landscape
    var environment: Environment = sky.atmosphere
    var advanced: bool = sky.lighting_enabled and sky.forward and sky.preset == "high"
    assert(environment.ssil_enabled == advanced)
    assert(not environment.sdfgi_enabled)
    if sky.preset == "performance" or not sky.lighting_enabled or sky.sky_state != "clear":
        assert(sky.sun_shafts == null)
    var sun: DirectionalLight3D
    for node in sky.get_parent().get_children():
        if node is DirectionalLight3D:
            sun = node
            break
    var direction := sun.global_basis.z.normalized()
    var horizontal := Vector3(direction.x,0.,direction.z).normalized()
    var lateral := horizontal.cross(Vector3.UP)
    var eye := Vector3.ZERO
    var best := INF
    # Put a real nearby canopy at the sun's elevation with a gap at one side.
    for group in g.trunks.values():
        for tree in group:
            var p: Vector3 = tree - horizontal * 17. + lateral * 1.1
            if absf(p.x)>g.half_extent*.83 or absf(p.z)>g.half_extent*.83:
                continue
            p.y = f.terrain_height_at(p) + 1.7
            var elevation_error := absf((tree.y + 5.8 - p.y) - direction.y * 18.)
            var score := elevation_error + Vector2(p.x,p.z).length()*.011
            if score < best:
                best = score
                eye = p
    camera(eye,eye + (direction - Vector3.UP * .12 + lateral * .095)*30.)
    for i in 80:
        await RenderingServer.frame_post_draw
    if sky.sun_shafts:
        assert(sky.sun_shafts.visible)
    if sky.lighting_enabled and sky.sky_state == "clear" and sky.sun_hour < 8. and sky.preset != "performance":
        assert(sky.sun_shafts != null or environment.volumetric_fog_enabled)

    var samples := PackedFloat64Array()
    var start := Time.get_ticks_usec()
    for i in 180:
        await RenderingServer.frame_post_draw
        var now := Time.get_ticks_usec()
        samples.append((now-start)/1000.)
        start = now
    samples.sort()
    var label := "default"
    for arg in OS.get_cmdline_user_args():
        if arg.begins_with("--capture-label="):
            label = arg.get_slice("=",1).validate_filename()
    print("LIGHTING renderer=",RenderingServer.get_current_rendering_method()," quality=",sky.preset,
        " weather=",sky.sky_state," shafts=",sky.sun_shafts != null," volumetric=",environment.volumetric_fog_enabled,
        " ssil=",environment.ssil_enabled," median_ms=",samples[90]," p95_ms=",samples[171])
    await shot("lighting_"+label,2)
    camera(eye+Vector3(1.,48.,8.),eye)
    await RenderingServer.frame_post_draw
    await RenderingServer.frame_post_draw
    if sky.sun_shafts:
        assert(not sky.sun_shafts.visible)
    await shot("lighting_"+label+"_rts",2)
    print("Lighting capture complete.")
    quit()
