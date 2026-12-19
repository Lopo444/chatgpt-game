extends RefCounted
## Pure geometry for one authored building. No scene tree or physics mask.
## A future opt-in caller may replace its canonical obstacle's analytic shape
## with this single result, not add panel obstacles or a second impact handler.
## INVALID means use existing conservative fallback; MISS means a validated
## open segment. Never conflate them, and keep ordinary nav boxes independent.

enum State { INVALID, MISS, HIT }
const MAX_PANELS := 96
const MAX_LOCAL_EXTENT := 64.
const KNOWN_ROLES := ["wall","door","floor","ceiling","prop"]

const TIE_METRES := .00001
const FRAME_EPSILON := .0001

## Read-only input: plan.boxes is an array of unique {id, role, center, size}
## rows in one building-local frame. The pose must be finite, rigid and
## right-handed. Result distances are metres along [world_from, world_to].
static func query(plan: Dictionary, world_from: Vector3, world_to: Vector3,
        world_from_local: Transform3D, doors_open := false) -> Dictionary:
    if not world_from.is_finite() or not world_to.is_finite() or not _rigid(world_from_local):
        return {"state":State.INVALID}
    var boxes: Variant = plan.get("boxes")
    if not boxes is Array or boxes.is_empty() or boxes.size()>MAX_PANELS:
        return {"state":State.INVALID}
    var back := world_from_local.basis.transposed()
    var start := back*(world_from-world_from_local.origin)
    var finish := back*(world_to-world_from_local.origin)
    var delta := finish-start
    var length := world_from.distance_to(world_to)
    if not start.is_finite() or not finish.is_finite() or not delta.is_finite() or not is_finite(length):
        return {"state":State.INVALID}
    var ids := {}
    var hits: Array[Dictionary] = []
    var nearest := INF
    for row in boxes:
        if not row is Dictionary:
            return {"state":State.INVALID}
        var id: Variant = row.get("id")
        var role: Variant = row.get("role")
        var center: Variant = row.get("center")
        var size: Variant = row.get("size")
        if (not id is String and not id is StringName) or String(id).is_empty()             or ids.has(String(id)) or role not in KNOWN_ROLES or not center is Vector3 or not size is Vector3:
            return {"state":State.INVALID}
        if not center.is_finite() or not size.is_finite() or minf(size.x,minf(size.y,size.z))<=0.:
            return {"state":State.INVALID}
        var local_limit: Vector3 = center.abs()+size*.5
        if maxf(local_limit.x,maxf(local_limit.y,local_limit.z))>MAX_LOCAL_EXTENT:
            return {"state":State.INVALID}
        ids[String(id)] = true
        # A disabled door is still validated above; bad authored data fails
        # closed regardless of which portions this particular segment hits.
        if doors_open and role=="door":
            continue
        var half: Vector3 = size*.5
        var fraction := _entry(start,delta,center-half,center+half)
        if not is_finite(fraction):
            continue
        var distance := fraction*length
        hits.append({"id":String(id),"role":String(role),"fraction":fraction,"distance":distance})
        nearest = minf(nearest,distance)
    if hits.is_empty():
        return {"state":State.MISS}
    # Exact minima establish the tie range first so arbitrarily ordered
    # overlapping/touching panels cannot produce an order-dependent result.
    var chosen: Dictionary = {}
    for hit in hits:
        if hit.distance<=nearest+TIE_METRES and (chosen.is_empty() or hit.id<chosen.id):
            chosen = hit
    chosen.state = State.HIT
    chosen.local_point = start+chosen.fraction*delta
    chosen.point = world_from.lerp(world_to,chosen.fraction)
    return chosen

static func _rigid(pose: Transform3D) -> bool:
    if not pose.is_finite():
        return false
    var b := pose.basis
    return absf(b.determinant()-1.)<FRAME_EPSILON         and absf(b.x.length_squared()-1.)<FRAME_EPSILON         and absf(b.y.length_squared()-1.)<FRAME_EPSILON         and absf(b.z.length_squared()-1.)<FRAME_EPSILON         and absf(b.x.dot(b.y))<FRAME_EPSILON and absf(b.y.dot(b.z))<FRAME_EPSILON         and absf(b.z.dot(b.x))<FRAME_EPSILON

## Closed slabs. A start already inside/on the panel is distance zero.
## An endpoint touch counts; a parallel outside axis cannot enter the panel.
static func _entry(start: Vector3, delta: Vector3, lo: Vector3, hi: Vector3) -> float:
    var enter := 0.
    var leave := 1.
    for axis in 3:
        if delta[axis]==0.:
            if start[axis]<lo[axis] or start[axis]>hi[axis]:
                return INF
            continue
        var t0 := (lo[axis]-start[axis])/delta[axis]
        var t1 := (hi[axis]-start[axis])/delta[axis]
        enter = maxf(enter,minf(t0,t1))
        leave = minf(leave,maxf(t0,t1))
        if enter>leave:
            return INF
    return enter
