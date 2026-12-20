extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const DT := 1./60.
var errors := 0

func check(ok: bool, why: String) -> void:
	if not ok:
		errors+=1
		printerr(why)

func _initialize() -> void:
	run.call_deferred()

func turn_input(field, radians: float) -> void:
	var viewport_center := root.get_visible_rect().size * .5
	field.orders.look(Vector2(-radians/.004,0))
	field.orders.camera_step(0.)
	field.orders.drive(Vector2.ZERO,viewport_center,false)

func run() -> void:
	var field = FIELD.instantiate()
	field.map_seed=81210
	field.map_size="small"
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.paused=false
	var unit: TacticalUnit
	for member: TacticalUnit in field.units:
		if member.team==0 and member.kind=="infantry" and member.deployed():
			unit=member
			break
	if not unit:
		quit(2)
		return
	var visual=unit.presentation
	if OS.get_environment("FIELD_PORTABLE")=="1":
		check(not visual.motion,"Portable rigs must not opt into detailed pivot IK")
		var original:=unit.transform
		visual.advance(Vector3.ZERO,DT)
		check(unit.transform==original,"Portable presentation cannot move the physics body")
		field.free()
		quit(int(errors>0))
		return
	if not visual.motion:
		printerr("No detailed native rig")
		field.free()
		quit(2)
		return
	visual.player.active=true
	field.camera.global_position=unit.position+Vector3(0.,3.,-7.)
	for i in 80:
		visual.advance(Vector3.ZERO,DT)
	field.hud.select_all(unit)
	field.orders.toggle()
	if field.orders.actor!=unit or not field.orders.first_person:
		quit(2)
		return
	field.orders.yaw=visual.rotation.y
	turn_input(field,PI*.62)
	var feet = visual.motion.feet
	var rig: Skeleton3D=visual.motion.rig
	var prior: Array[Vector3]=[Vector3.INF,Vector3.INF]
	var sum_min:=0.
	var no_support:=0
	var turns:=0
	var original:=unit.transform
	var largest_hop:=0.
	var handoff_landed:=false
	var raised_feet: Array[bool]=[false,false]
	var previous_yaw: float=visual.rotation.y
	for i in 100:
		if i==27:
			turn_input(field,-PI*.84)
		if i==51:
			var old_swing: int=feet.pivot.swing
			field.orders.leave()
			field.camera.global_position=unit.position+Vector3(0.,3.,-7.)
			check(not field.orders.actor and unit in field.selected and old_swing>=0,
				"Normal FPS return must restore original selected operator mid-step.")
			visual.advance(Vector3.ZERO,DT)
			check(feet.pivot.swing==old_swing,"Returning to RTS restarted foot phase.")
			handoff_landed=true
		else:
			visual.advance(Vector3.ZERO,DT)
		var deltas: Array[float]=[]
		var heights: Array[float]=[]
		for f in 2:
			var world:=rig.to_global(rig.get_bone_global_pose(feet.legs[f][2]).origin)
			deltas.append(Vector2(world.x-prior[f].x,world.z-prior[f].z).length() if prior[f].is_finite() else 0.)
			heights.append(world.y-field.terrain_height_at(world))
			prior[f]=world
			raised_feet[f]=raised_feet[f] or heights[-1]>.205
		var yaw: float=visual.rotation.y
		if absf(angle_difference(previous_yaw,yaw))>.016:
			turns+=1
			sum_min+=minf(deltas[0],deltas[1])
			largest_hop=maxf(largest_hop,maxf(deltas[0],deltas[1]))
			if minf(deltas[0],deltas[1])>.008:
				no_support+=1
			if "--trace" in OS.get_cmdline_user_args():
				print(i," yaw=",yaw," d=",deltas," y=",heights)
		previous_yaw=yaw
	check(turns>=40 and raised_feet[0] and raised_feet[1],"Real opposite turns must produce distinct left and right contact swings.")
	check(largest_hop<.083 and sum_min<.012 and no_support<=1,"Grounded turn cannot skid or snap either ankle.")
	check(handoff_landed and feet.pivot.swing==-1 and unit.transform==original,
		"Swing should finish back in RTS without moving or rotating physics.")
	for i in rig.get_bone_count():
		check(rig.get_bone_global_pose(i).is_finite(),"A pivot solve produced a non-finite bone.")
	print("PIVOT frames=",turns," support travel=",sum_min," unsupported steps=",no_support,
		" max ankle hop=",largest_hop," authoritative transform unchanged=",unit.transform==original)
	field.free()
	quit(int(errors>0))
