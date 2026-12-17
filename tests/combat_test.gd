extends SceneTree

var failures := 0

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		push_error(label)

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	root.add_child(f)
	var u = f.units[0]
	var enemy = f.units[1]
	f.hud.select_all(u)
	f.orders.command(KEY_T)
	check(f.selected.size()==6,"squad selection")
	var mate = f.selected.back()
	check(f.tactics.leader(f,mate)==u,"leader")
	f.hud.select_all(mate)
	f.orders.command(KEY_J)
	check(f.tactics.leader(f,mate)==mate,"detach")
	f.hud.select_all(u)
	f.orders.command(KEY_C)
	f.orders.command(KEY_L)
	check(u.kit.walking and u.kit.posture==1,"crouch walk")
	f.orders.toggle()
	enemy.position = u.position+Vector3.FORWARD*9
	f.orders.drive(Vector2.ZERO,f.camera.unproject_position(enemy.position+Vector3.UP),true)
	u.tick(0.016,[u,enemy],f.navigation.grids.infantry,[],f.battlefield_half,f)
	check(u.kit.rounds()[0]==19,"shared fire")
	f.orders.command(KEY_R)
	check(not u.kit.spend() and not u.kit.cycle(),"reload lock")
	u.kit.advance(3)
	check(u.kit.rounds()==[20,79],"partial refill")
	f.orders.command(KEY_Y)
	for i in 24:
		check(u.kit.spend(),"sidearm")
		if i%8==7:
			u.kit.advance(2)
	check(not u.kit.spend() and u.kit.pools.service_rifle==[20,79],"finite pools")
	f.orders.toggle()
	check(not u.possessed and not u.trigger,"release")
	check(f.purchase("Armor","Dragoon"),"dispatch")
	f._deliver(10)
	var armor = f.units.back()
	check(armor.kit.item=="dragoon","vehicle profile")
	armor.kit.facing = 0
	u.position = armor.position+Vector3.FORWARD*6
	var front: float = u.impact_against(armor)
	u.position = armor.position+Vector3.BACK*6
	check(u.impact_against(armor)>front,"armor direction")
	armor.move_goal = armor.position+Vector3.RIGHT*15
	armor.stance = 0
	armor.tick(0.1,[armor],f.navigation.grids.vehicle,[],f.battlefield_half,f)
	check(absf(armor.kit.facing)>0 and absf(armor.kit.facing)<0.21,"limited steering")
	f.objectives.command_points[0] = 100
	check(f.purchase("Infantry","Soldier"),"single arrival")
	f._deliver(5)
	var last: int = f.units.back().kit.squad
	check(f.purchase("Infantry","Squad"),"group arrival")
	f._deliver(14)
	f.hud.select_all(f.units.back())
	f.orders.command(KEY_T)
	check(f.selected.size()==6 and f.units.back().kit.squad>last,"independent purchased squad")
	u.suppression = 0.9
	f.tactics.choose(f,u)
	check(u.kit.posture==2,"seek cover prone")
	f.paused = false
	var start := Time.get_ticks_usec()
	for i in 10800:
		f._physics_process(1.0/60)
		if f.ended:
			break
	print("Combat seconds ",f.time_elapsed," cost us ",Time.get_ticks_usec()-start)
	check(f.time_elapsed>=179 or f.ended,"continuous fight")
	for unit in f.units:
		for pool in unit.kit.pools.values():
			check(pool[0]>=0 and pool[1]>=0,"ammo bounds")
	f.free()
	if failures==0:
		print("Combat tests passed.")
	quit(int(failures>0))
