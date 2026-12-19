extends RefCounted
## Signed Grade C furniture profile in metres from the authored finished floor.
## Only substantial parts. No visual, garrison, optical, or save data.
const FLAG := "--grade-c-furniture-collision"
const DIGEST := "7260f6cfd42422fda2d2d48eb4048506aa63620d73afbf7bf678db2c08296ff0"
const LOT := Vector3(6.169789,6.783001,7.068204)
const CLEAR_HALF_WIDTH := .70

static func requested() -> bool:
    return FLAG in OS.get_cmdline_user_args()

static func descriptors(size: Vector3, art_digest: String, floor_y: float) -> Array[Dictionary]:
    if art_digest!=DIGEST or not size.is_finite() or not size.is_equal_approx(LOT) \
            or not is_finite(floor_y) or absf(floor_y)>.20:
        return []
    var left := -size.x*.5+.24
    var right := size.x*.5-.24
    var rear := size.z*.5-.24
    var primary_z := rear*.03
    var corner_start := primary_z+2.92*.5+.001
    var corner_end := rear-.36-.67*.5-.001
    var pieces: Array[Dictionary] = []
    _counter(pieces,"main",left+.32,-primary_z,.64,2.92)
    _counter(pieces,"return",left+.99,-(rear-.36),1.98,.67)
    _counter(pieces,"elbow",left+.32,-(corner_start+corner_end)*.5,.64,corner_end-corner_start,true)
    var tx := right-1.
    _add(pieces,"table_top",Vector3(tx,.80,.87),Vector3(.88,.068,1.45))
    _add(pieces,"table_apron",Vector3(tx,.693,.87),Vector3(.76,.16,1.33))
    for i in 4:
        var x := tx+.32*(-1. if i%2==0 else 1.)
        var z := .87+.58*(-1. if i<2 else 1.)
        _add(pieces,"table_leg_%d"%i,Vector3(x,.35,z),Vector3(.102,.70,.095))
    var hx := right-.82
    var hz := -(rear-.19)
    for i in 2:
        _add(pieces,"hearth_cheek_%d"%i,Vector3(hx+.548*(-1. if i==0 else 1.),.69,hz),Vector3(.28,1.38,.48))
    _add(pieces,"hearth_lintel",Vector3(hx,1.365,hz+.035),Vector3(1.38,.24,.47))
    _add(pieces,"hearth_mantel",Vector3(hx,1.53,hz+.052),Vector3(1.52,.11,.51))
    if pieces.size()!=16:
        return []
    for piece in pieces:
        var pos: Vector3 = piece.center
        var half: Vector3 = piece.size*.5
        if not pos.is_finite() or not half.is_finite() or minf(half.x,minf(half.y,half.z))<=0. \
                or absf(pos.x)-half.x<CLEAR_HALF_WIDTH or absf(pos.x)+half.x>size.x*.5 \
                or absf(pos.z)+half.z>size.z*.5 or pos.y-half.y<-.0001 or pos.y+half.y+floor_y>size.y:
            return []
    return pieces

static func _counter(pieces: Array[Dictionary], id: String, x: float, z: float,
        w: float, d: float, elbow := false) -> void:
    _add(pieces,"counter_"+id,Vector3(x,.428,z),Vector3(w,.84,d))
    _add(pieces,"counter_"+id+"_top",Vector3(x,.898,z),Vector3(w+.025,.075,d+(0. if elbow else .025)))

static func _add(pieces: Array[Dictionary], id: String, center: Vector3, size: Vector3) -> void:
    pieces.append({"id":"grade_c_prop:"+id,"role":"prop","center":center,"size":size})
