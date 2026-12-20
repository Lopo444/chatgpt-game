extends RefCounted
## After mixer_applied, solve in skeleton space. World-space contacts use the
## same interpolated surface as movement, including recently refined triangles.
var rig: Skeleton3D
var hips: int
var legs: Array[PackedInt32Array] = []
var previous := [Vector3.INF,Vector3.INF]
var locks := [Vector3.INF,Vector3.INF]
var normals := [Vector3.UP,Vector3.UP]
var pelvis := 0.
var influence := 0.
var origin := Vector3.INF
var samples := 0
const AdaptiveContact := preload("res://src/tactical/adaptive_foot_contact.gd")
var adaptive_contacts := false
const PivotStep := preload("res://src/tactical/operator_pivot_step.gd")
var pivot := PivotStep.new()
var solved := [Vector3.INF,Vector3.INF]

func _init(skeleton: Skeleton3D) -> void:
    rig = skeleton
    adaptive_contacts = AdaptiveContact.FLAG in OS.get_cmdline_user_args()
    hips = rig.find_bone("mixamorig_Hips")
    for side in ["Left","Right"]:
        var chain := PackedInt32Array()
        for bone in ["UpLeg","Leg","Foot","ToeBase"]:
            chain.append(rig.find_bone("mixamorig_"+side+bone))
        if not chain.has(-1):
            legs.append(chain)

func clear_contacts() -> void:
    previous.fill(Vector3.INF)
    locks.fill(Vector3.INF)
    solved.fill(Vector3.INF)
    pivot.clear()

func release() -> void:
    influence = 0.
    origin = Vector3.INF
    clear_contacts()
    normals.fill(Vector3.UP)

# Phase 4 clips key rotations and hip translation, not scale. Writing a full
# skeleton-space pose back through a bent parent decomposes its basis again
# every sample. That feeds tiny scale errors into the next solve and stretches
# the skin. Only author the parent-relative quaternion, never length or scale.
static func orient(s: Skeleton3D, bone: int, target: Basis) -> void:
    if not target.is_finite() or target.determinant()<=.000001:
        return
    var rotation := target.get_rotation_quaternion()
    var parent := s.get_bone_parent(bone)
    if parent>=0:
        var basis := s.get_bone_global_pose(parent).basis
        if not basis.is_finite() or basis.determinant()<=.000001:
            return
        rotation = basis.get_rotation_quaternion().inverse()*rotation
    if rotation.is_finite() and rotation.length_squared()>.000001:
        s.set_bone_pose_rotation(bone,rotation.normalized())

# Law of cosines with reach limited to the original two segment lengths.
static func solve(s: Skeleton3D, upper: int, joint: int, tip: int, point: Vector3, pole := Vector3.ZERO) -> void:
    var root := s.get_bone_global_pose(upper)
    var middle := s.get_bone_global_pose(joint)
    var end := s.get_bone_global_pose(tip).origin
    if not root.is_finite() or not middle.is_finite() or not end.is_finite() or not point.is_finite() or not pole.is_finite():
        return
    var first := root.origin.distance_to(middle.origin)
    var second := middle.origin.distance_to(end)
    var reach := point-root.origin
    if reach.length_squared()<.000001 or minf(first,second)<.003:
        return
    var axis := reach.normalized()
    var d := clampf(reach.length(),absf(first-second)+.002,first+second-.001)
    var bend := (middle.origin-root.origin).slide(axis)
    if not pole.is_zero_approx():
        bend += pole.slide(axis)*.09
    if bend.is_zero_approx():
        return
    var along := (d*d+first*first-second*second)/(2*d)
    var desired := axis*along+bend.normalized()*sqrt(maxf(0.,first*first-along*along))
    root.basis = Basis(Quaternion((middle.origin-root.origin).normalized(),desired.normalized()))*root.basis
    orient(s,upper,root.basis)
    middle = s.get_bone_global_pose(joint)
    end = s.get_bone_global_pose(tip).origin
    var to_tip := root.origin+axis*d-middle.origin
    middle.basis = Basis(Quaternion((end-middle.origin).normalized(),to_tip.normalized()))*middle.basis
    orient(s,joint,middle.basis)

