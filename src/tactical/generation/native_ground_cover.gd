extends RefCounted
## Original, texture-free foliage for maps without the optional art pack.

static func build(palette, climate: String) -> Array[Mesh]:
    var result: Array[Mesh] = []
    var hues := [Color("4b6132"),Color("636940"),Color("3e5631")]
    if climate in ["desert","coastal"]:
        hues = [Color("88834e"),Color("9d8c56"),Color("757a4a")]
    elif climate == "snow":
        hues = [Color("878573"),Color("9b9070"),Color("7b7863")]
    elif climate == "forest":
        hues = [Color("556a35"),Color("718044"),Color("455e34")]
    hues.append(Color("8f7947"))
    for style in 4:
        var builder := SurfaceTool.new()
        builder.begin(Mesh.PRIMITIVE_TRIANGLES)
        var rng := RandomNumberGenerator.new()
        rng.seed = 64413+style*109
        var count: int = [15,13,10,17][style]
        for i in count:
            var angle := rng.randf_range(0.,TAU)
            var base := Vector2.from_angle(i*2.399963)*sqrt(rng.randf())*float([.46,.39,.30,.42][style])
            var height: float = rng.randf_range(.12,.29) if style==0 else (rng.randf_range(.23,.42) if style==1 else rng.randf_range(.11,.23))
            if style==3:
                height = rng.randf_range(.075,.19)
            var width: float = rng.randf_range(.016,.029) if style!=2 else rng.randf_range(.029,.047)
            var lean: float = rng.randf_range(.075,.19) if style!=2 else rng.randf_range(.16,.23)
            if style==3:
                width *= .56
                lean *= .42
            ribbon(builder,base,angle,height,width,lean,hues[style].lightened(rng.randf_range(-.10,.10)),style)
        var paint := ShaderMaterial.new()
        paint.shader = preload("res://src/tactical/generation/native_ground_cover.gdshader")
        paint.set_shader_parameter("wind_dir",palette.wind)
        paint.set_shader_parameter("breeze",0. if palette.preset=="performance" else palette.breeze)
        palette.weather_parameters(paint)
        builder.set_material(paint)
        result.append(builder.commit())
    return result

static func ribbon(builder: SurfaceTool, base: Vector2, angle: float, height: float, width: float, lean: float, tint: Color, style: int) -> void:
    var forward := Vector3(cos(angle),0.,sin(angle))
    var side := forward.cross(Vector3.UP)
    var origin := Vector3(base.x,0.,base.y)
    var normal := (Vector3.UP+forward*.48).normalized()
    var previous_left := origin-side*width*.55
    var previous_right := origin+side*width*.55
    for step in range(1,4):
        var t := step/3.
        var center := origin+Vector3.UP*(height*t*(1.-.12*t))+forward*(lean*t*t)
        var half_width := width*(1.0-t)*(.94 if style!=2 else 1.72*sin(PI*t))
        var left := center-side*half_width
        var right := center+side*half_width
        blade_vertex(builder,previous_left,normal,tint,(step-1)/3.,style)
        blade_vertex(builder,previous_right,normal,tint,(step-1)/3.,style)
        blade_vertex(builder,left,normal,tint,t,style)
        if step<3:
            blade_vertex(builder,previous_right,normal,tint,(step-1)/3.,style)
            blade_vertex(builder,right,normal,tint,t,style)
            blade_vertex(builder,left,normal,tint,t,style)
        previous_left = left
        previous_right = right

static func blade_vertex(builder: SurfaceTool, point: Vector3, normal: Vector3, tint: Color, height: float, style: int) -> void:
    var hue := tint.darkened(.29*(1.-height))
    if style==1:
        hue = hue.lerp(Color("8d8053"),smoothstep(.65,1.,height)*.35)
    builder.set_normal(normal)
    builder.set_color(hue)
    builder.set_uv(Vector2(0.,height))
    builder.add_vertex(point)
