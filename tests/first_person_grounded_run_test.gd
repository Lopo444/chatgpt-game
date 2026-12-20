extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ARMS := preload("res://src/tactical/arm_view.gd")
const DT := 1./60.
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		errors+=1
		printerr(why)

func key(k: Key, pressed: bool) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode=k
	ev.pressed=pressed
	return ev

func run() -> void:
	var f=FIELD.instantiate()
	f.map_size="small"
	f.map_seed=81210
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	f.paused=false
	var actor: TacticalUnit=f.units.filter(func(u): return u.team==0 and u.kind=="infantry" and u.deployed())[0]
	check(actor.direct_leg_pace(DT)==1.,"RTS movement is not capped by the local run.")
	f.hud.select_all(actor)
	f.orders.toggle()
	var view=f.orders.view
	check(view is ARMS and view.assembly!=null,"Native first-person assembly required.")
	if not view is ARMS:
		f.free()
		quit(2)
		return
	f.direct.handle(key(KEY_W,true))
	f.direct.handle(key(KEY_SHIFT,true))
	f.orders.poll()
	check(actor.sprinting and actor.move_goal.distance_to(actor.position)>1.,"Real direct input starts forward run.")
	var first:=actor.direct_leg_pace(DT)
	for i in 20:
		actor.direct_leg_pace(DT)
	check(first>.72 and first<.76 and actor.direct_leg_pace(DT)==.88,"Run builds progressively and never reaches the stock full run speed.")
	actor.velocity=-f.camera.global_basis.z*5.
	for i in 60:
		view.update_pose(actor,DT)
	var start: float=view.phase
	view.update_pose(actor,DT)
	var running: float=(view.phase-start)/DT
	check(absf(running-8.9)<.05,"Native carrying cadence should be slower without frozen motion.")
	var phase: float=view.phase
	view.update_pose(actor,0.)
	check(view.phase==phase,"Paused frame does not advance carry motion.")
	f.direct.handle(key(KEY_SHIFT,false))
	f.orders.poll()
	var release:=actor.direct_leg_pace(DT)
	check(not actor.sprinting and release>.72 and release<.88,"Run blends back to jog instead of jumping.")
	for i in 20:
		actor.direct_leg_pace(DT)
	check(actor.direct_leg_pace(DT)==.72,"Jog returns to original pace.")
	f.orders.leave()
	check(actor.direct_run_weight==0. and actor.direct_leg_pace(DT)==1.,"RTS switch clears local run ownership.")
	print("Run pace caps stock=1.0 first=",first," settled=.88; native carry rad/s stock=11.0 new=",running)
	f.free()
	quit(int(errors>0))
