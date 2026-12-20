extends StaticBody3D
## An opt-in one-piece leaf. Visual and collision use the same rigid pivot.
## The caller owns authentication, actor input, persistence and building state.

enum Toggle { INVALID, BLOCKED, OPENED, CLOSED }
const CHARACTER_LAYERS := 2|4
const WORLD_LAYER := 1
const MAX_SAMPLES := 160
const SAMPLE_TRAVEL := .04
const CHECK_MARGIN := .002
const MAX_DIMENSION := 5.0

var is_open := true
var _open_yaw: float
var _closed_yaw: float
var _authored_arc: float
var _leaf_layer: int
var _mesh_bounds: AABB
var _radius: float
var _visual: MeshInstance3D
var _collider: CollisionShape3D

static func build(leaf_mesh: Mesh, hinge: Vector3, open_yaw: float, closed_yaw: float,
        layer: int = WORLD_LAYER) -> StaticBody3D:
    if not is_instance_valid(leaf_mesh) or leaf_mesh.get_surface_count()<1 or not hinge.is_finite()         or not is_finite(open_yaw) or not is_finite(closed_yaw) or not _valid_layer(layer):
        return null
    var bounds := leaf_mesh.get_aabb()
    if not bounds.is_finite() or minf(bounds.size.x,minf(bounds.size.y,bounds.size.z))<.005         or maxf(bounds.size.x,maxf(bounds.size.y,bounds.size.z))>MAX_DIMENSION:
        return null
    # Hinge must be near the leaf AABB, not a distant revolving lever.
    if not bounds.grow(.30).has_point(Vector3.ZERO):
        return null
    var raw_arc := closed_yaw-open_yaw
    if not is_finite(raw_arc) or absf(raw_arc)<.05 or absf(raw_arc)>PI+.000001:
        return null
    var open := wrapf(open_yaw,-PI,PI)
    var arc := clampf(raw_arc,-PI,PI)
    var h = StaticBody3D.new()
    h.set_script(load("res://src/tactical/generation/structure_hinged_leaf.gd"))
    h.name = "StructureHingedLeaf"
    h.position = hinge
    h.rotation.y = open
    h.collision_layer = layer
    h.collision_mask = 0
    h._open_yaw = open
    h._closed_yaw = open+arc
    h._authored_arc = arc
    h._leaf_layer = layer
    h._mesh_bounds = bounds
    var extent := Vector2(maxf(absf(bounds.position.x),absf(bounds.end.x)),
        maxf(absf(bounds.position.z),absf(bounds.end.z)))
    h._radius = extent.length()
    h._visual = MeshInstance3D.new()
    h._visual.name = "LeafVisual"
    h._visual.mesh = leaf_mesh
    h.add_child(h._visual)
    var box := BoxShape3D.new()
    box.size = bounds.size
    h._collider = CollisionShape3D.new()
    h._collider.name = "LeafCollider"
    h._collider.shape = box
    h._collider.position = bounds.get_center()
    h.add_child(h._collider)
    return h

## Call from physics only. Blocked/invalid preserve both pose and is_open.
## Queries are limited to the stock character layers, never the building/floor.
func try_toggle(occupied_layers: int = CHARACTER_LAYERS) -> Toggle:
    var result := _inspect_toggle(occupied_layers)
    if result in [Toggle.OPENED,Toggle.CLOSED]:
        _commit_toggle()
    return result


## Validate both sweeps before changing either sibling. No await or user
## callback is allowed between the checks and the shared state change.
static func try_toggle_pair(a: StaticBody3D, b: StaticBody3D,
        occupied_layers: int = CHARACTER_LAYERS) -> Toggle:
    if not is_instance_valid(a) or not is_instance_valid(b) or a==b             or not a.is_inside_tree() or not b.is_inside_tree()             or a.get_parent()!=b.get_parent() or a.collision_layer!=b.collision_layer             or not a.get_script() or not b.get_script()             or a.get_script().resource_path!="res://src/tactical/generation/structure_hinged_leaf.gd"             or b.get_script()!=a.get_script() or a.is_open!=b.is_open:
        return Toggle.INVALID
    var first: int = a._inspect_toggle(occupied_layers)
    var second: int = b._inspect_toggle(occupied_layers)
    if first==Toggle.INVALID or second==Toggle.INVALID:
        return Toggle.INVALID
    if first==Toggle.BLOCKED or second==Toggle.BLOCKED:
        return Toggle.BLOCKED
    if first!=second:
        return Toggle.INVALID
    a._commit_toggle()
    b._commit_toggle()
    return first as Toggle


