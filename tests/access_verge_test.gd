extends SceneTree
## Independently verify channel isolation on a known road-facing access fixture.
const DISTRICT := preload("res://src/tactical/generation/district.gd")

func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var district := DISTRICT.new()
    district.init(70.,"small",81214,false)
    district.roads.clear()
    district.bins.clear()
    district.raster.fill(Color(0.,0.,0.,.55))
    district.segment(Vector2(3.,31.),Vector2(49.,31.),8.,"primary")
    district.segment(Vector2(3.,25.),Vector2(49.,25.),2.,"water")
    var before := district.raster.duplicate() as Image
    var roads := district.roads.duplicate(true)
    district.access(Vector2(12.,12.),0.,7.0)
    var after := district.raster
    var errors := 0
    var marked := 0
    var paint := 0
    var water := 0
    var changed := 0
    for y in after.get_height():
        for x in after.get_width():
            var a := before.get_pixel(x,y)
            var b := after.get_pixel(x,y)
            if a.r>0. and a.b>0.:
                paint += 1
                if b.b-2.*b.r>0.:
                    errors += 1
            if a.a>.96:
                water += 1
            if a==b:
                continue
            changed += 1
            if b.b>.99 and absf(b.a-.67)<.006 and a.a<.96 and a.r==0. and b.r==a.r and b.g==a.g:
                marked += 1
            else:
                errors += 1
    var front := district.sample(Vector3(12.,0.,19.))
    var adjacent := district.sample(Vector3(15.,0.,19.))
    print("At exact path ",front," and off-path ",adjacent," roads identical=",district.roads==roads)
    if changed<10 or changed!=marked or paint==0 or water==0 or district.roads!=roads:
        errors += 1
    if front.b<.99 or absf(front.a-.67)>.006 or adjacent.b!=0. or absf(adjacent.a-.55)>.006:
        errors += 1
    print("Access mask: ",marked," typed path cells; ",paint," road paint cells; ",water," preserved water cells; failures=",errors)
    quit(int(errors>0))
