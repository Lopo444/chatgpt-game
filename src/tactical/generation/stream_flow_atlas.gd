extends RefCounted
## A small presentation-only atlas of the stream centerline's tangent and phase.
## No navigation or district paint is read or modified.
const MAX_SIDE := 512
const TARGET_METRES := 2.0

static func bake(lines: Array, extent: float) -> Image:
    if lines.is_empty() or extent <= 0.:
        return null
    var side := clampi(ceili(2. * extent / TARGET_METRES),64,MAX_SIDE)
    var texel := 2. * extent / side
    var cycle := maxf(15.,texel * 7.)
    var pixels := Image.create(side,side,false,Image.FORMAT_RGBA8)
    pixels.fill(Color(128./255.,128./255.,128./255.,128./255.))
    var nearest := PackedFloat32Array()
    nearest.resize(side*side)
    nearest.fill(INF)
    var last_end := Vector2(INF,INF)
    var distance := 0.
    for line in lines:
        var start: Vector2 = line.a
        var end: Vector2 = line.b
        var length := start.distance_to(end)
        if length <= .01:
            continue
        if last_end.distance_to(start) > .02:
            distance = 0.
        var axis := (end-start) / length
        var radius := maxf(0.,float(line.w)*.5) + texel * 2.
        var pad := Vector2.ONE * radius
        var center := Vector2.ONE * extent
        var lo := Vector2i(((start.min(end)-pad+center)/texel).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(side-1))
        var hi := Vector2i(((start.max(end)+pad+center)/texel).floor()).clamp(Vector2i.ZERO,Vector2i.ONE*(side-1))
        var radius_sq := radius*radius
        for y in range(lo.y,hi.y+1):
            for x in range(lo.x,hi.x+1):
                var point := (Vector2(x,y)+Vector2.ONE*.5)*texel-center
                var along := clampf((point-start).dot(axis),0.,length)
                var d2 := point.distance_squared_to(start+axis*along)
                var idx := y*side+x
                if d2 >= radius_sq or d2 >= nearest[idx]:
                    continue
                nearest[idx] = d2
                var phase := TAU*(distance+along)/cycle
                pixels.set_pixel(x,y,Color(.5+.5*axis.x,.5+.5*axis.y,.5+.5*cos(phase),.5+.5*sin(phase)))
        last_end = end
        distance += length
    return pixels