func _inspect_toggle(occupied_layers: int) -> Toggle:
    if not Engine.is_in_physics_frame() or not is_inside_tree() or is_queued_for_deletion()         or occupied_layers<=0 or (occupied_layers&CHARACTER_LAYERS)!=occupied_layers         or collision_layer!=_leaf_layer or not _valid_layer(_leaf_layer) or not _valid_leaf_pose():
        return Toggle.INVALID
    var parent := get_parent_node_3d()
    var frame := parent.global_transform if parent and not top_level else Transform3D.IDENTITY
    if not _rigid(frame):
        return Toggle.INVALID
    var begin := _open_yaw if is_open else _closed_yaw
    # Reverse exactly the authored route, especially signed half turns.
    var arc := _authored_arc if is_open else -_authored_arc
    var steps := maxi(1,ceili(absf(arc)*_radius/SAMPLE_TRAVEL))
    if steps>MAX_SAMPLES:
        return Toggle.INVALID
    # The furthest planar corner can move at most this chord from a sample
    # halfway to its neighbour. Inflating local X/Z by the bound encloses
    # every unsampled intermediate pose without probing existing world masks.
    var padding := 2.*_radius*sin(absf(arc)/(4.*steps))+CHECK_MARGIN
    var padded := BoxShape3D.new()
    padded.size = _mesh_bounds.size+Vector3(padding*2.,0.,padding*2.)
    var query := PhysicsShapeQueryParameters3D.new()
    query.shape = padded
    query.collision_mask = occupied_layers
    query.exclude = [get_rid()]
    query.collide_with_areas = false
    var space := get_world_3d().direct_space_state
    for step in steps+1:
        var at := begin+arc*float(step)/steps
        var transform_at := frame*Transform3D(Basis(Vector3.UP,at),position)
        query.transform = transform_at.translated_local(_mesh_bounds.get_center())
        if not space.intersect_shape(query,1).is_empty():
            return Toggle.BLOCKED
    return Toggle.CLOSED if is_open else Toggle.OPENED


func _commit_toggle() -> void:
    # A single node transform changes leaf visual and plate together.
    basis = Basis(Vector3.UP,_closed_yaw if is_open else _open_yaw)
    is_open = not is_open

func _valid_leaf_pose() -> bool:
    if not is_instance_valid(_visual) or not is_instance_valid(_collider) or _collider.disabled         or _visual.get_parent()!=self or _collider.get_parent()!=self         or not is_instance_valid(_visual.mesh) or not _visual.mesh.get_aabb().is_equal_approx(_mesh_bounds)         or not _visual.transform.is_equal_approx(Transform3D.IDENTITY)         or not _collider.transform.is_equal_approx(Transform3D(Basis.IDENTITY,_mesh_bounds.get_center()))         or not position.is_finite() or not _collider.shape is BoxShape3D:
        return false
    var box := _collider.shape as BoxShape3D
    return box.size.is_equal_approx(_mesh_bounds.size) and basis.is_equal_approx(
        Basis(Vector3.UP,_open_yaw if is_open else _closed_yaw))

static func _rigid(frame: Transform3D) -> bool:
    return frame.is_finite() and frame.basis.is_equal_approx(frame.basis.orthonormalized()) and absf(frame.basis.determinant()-1.)<.0001


static func _valid_layer(layer: int) -> bool:
    return layer>0 and layer<=0x80000000 and (layer&(layer-1))==0 and (layer&CHARACTER_LAYERS)==0
