extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const DT := 1./60.
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		errors+=1
		printerr(why)

func run() -> void:
	var f=FIELD.instantiate()
	f.map_seed=81210
	f.map_size="small"
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	f.paused=false
	var unit: TacticalUnit=f.units.filter(func(u): return u.team==0 and u.kind=="infantry" and u.deployed())[0]
	f.hud.select_all(unit)
	var original: Transform3D=f.camera.global_transform
	var body:=unit.transform
	var o=f.orders
	o.toggle()
	check(o.actor==unit and o.first_person,"Use real Quick Battle possession path.")
	var standing: float=o.eye_height
	o.command(KEY_CTRL)
	var target: float=unit.kit.eye_height()
	check(target<standing,"Real crouch key must lower stance.")
	var before:=standing
	var baseline:=standing
	var previous_speed:=0.
	var previous_baseline:=0.
	var kick:=0.
	var stock_kick:=0.
	for i in 60:
		o.camera_step(DT)
		var y: float=o.eye_height
		var speed: float=(y-before)/DT
		kick=maxf(kick,absf(speed-previous_speed))
		previous_speed=speed
		before=y
		var old:=move_toward(baseline,target,DT*3.7)
		var old_speed: float=(old-baseline)/DT
		stock_kick=maxf(stock_kick,absf(old_speed-previous_baseline))
		baseline=old
		previous_baseline=old_speed
		check(y>=target and y<=standing,"Crouch camera should remain bounded.")
	check(kick<stock_kick*.60 and absf(o.eye_height-target)<.003,"Crouch settles without stock's sharp vertical velocity jump.")
	o.eye_height=standing
	o.eye_velocity=0.
	for i in 12:
		o.camera_step(DT)
	var y60: float=o.eye_height
	o.eye_height=standing
	o.eye_velocity=0.
	for i in 6:
		o.camera_step(2.*DT)
	check(absf(o.eye_height-y60)<.0001,"30 and 60 FPS agree for the same stance timeline.")
	var frozen: float=o.eye_height
	var freeze_velocity: float=o.eye_velocity
	o.camera_step(0.)
	check(o.eye_height==frozen and o.eye_velocity==freeze_velocity,"Zero step cannot advance presentation.")
	o.command(KEY_Z)
	for i in 5:
		o.camera_step(DT)
	var open: float=o.eye_height
	unit.set_posture(0)
	for i in 60:
		o.camera_step(DT)
	check(open<y60 and absf(o.eye_height-standing)<.003,"Rapid prone-to-standing reversal settles back.")
	o.leave()
	check(f.camera.global_transform.is_equal_approx(original) and unit.transform==body,"RTS camera and authoritative body are unchanged.")
	print("Eye velocity jump: ",stock_kick," -> ",kick)
	f.free()
	quit(int(errors>0))
