extends SceneTree
const ADAPTIVE := preload("res://src/tactical/adaptive_foot_contact.gd")
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const TERRAIN := preload("res://tests/terrain_fixture.gd")
const DT := 1./60.
var failed := 0

class Probe extends RefCounted:
	var mode := 0
	var calls := 0
	func terrain_height_at(p: Vector3) -> float:
		calls+=1
		match mode:
			1: return .42*p.x-.32*p.z
			2: return .18 if p.x>.04 else 0.
			3: return .18 if p.z<-.04 else 0.
			4: return INF
		return 0.

func check(ok: bool, message: String) -> void:
	if not ok:
		failed+=1
		printerr(message)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var enabled := ADAPTIVE.FLAG in OS.get_cmdline_user_args()
	var probe := Probe.new()
	var n := ADAPTIVE.normal(probe,Vector3.ZERO,0.)
	check(n==Vector3.UP and probe.calls==2,"Flat ground keeps the stock two samples.")
	probe.mode=1
	probe.calls=0
	n=ADAPTIVE.normal(probe,Vector3.ZERO,0.)
	check(n.is_equal_approx(Vector3(-.42,1.,.32).normalized()) and probe.calls==4,"A smooth slope retains its signed grade.")
	probe.mode=2
	n=ADAPTIVE.normal(probe,Vector3.ZERO,0.)
	check(n==Vector3.UP,"A boot by a ledge must not tilt up the discontinuity.")
	probe.mode=3
	n=ADAPTIVE.normal(probe,Vector3.ZERO,0.)
	check(n==Vector3.UP,"A ledge behind the boot leaves the valid side stable.")
	probe.mode=4
	check(ADAPTIVE.normal(probe,Vector3.ZERO,0.)==Vector3.UP,"An invalid ground sample remains finite.")
	var field = FIELD.instantiate()
	field.map_size="small"
	field.map_seed=81210
	field.strategic_region_metadata=""
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	var unit: TacticalUnit
	for actor: TacticalUnit in field.units:
		if actor.team==0 and actor.kind=="infantry" and actor.deployed() and actor.presentation and actor.presentation.motion:
			unit=actor
			break
	if not unit:
		check(false,"A real detailed operator must be available.")
		field.free()
		quit(1)
		return
	var motion = unit.presentation.motion
	var rig: Skeleton3D = motion.rig
	check(motion.feet.adaptive_contacts==enabled,"Runtime gate must follow explicit flag.")
	var center := TERRAIN.soil_lane(field)
	field.camera.position=center+Vector3.UP*3.
	field.damage.crater(field,center)
	unit.position=center-Vector3.RIGHT*4.
	unit.position.y=field.terrain_height_at(unit.position)+.08
	unit.move_goal=center+Vector3.RIGHT*4.
	unit.possessed=true
	var count := 0
	var sum := 0.
	var peak := 0.
	var scale_drift := 0.
	var y_trace := PackedFloat32Array()
	for i in 360:
		unit.tick(DT,[],field.navigation.grids.infantry,field.obstacles,field.battlefield_half,field)
		var before := unit.position
		y_trace.append(before.y)
		unit.presentation.advance(unit.velocity,DT)
		check(unit.position==before and rig.global_transform.is_finite(),"Pose may not move the actor root.")
		if unit.velocity.length()<.1 and motion.travel<2.:
			continue
		for j in motion.feet.legs.size():
			if not motion.feet.locks[j].is_finite() or absf(before.x-center.x)>2.9:
				continue
			var chain: PackedInt32Array = motion.feet.legs[j]
			var foot := rig.global_transform*rig.get_bone_global_pose(chain[2]).origin
			var toe := rig.global_transform*rig.get_bone_global_pose(chain[3]).origin
			var gap: float = absf(minf(foot.y-field.terrain_height_at(foot)-.138,toe.y-field.terrain_height_at(toe)-.029))
			sum+=gap
			peak=maxf(peak,gap)
			count+=1
			for bone in chain:
				scale_drift=maxf(scale_drift,rig.get_bone_pose_scale(bone).distance_to(rig.get_bone_rest(bone).basis.get_scale()))
	check(count>22 and peak<.12 and scale_drift<.004,"Real boot contacts must stay bounded with no bone scaling.")
	field.camera.position=unit.position+Vector3.UP*130.
	var before_lod: int = motion.feet.samples
	for i in 16:
		unit.presentation.advance(Vector3.ZERO,DT)
	check(motion.feet.samples==before_lod and not motion.close_pose,"Distant RTS view must not do contact work.")
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(y_trace.to_byte_array())
	print("CONTACT ROOT TRACE ",ctx.finish().hex_encode())
	print("Adaptive boot contacts: opt_in=",enabled," locked_samples=",count," mean_gap=",sum/maxi(count,1),
		" peak_gap=",peak," max_scale_change=",scale_drift," failures=",failed)
	field.free()
	await process_frame
	quit(0 if failed==0 else 1)