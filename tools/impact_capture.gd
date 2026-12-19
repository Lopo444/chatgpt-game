extends "res://tools/land_capture.gd"
const Shot = preload("res://src/tactical/ballistics.gd")

func hit(at: Vector3, material: String) -> void:
    at.y = f.terrain_height_at(at)
    f.ballistics.impact(f,{"from":Shot.pack(at+Vector3(-7,2,-5)), "end":Shot.pack(at),
        "team":0,"type":"solid","surface":material,"wall":-1,"unit":0,"seed":.42,"damage":100.,"power":10.})

func run() -> void:
    level("temperate",442217,"local")
    var g = f.battlefield_generator
    var lot = f.obstacles.filter(func(o):return o.has("garrison"))[0]
    var center: Vector3 = lot.position
    var front: Vector3 = lot.node.basis.z.normalized()
    var side: Vector3 = lot.node.basis.x.normalized()
    var u = f.units.filter(func(o):return o.kind=="infantry" and o.team==0)[0]
    var road := Vector3.INF
    var axis := Vector3.ZERO
    for segment in g.district.roads:
        var q := Geometry2D.get_closest_point_to_segment(Vector2(center.x,center.z),segment.a,segment.b)
        var candidate := Vector3(q.x,0,q.y)
        if segment.w>=5. and candidate.distance_to(center)<road.distance_to(center):
            road = candidate
            var heading: Vector2 = segment.a.direction_to(segment.b)
            axis = Vector3(heading.x,0,heading.y)
    road.y = f.terrain_height_at(road)
    if "fog" in OS.get_cmdline_user_args():
        var sky = g.landscape
        print(sky.sky_state," volumes ",sky.atmosphere.volumetric_fog_enabled," banks ",sky.banks.size())
        camera(road-axis*8.+Vector3.UP*1.65,center+Vector3.UP*2.)
        await shot("08_mist",24)
        var b = f.units.filter(func(o):return o.kind=="infantry" and o.team==1)[0]
        place(u,road)
        place(b,road+axis*41.)
        f.intel.contacts[0].clear()
        print("Optical ",f.intel.optical(f,u,b)," detected ",f.intel.detect(f,u,b,f.obstacles))
        f.intel.refresh_view(f)
        print("Opponent visible ",b.visible)
        camera(road-axis*4.+Vector3.UP*1.72,road+axis*24.+Vector3.UP*1.5)
        await shot("09_observation",20)
        quit()
        return
    var p := center+front*9.+side*5.
    for i in 40:
        p = center+(front*11.).rotated(Vector3.UP,i*.27)
        if f.terrain_services.route_weight(p,false)>1 and not f.obstacles.any(func(o):return o.position.distance_to(p)<o.radius+5.):
            break
    p.y = f.terrain_height_at(p)
    hit(p,"soil")
    var view := center.direction_to(p)
    camera(p+view*5.7+Vector3.UP*2.8,p-Vector3.UP*.22)
    await shot("01_soil")
    place(u,p)
    u.visible = true
    u.set_posture(1)
    camera(p+view*4.45+Vector3.UP*1.9,p)
    await shot("02_cover")
    place(u,road+axis*7.)
    hit(p+side*2.85,"soil")
    hit(p-side*2.72+front,"soil")
    camera(p+front*6.+Vector3.UP*5.,p)
    await shot("03_overlap")
    hit(road,"pavement")
    camera(road+axis*5.4+Vector3.UP*2.4,road)
    await shot("04_road")
    camera(center+front*12.+side*8.+Vector3.UP*4.,center+Vector3.UP*2.)
    f.damage_structure(f.obstacles.find(lot),42,false,center+front*2.+side*2.)
    await shot("05_breach")
    f.damage_structure(f.obstacles.find(lot),39,false,center+front*2.+side*2.)
    await shot("06_partial")
    camera(road+axis*4.+Vector3.UP*1.32,road+Vector3.UP*.45)
    f.effects.shell_hit(road,"asphalt",Vector3.UP,false)
    f.effects.advance(.115)
    await shot("07_fragments",3)
    f.effects.advance(3.)
    camera(center+front*24.+side*12.+Vector3.UP*29.,center)
    await shot("10_overview")
    quit()
