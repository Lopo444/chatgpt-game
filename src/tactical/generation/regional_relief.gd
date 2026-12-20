extends RefCounted
## Procedural profiles, not survey elevations. Keep the three noise bands
## independent of the placement stream and the availability of visual assets.
const Formations := preload("res://src/tactical/generation/experimental_relief_formations.gd")
var formations: Formations
const TYPES := ["bavaria","ukraine","mixed","forest","desert","snow","urban"]
var name: String
var span: float
var height: float
var contour := FastNoiseLite.new()
var drainage := FastNoiseLite.new()
var detail := FastNoiseLite.new()

func configure(m: BattlefieldMetadata, size: String, bounds: float, seed_id: int, saved: String) -> void:
    var region := m.region_id.to_lower()
    name = "mixed"
    if m.climate in ["desert","snow","urban","forest"]:
        name = m.climate
    elif size in ["bavaria","ukraine"]:
        name = size
    elif "ukrain" in region or "ukr" in region.split("_") or "ukraine" in m.strategic_tags:
        name = "ukraine"
    elif "bavar" in region or "bayern" in region or "bavaria" in m.strategic_tags:
        name = "bavaria"
    if saved in TYPES:
        name = saved
    span = clampf(bounds*.72,185.,620.)
    height = minf(bounds*.015,14.)*m.elevation_scale/8.
    height *= float({"bavaria":1.52,"ukraine":.39,"forest":1.21,"urban":.36,"desert":1.12}.get(name,1.))
    contour.seed = seed_id+641
    contour.frequency = 1./span
    contour.fractal_octaves = 3
    contour.fractal_gain = .34
    drainage.seed = seed_id+1471
    drainage.frequency = .86/span
    drainage.fractal_octaves = 2
    detail.seed = seed_id+3011
    detail.frequency = .032
    detail.fractal_octaves = 2
    formations = null

func apply_layout_formations(seed_id: int, bounds: float, version: int, geographic: bool) -> void:
    if version>=6 and not geographic and name!="urban":
        formations=Formations.new(seed_id,bounds,height,version,name)
    elif version==5 and Engine.get_meta(Formations.REVIEW_META,false)==true \
            and Formations.FLAG in OS.get_cmdline_user_args() and name not in ["urban","snow","desert"]:
        formations=Formations.new(seed_id,bounds,height)

func natural(p: Vector2) -> float:
    var channel := drainage.get_noise_2dv(p)
    var warped := p+Vector2(.14,-.08)*channel*span
    var hill := contour.get_noise_2dv(warped)
    var valley := smoothstep(.0,.48,absf(channel))
    var broad := hill*(.52+.36*valley)+.44*valley-.23
    if name=="desert":
        broad = .68*absf(hill)+.6*valley-.46
    return height*broad+minf(.17,height*.035)*detail.get_noise_2dv(p)

func graded(p: Vector2, district) -> float:
    var h := natural(p)
    var edge := 8.
    var relief_edge := 19.
    var center := p
    for road in district.bins.get(Vector2i((p/64.).floor()),[]):
        if road.kind=="water" and not formations:
            continue
        var foot := Geometry2D.get_closest_point_to_segment(p,road.a,road.b)
        var d: float = foot.distance_to(p)-road.w*.5
        relief_edge = minf(relief_edge,d)
        if road.kind=="water":
            continue
        if d<edge:
            center = foot
            edge = d
    var formation_delta := formations.delta(p,relief_edge) if formations else 0.
    if edge>=8.:
        return h+formation_delta
    # Limit cut/fill and taper the verge back to the local contour.
    var bed := clampf(natural(center)-h,-.42,.42)+.09
    var ditch := .14*(1.-smoothstep(0.,3.,absf(edge-3.)))
    return h+bed*(1.-smoothstep(-.5,6.,edge))-ditch+formation_delta