func plant(field, dt: float, speed: float, weight: float, lateral: float, forward: float, yaw_delta: float, standing: bool) -> void:
    if legs.size()!=2 or hips<0 or not field or not field.has_method("terrain_height_at"):
        return
    var frame := rig.global_transform
    var reset := origin.distance_squared_to(frame.origin)>1. or dt>.18
    if reset:
        release()
    origin = frame.origin
    var blend := 1. if reset else 1.-exp(-dt*23.)
    influence = lerpf(influence,weight,blend)
    if influence<.005:
        release()
        return
    samples += 1
    var available := standing and speed<=.10 and weight>.01
    var was_stepping := pivot.swing>=0
    var turning := absf(yaw_delta)>dt*.55
    if was_stepping or turning:
        pivot.advance(dt,yaw_delta,available,solved)
    var tracking := available and (turning or was_stepping)
    if not tracking and (solved[0] as Vector3).is_finite():
        solved.fill(Vector3.INF)
        pivot.clear()
    var inv := frame.affine_inverse()
    var targets: Array[Vector3] = []
    var rotations: Array[Quaternion] = []
    var adjustment := .15
    var ground: float = field.terrain_height_at(origin)
    for i in 2:
        var chain := legs[i]
        var ankle := rig.get_bone_global_pose(chain[2]).origin
        var toe := rig.get_bone_global_pose(chain[3]).origin
        var gap := minf(ankle.y-.138,toe.y-.029)
        var contact := 1.-smoothstep(.009,.065,gap)
        # A swinging boot can still skim the ground at the start of toe-off.
        var last: Vector3 = previous[i]
        if last.is_finite() and speed>.1:
            contact *= 1.-smoothstep(.05,.65,(ankle.z-last.z)/maxf(.001,dt))
        previous[i] = ankle
        var stride := clampf(ankle.z,-.36,.36)
        var goal := ankle
        # Redirect the sagittal stride into the travel plane. Preserve stance width.
        goal.x += lateral*stride*.78
        goal.z += (forward-1.)*stride*.76
        var world := frame*goal
        var swing_lift := 0.
        var stepping := pivot.swing>=0
        var swinging := pivot.swing==i
        var arc := pivot.phase() if stepping else 0.
        if swinging:
            var progress := smoothstep(0.,1.,arc)
            world.x = lerpf(pivot.from.x,world.x,progress)
            world.z = lerpf(pivot.from.z,world.z,progress)
            var envelope := sin(PI*arc)
            swing_lift = PivotStep.HEIGHT*envelope*envelope
            contact *= 1.-envelope
        var anchor: Vector3 = locks[i]
        if weight<=0. or contact<.38 or speed>4.8 or anchor.distance_squared_to(world)>.085:
            anchor = Vector3.INF
        if weight>0. and not anchor.is_finite() and contact>.79 and speed<=4.8:
            anchor = world
        if stepping:
            anchor = Vector3.INF if swinging else pivot.support
        locks[i] = anchor
        if anchor.is_finite():
            var offset := anchor-world
            offset.y = 0.
            world += offset.limit_length(.34 if stepping else .145)*(1. if stepping else contact)
        var floor_y: float = field.terrain_height_at(world)
        # Shorten the downhill step before the leg runs out of reach on a rim.
        var shorten := smoothstep(.14,.47,ground-floor_y)
        if shorten>0.:
            var hip := frame*rig.get_bone_global_pose(chain[0]).origin
            world.x = lerpf(world.x,hip.x,.46*shorten)
            world.z = lerpf(world.z,hip.z,.46*shorten)
            floor_y = field.terrain_height_at(world)
        var run := .12
        var slope := AdaptiveContact.normal(field,world,floor_y) if adaptive_contacts and contact>.43 else Vector3(floor_y-field.terrain_height_at(world+Vector3.RIGHT*run),run,floor_y-field.terrain_height_at(world+Vector3.BACK*run)).normalized()
        normals[i] = (normals[i] as Vector3).slerp(slope,blend).normalized()
        var rotation := Quaternion(Vector3.UP,(inv.basis*normals[i]).normalized())
        var w := influence*contact*minf(1.,.58/maxf(.001,rotation.get_angle()))
        rotation = Quaternion.IDENTITY.slerp(rotation,w)
        rotations.append(rotation)
        var foot_span := frame.basis*(rotation*(toe-ankle))
        var toe_y: float = field.terrain_height_at(world+foot_span)
        var lift := maxf(.0,gap-.008)*(1.-contact)
        world.y = maxf(floor_y+.138,toe_y+.029-foot_span.y)+lift+swing_lift
        var local := inv*world
        # Lower the pelvis when the downhill leg would have to stretch.
        var thigh := rig.get_bone_global_pose(chain[0]).origin
        var knee := rig.get_bone_global_pose(chain[1]).origin
        var reach := thigh.distance_to(knee)+knee.distance_to(ankle)-.006
        var flat := Vector2(local.x-thigh.x,local.z-thigh.z)
        adjustment = minf(adjustment,local.y+sqrt(maxf(0.,reach*reach-flat.length_squared()))-thigh.y)
        targets.append(local)
    var drop := clampf(minf(ground-origin.y,adjustment),-.31,.12)
    pelvis = lerpf(pelvis,drop,maxf(blend,.82) if drop<pelvis else blend)
    var offset := Vector3.UP*pelvis*influence
    var parent := rig.get_bone_parent(hips)
    if parent>=0:
        offset = rig.get_bone_global_pose(parent).basis.inverse()*offset
    if offset.is_finite():
        rig.set_bone_pose_position(hips,rig.get_bone_pose_position(hips)+offset)
    for i in 2:
        var chain := legs[i]
        var foot := rig.get_bone_global_pose(chain[2])
        var target := foot.origin.lerp(targets[i],influence)
        solve(rig,chain[0],chain[1],chain[2],target,Vector3.BACK)
        orient(rig,chain[2],Basis(rotations[i])*foot.basis)
        if tracking:
            solved[i] = frame*rig.get_bone_global_pose(chain[2]).origin
