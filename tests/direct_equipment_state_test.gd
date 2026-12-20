extends SceneTree

const S := preload("res://src/ui/direct_equipment_state.gd")
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, message: String) -> void:
	if not ok:
		errors += 1
		printerr(message)

func run() -> void:
	var f = FIELD.instantiate()
	f.map_size="small"
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	f.paused = false
	var u = f.units[0]
	var kit = u.kit
	var readout = f.hud.equipment_state
	f.hud.select_all(u)
	f.orders.command(KEY_V)
	verify(f.orders.actor==u and f.orders.first_person,"Normal direct-control entry failed.")
	readout.project(kit,0.,true,true)
	verify(readout.status==S.State.READY and readout.loaded>0,"Initial live equipment isn't ready.")
	var original_now := kit.snapshot() as Dictionary
	readout.project(kit,.01,true,true)
	verify(readout.status==S.State.RECOVERY,"A blocked cooling frame advertises ready.")
	verify(kit.snapshot()==original_now,"Projecting HUD mutated the live kit.")
	var ammo: Array = kit.rounds()
	var original := ammo.duplicate()
	ammo[0] = 0
	readout.project(kit,0.,true,true)
	verify(readout.status==S.State.NEEDS_RELOAD,"Reloadable empty magazine reported wrong.")
	f.orders.command(KEY_R)
	readout.project(kit,0.,true,true)
	verify(readout.status==S.State.LOADING and is_zero_approx(readout.progress),"Kit reload didn't reach the HUD.")
	kit.advance(float(kit.rule().reload)*.4)
	readout.project(kit,0.,true,true)
	verify(absf(readout.progress-.4)<.002,"In-progress reload bar doesn't match the simulation.")
	var before: float = kit.remaining
	f.orders.command(KEY_V)
	f.hud.select_all(u)
	f.orders.command(KEY_V)
	verify(f.orders.actor==u and kit.remaining==before,"RTS handoff reset an equipment timer.")
	readout.project(kit,0.,false,true)
	verify(readout.status==S.State.SUSPENDED and kit.remaining==before,"Unfocused overlay altered equipment.")
	readout.project(kit,0.,true,true)
	verify(absf(readout.progress-.4)<.002,"HUD restarted on returning to direct control.")
	kit.advance(float(kit.rule().reload))
	ammo[0] = 0
	ammo[1] = 0
	readout.project(kit,0.,true,true)
	verify(readout.status==S.State.EMPTY,"Out-of-ammo state not distinct from reloadable.")
	ammo[0] = original[0]
	ammo[1] = original[1]
	for i in 4:
		if kit.fire.mode(kit)=="safe":
			break
		kit.fire.rotate(kit)
	readout.project(kit,0.,true,true)
	verify(readout.status==S.State.SAFE,"Safe selector isn't distinct.")
	kit.fire.modes.clear()
	kit.fire.latched=true
	readout.project(kit,0.,true,true)
	verify(readout.status==S.State.RELEASE,"A held single-action input advertised ready.")
	kit.fire.reset_input()
	kit.failures=kit.BREECH
	readout.project(kit,0.,true,true)
	verify(readout.status==S.State.UNAVAILABLE,"Unavailable equipment is not marked.")
	kit.failures=0
	for w in [320.,640.,1280.,1920.]:
		for n in [1,4,9]:
			var width := S.strip_width(w,n)
			verify(width*n+float(n-1)*5.<=w-23.9,"Equipment row overflowed.")
	f.free()
	print("Core equipment readiness failures=",errors)
	quit(int(errors!=0))
