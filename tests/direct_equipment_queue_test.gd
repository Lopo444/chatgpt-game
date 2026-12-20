extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func verify(ok: bool, label: String) -> void:
	if not ok:
		errors+=1
		printerr(label)

func key(f, code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode=code
	event.pressed=true
	verify(f.direct.handle(event),"Real direct-control input not consumed.")

func ammo_count(kit) -> int:
	var count := 0
	for pool in kit.pools.values():
		count+=pool[0]+pool[1]
	return count

func run() -> void:
	var f=FIELD.instantiate()
	f.map_size="small"
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	f.paused=false
	var u=f.units[0]
	var kit=u.kit
	f.hud.select_all(u)
	f.orders.command(KEY_V)
	f.direct.sync()
	verify(f.direct.captured,"Not in captured direct-control input.")
	kit.rounds()[0]-=1
	var total := ammo_count(kit)
	key(f,KEY_R)
	var pending_time: float=kit.remaining
	key(f,KEY_2)
	verify(pending_time>0. and kit.remaining==pending_time and kit.slot==0 and f.direct.pending_slot==2,"Slot request did not wait for the real kit.")
	key(f,KEY_3)
	verify(f.direct.pending_slot==3 and kit.slot==0,"Last slot request did not replace previous request.")
	key(f,KEY_3)
	verify(f.direct.pending_slot==0,"Repeating a pending slot did not cancel.")
	key(f,KEY_2)
	kit.advance(float(kit.rule().reload))
	f.direct.held=true
	f.direct.poll()
	verify(kit.slot==0 and f.direct.pending_slot==2,"Holding the action committed equipment unexpectedly.")
	f.direct.held=false
	f.direct.poll()
	verify(kit.slot==1 and f.direct.pending_slot==0 and ammo_count(kit)==total and not u.trigger,"Queued equipment did not commit once without changing ammunition or triggering action.")
	f.direct.poll()
	verify(kit.slot==1 and ammo_count(kit)==total,"Queue repeated after acceptance.")
	key(f,KEY_1)
	kit.rounds()[0]-=1
	key(f,KEY_R)
	key(f,KEY_2)
	f.direct.focus(false)
	kit.advance(float(kit.rule().reload))
	f.direct.focus(true)
	f.direct.poll()
	verify(kit.slot==0 and f.direct.pending_slot==0,"Unfocused request replayed.")
	kit.rounds()[0]-=1
	key(f,KEY_R)
	key(f,KEY_2)
	f.paused=true
	f.direct.sync()
	f.paused=false
	f.direct.sync()
	kit.advance(float(kit.rule().reload))
	f.direct.poll()
	verify(kit.slot==0 and f.direct.pending_slot==0,"Paused request replayed.")
	kit.rounds()[0]-=1
	key(f,KEY_R)
	key(f,KEY_2)
	key(f,KEY_V)
	verify(f.direct.pending_slot==0 and kit.slot==0 and kit.remaining>0.,"Handoff failed to clear the request or altered existing reload.")
	var another=f.units.filter(func(unit): return unit!=u and unit.team==0 and unit.kind=="infantry" and unit.deployed())[0]
	f.hud.select_all(another)
	f.orders.command(KEY_V)
	f.direct.poll()
	verify(f.orders.actor==another and another.kit.slot==0,"Old equipment request leaked onto a different actor.")
	f.free()
	print("Direct equipment queue failures=",errors)
	quit(int(errors!=0))
