extends RefCounted
## Packed, creation-time-validated static panels plus native segment tests.
## The published game profile owns this snapshot and rebuilds it on any edit.
const PANEL := preload("res://src/tactical/generation/structure_panel_obstruction.gd")
class PanelGroup extends RefCounted:
    var bounds: AABB
    var panels: Array[AABB] = []

    func add(panel: AABB) -> void:
        bounds = panel if panels.is_empty() else bounds.merge(panel)
        panels.append(panel)

var _groups: Array[PanelGroup] = []
var _inverse := Basis.IDENTITY
var _origin := Vector3.ZERO

static func prepare(plan: Dictionary, pose: Transform3D) -> RefCounted:
    if PANEL.query(plan,pose.origin,pose.origin,pose,true).state==PANEL.State.INVALID:
        return null
    var cache = new()
    cache._inverse = pose.basis.transposed()
    cache._origin = pose.origin
    var by_zone := {}
    for item: Dictionary in plan.boxes:
        if item.role!="door":
            var size: Vector3 = item.size
            var zone: String = item.role
            if item.role=="wall":
                var parts := String(item.id).split(":")
                if parts.size()>=2 and parts[0]=="wall":
                    zone += ":"+parts[1]
            var group: PanelGroup = by_zone.get(zone)
            if group==null:
                group = PanelGroup.new()
                by_zone[zone] = group
                cache._groups.append(group)
            group.add(AABB(item.center-size*.5,size))
    return cache


func fraction(a: Vector3, b: Vector3) -> float:
    var start := _inverse*(a-_origin)
    var finish := _inverse*(b-_origin)
    var delta := finish-start
    var length_squared := delta.length_squared()
    if not is_finite(length_squared) or length_squared<=0.:
        return INF
    var nearest := INF
    for group: PanelGroup in _groups:
        if not group.bounds.has_point(start) and not group.bounds.has_point(finish)                 and group.bounds.intersects_segment(start,finish)==null:
            continue
        for bound: AABB in group.panels:
            var entry := panel_fraction(bound,start,finish,delta,length_squared)
            if entry==0.:
                return 0.
            nearest = minf(nearest,entry)
    return nearest


# Native AABB intersection does the slab work in the engine; retain the
# reference slab if the end lies inside and the native query returns no point.
static func panel_fraction(bound: AABB, start: Vector3, finish: Vector3,
        delta: Vector3, length_squared: float) -> float:
    if bound.has_point(start):
        return 0.
    var point: Variant = bound.intersects_segment(start,finish)
    if point is Vector3:
        return clampf((point-start).dot(delta)/length_squared,0.,1.)
    if bound.has_point(finish):
        return PANEL._entry(start,delta,bound.position,bound.end)
    return INF


static func collider_fraction(node: CollisionShape3D, a: Vector3, b: Vector3) -> float:
    var inverse := node.global_transform.affine_inverse()
    var start := inverse*a
    var finish := inverse*b
    var delta := finish-start
    var length_squared := delta.length_squared()
    if not is_finite(length_squared) or length_squared<=0.:
        return INF
    var dimensions: Vector3 = node.shape.size
    return panel_fraction(AABB(-dimensions*.5,dimensions),start,finish,delta,length_squared)
