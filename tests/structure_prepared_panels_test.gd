extends SceneTree
const RAW := preload("res://src/tactical/generation/structure_panel_obstruction.gd")
const PREPARED := preload("res://src/tactical/generation/structure_prepared_panels.gd")
const STRUCTURE := preload("res://src/tactical/generation/structure_collision_profile.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, what: String) -> void:
    if not ok:
        failures += 1
        printerr(what)

func run() -> void:
    var size := Vector3(12.,7.,10.)
    var plain := STRUCTURE.compile(size,.24,[{"id":"door","kind":"door","face":"front","rect":Rect2(-.8,0.,1.6,2.5)},
        {"id":"window","kind":"window","face":"front","rect":Rect2(2.,1.,1.3,1.8)},
        {"id":"side","kind":"window","face":"left","rect":Rect2(-2.1,.85,1.2,1.8)}],.24,.24,[
        {"id":"table","role":"prop","center":Vector3(1.8,.8,0.),"size":Vector3(1.,.08,1.)}
    ])
    var pose := Transform3D(Basis(Vector3.UP,.77),Vector3(33.,.9,-24.))
    var cache = PREPARED.prepare(plain,pose)
    expect(cache!=null,"Valid authored material plan can be compiled")
    expect(PREPARED.prepare({},pose)==null,"Malformed panel list is refused")
    if cache==null:
        quit(1)
        return
    var prng := RandomNumberGenerator.new()
    prng.seed = 194838
    for i in 800:
        var start := Vector3(prng.randf_range(-8.,8.),prng.randf_range(-.3,7.2),prng.randf_range(-7.,7.))
        var finish := Vector3(prng.randf_range(-8.,8.),prng.randf_range(-.3,7.2),prng.randf_range(-7.,7.))
        verify_pair(cache,plain,pose,pose*start,pose*finish)
    # Both directions, near the sides and tops of a real compiled opening.
    for x: float in [2.45,1.995,2.005,3.295,3.305]:
        for y: float in [.995,1.005,2.795,2.805]:
            verify_pair(cache,plain,pose,pose*Vector3(x,y,6.),pose*Vector3(x,y,4.2))
            verify_pair(cache,plain,pose,pose*Vector3(x,y,4.2),pose*Vector3(x,y,6.))
    print("Prepared panel equivalence: 840 segments, failures=",failures)
    quit(int(failures>0))

func verify_pair(cache, plan: Dictionary, pose: Transform3D, a: Vector3, b: Vector3) -> void:
    var proof := RAW.query(plan,a,b,pose,true)
    var fast: float = cache.fraction(a,b)
    expect(is_finite(fast)==(proof.state==RAW.State.HIT),"Cached and reference hit/miss coincide")
    if is_finite(fast) and proof.state==RAW.State.HIT:
        expect(absf(fast*a.distance_to(b)-proof.distance)<.0002,"Prepared nearest hit agrees within 0.2 mm @%s to %s, fast=%s ref=%s"%[pose.affine_inverse()*a,pose.affine_inverse()*b,fast*a.distance_to(b),proof.distance])
