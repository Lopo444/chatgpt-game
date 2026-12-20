extends SceneTree
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	f.map_size="small"
	f.map_seed=442218
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	await physics_frame
	var on := "--quick-active-admission" in OS.get_cmdline_user_args() and "--quick-live-view-probe" in OS.get_cmdline_user_args()
	var before: Array = f._tick_live_candidates()
	var count: int = f.units.size()
	var victim: TacticalUnit = f.units[0]
	var patient: TacticalUnit = f.units[2]
	patient.medical.state = "stable"
	var carried: TacticalUnit = f.units[3]
	carried.carrier = f.units[-1].tactical_id
	var identity := victim.tactical_id
	victim.take_hit(victim.hp,Vector3.ZERO,false,false)
	var next: Array = f._tick_live_candidates()
	var checks := [f.units.size()==count and f.units[identity-1]==victim,
		before.size()==count, next.size()==count-int(on),
		patient in next and carried in next, (victim not in next)==on]
	if on:
		for i in next.size():
			checks.append(next[i]==f.units[i+1])
	f.campaign={"check":true}
	checks.append(f._tick_live_candidates().size()==count)
	var failures := checks.count(false)
	print("Quick roster ordered view flag=",on," active_path_size=",next.size()," history=",count," failures=",failures)
	if failures:
		printerr(checks)
	f.free()
	quit(int(failures>0))
