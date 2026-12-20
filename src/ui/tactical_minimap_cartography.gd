extends RefCounted
## Public terrain cartography only. No units, buildings, fog, or game state.
const SIZE := 96
const GROUND := Color("#293126")
const FOREST := Color("#35483b")
const FIELD := Color("#514837")
const WATER := Color("#285260")

static func project(point: Vector3, span_half: float, viewport: Vector2) -> Vector2:
    return (Vector2(point.x,point.z)/maxf(span_half,.001)+Vector2.ONE)*viewport*.5

static func road_batches(roads: Array, span_half: float, viewport: Vector2) -> Array[PackedVector2Array]:
    var trunk := PackedVector2Array()
    var local := PackedVector2Array()
    for road in roads:
        var a := project(Vector3(road.a.x,0.,road.a.y),span_half,viewport)
        var b := project(Vector3(road.b.x,0.,road.b.y),span_half,viewport)
        if road.get("kind","") in ["primary","secondary"]:
            trunk.append(a)
            trunk.append(b)
        else:
            local.append(a)
            local.append(b)
    return [local,trunk]

static func build(plan, biome: String) -> Image:
    if not plan or not plan.raster:
        return null
    var img := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
    var source: Image = plan.raster
    var water: Image = plan.render_water
    var ground := GROUND
    if biome=="snow":
        ground=Color("#3e5153")
    elif biome=="desert":
        ground=Color("#453f32")
    for y in SIZE:
        for x in SIZE:
            var at := Vector2i(int((x+.5)*source.get_width()/SIZE),int((y+.5)*source.get_height()/SIZE))
            var mark := source.get_pixelv(at).a
            var color := ground
            if mark>.72 and mark<.91:
                color=ground.lerp(FOREST,.75)
            elif mark>.27 and mark<.45:
                color=ground.lerp(FIELD,.78)
            if mark>.96 or (water and water.get_pixelv(at).r>.52):
                color=WATER
            img.set_pixel(x,y,color)
    return img
