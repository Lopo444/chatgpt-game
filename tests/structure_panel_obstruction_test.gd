extends SceneTree

const Q := preload("res://src/tactical/generation/structure_panel_obstruction.gd")
const C := preload("res://src/tactical/generation/structure_collision_profile.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(valid: bool, description: String) -> void:
    if not valid:
        failures += 1
        printerr(description)

func row(id: String, role: String, center: Vector3, size: Vector3) -> Dictionary:
    return {"id":id,"role":role,"center":center,"size":size}

func hit(plan: Dictionary, start: Vector3, finish: Vector3, open := false) -> Dictionary:
    return Q.query(plan,start,finish,Transform3D.IDENTITY,open)

func run() -> void:
    var size := Vector3(6.169789,6.783001,7.068204)
    var door := {"id":"front_entry","face":"front","kind":"door","rect":Rect2(-.775,0.,1.55,2.48)}
    var window := {"id":"left_glazing","face":"left","kind":"window","rect":Rect2(-1.53,1.205,1.14,1.02)}
    var prop := row("table","prop",Vector3(1.55,.55,-1.35),Vector3(.8,1.1,.75))
    var plan := C.compile(size,.24,[door,window],.24,.2,[prop])
    expect(not plan.is_empty(),"Exact cottage descriptor compiles with known roles")
    var from := Vector3(0.,1.35,5.)
    var into := Vector3(0.,1.35,1.1)
    var closed := hit(plan,from,into)
    var opened := hit(plan,from,into,true)
    expect(closed.state==Q.State.HIT and closed.get("role")=="door" and not String(closed.get("id","")).is_empty(),
        "Real compiler door blocks its centered passage")
    expect(opened.state==Q.State.MISS,"Same validated boxes report a miss when door is open")
    for pass_dir in [-1,1]:
        var outside := Vector3(-4.,1.66,-.96)
        var inside := Vector3(-1.65,1.66,-.96)
        expect(hit(plan,outside if pass_dir<0 else inside,inside if pass_dir<0 else outside).state==Q.State.MISS,
            "Window clear from both sides")
    var solid := hit(plan,Vector3(-4.,1.66,.15),Vector3(-1.65,1.66,.15))
    expect(solid.state==Q.State.HIT and solid.get("role")=="wall","Solid panel beside opening blocks")
    var floor_hit := hit(plan,Vector3(0.,.8,0.),Vector3(0.,-.8,0.))
    expect(floor_hit.get("role")=="floor" and absf(float(floor_hit.get("distance",INF))-.8)<.0001,
        "Validated floor distance")
    var ceiling_hit := hit(plan,Vector3(0.,6.,0.),Vector3(0.,7.,0.))
    expect(ceiling_hit.get("role")=="ceiling","Ceiling included in default roles")
    expect(hit(plan,Vector3(1.55,.6,0.),Vector3(1.55,.6,-2.)).get("role")=="prop","Validated prop included")

    var pose := Transform3D(Basis(Vector3.UP,1.15120208),Vector3(333.3,4.1,-553.8))
    var rotated := Q.query(plan,pose*from,pose*into,pose)
    expect(rotated.state==Q.State.HIT and rotated.get("id")==closed.get("id")
        and absf(float(rotated.get("distance",INF))-float(closed.get("distance",0.)))<.00015         and (rotated.get("point",Vector3.INF) as Vector3).distance_to(pose*closed.get("local_point",Vector3.ZERO))<.00015,
        "Rotated and rebased cottage transforms nearest hit consistently")
    expect(Q.query(plan,pose*from,pose*into,pose,true).state==Q.State.MISS,
        "Rotated open aperture remains unblocked")

    var bounds := {"boxes":[row("a","wall",Vector3.ZERO,Vector3(2.,2.,2.))]}
    expect(hit(bounds,Vector3(1.1,0.,-3.),Vector3(1.1,0.,3.)).state==Q.State.MISS,"Parallel exterior is a miss")
    expect(hit(bounds,Vector3(1.,0.,-3.),Vector3(1.,0.,-1.)).get("fraction")==1.,"Parallel bound and endpoint touch do hit")
    expect(hit(bounds,Vector3.ZERO,Vector3(3.,0.,0.)).get("distance")==0.,"Starts inside panel gives immediate nearest hit")
    expect(hit(bounds,Vector3.ZERO,Vector3.ZERO).get("distance")==0.,"Degenerate point inside gives zero-distance hit")
    expect(hit(bounds,Vector3(3.,0.,0.),Vector3(3.,0.,0.)).state==Q.State.MISS,"Degenerate point outside is a valid miss")
    var thin_cross := {"boxes":[row("edge","wall",Vector3(.5,0.,0.),Vector3.ONE)]}
    expect(hit(thin_cross,Vector3(-.00000002,0.,0.),Vector3(.00000003,0.,0.)).state==Q.State.HIT,
        "Even near-parallel nonzero motion can enter just across a slab")

    var first := row("a","wall",Vector3(0.,0.,2.),Vector3.ONE)
    var equal_box := row("b","wall",Vector3(0.,0.,2.),Vector3.ONE)
    var beyond := row("0_further","wall",Vector3(0.,0.,3.),Vector3.ONE)
    var ray_a := Vector3.ZERO
    var ray_b := Vector3(0.,0.,4.)
    var one := hit({"boxes":[beyond,equal_box,first]},ray_a,ray_b)
    var two := hit({"boxes":[first,equal_box,beyond]},ray_a,ray_b)
    expect(one==two and one.get("id")=="a" and one.get("distance")==1.5,
        "Same nearest owner under permutation including coincident panels")
    expect(hit({"boxes":[first,first]},ray_a,ray_b).state==Q.State.INVALID,"Duplicate IDs invalid even with a plausible hit")
    expect(hit({"boxes":[first,row("bad","wrong",Vector3.ZERO,Vector3.ONE)]},ray_a,ray_b).state==Q.State.INVALID,
        "Unknown role invalid even after a hit")
    expect(hit({"boxes":[row("door","door",Vector3.ZERO,Vector3(0.,1.,1.))]},ray_a,ray_b,true).state==Q.State.INVALID,
        "Open mode cannot bypass validation of a disabled door")
    expect(hit({"boxes":[row("wrong","wall",Vector3(NAN,0.,0.),Vector3.ONE)]},ray_a,ray_b).state==Q.State.INVALID,
        "Nonfinite descriptor invalid")
    expect(hit({},ray_a,ray_b).state==Q.State.INVALID and hit({"boxes":[]},ray_a,ray_b).state==Q.State.INVALID,
        "Missing and empty plan differ from a known aperture miss")
    expect(hit(bounds,Vector3(INF,0.,0.),ray_b).state==Q.State.INVALID,"Nonfinite endpoint rejected")
    expect(Q.query(bounds,ray_a,ray_b,Transform3D(Basis.from_scale(Vector3(2.,1.,1.)),Vector3.ZERO)).state==Q.State.INVALID,
        "Non-rigid parent pose refused")
    var oversized := []
    oversized.resize(Q.MAX_PANELS+1)
    expect(hit({"boxes":oversized},ray_a,ray_b).state==Q.State.INVALID,"Bounded panel budget")
    print("Structure panel obstruction: failures=",failures,"; pure compiled apertures and deterministic canonical panel")
    quit(int(failures>0))
