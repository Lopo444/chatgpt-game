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
	var terrain := TacticalTerrainServices.new()
	terrain.register_water(Vector3.ZERO,Vector2(60,8),0)
	terrain.register_bridge(Vector3.ZERO,Vector2(8,16),0)
	terrain.register_road(Vector3(0,0,16),Vector2(40,6),0)
	check(terrain.movement_multiplier(Vector3.ZERO,"vehicle")>0,"bridge overrides water")
	var nav = preload("res://src/tactical/tactical_navigation.gd").new()
	nav.setup([],48,f.catalog.units,terrain)
	var grid: AStarGrid2D = nav.grids.vehicle
	check(grid.is_point_solid(nav.to_cell(Vector3(12,0,0))) and not grid.is_point_solid(nav.to_cell(Vector3.ZERO)),"water and bridge grid")
	check(grid.get_point_weight_scale(nav.to_cell(Vector3(0,0,16)))<grid.get_point_weight_scale(nav.to_cell(Vector3(0,0,32))),"road preference")
	terrain.free()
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
	f.orders.command(KEY_Y)
	f.orders.toggle()
	f.orders.command(KEY_I)
	check(not u.visible and f.orders.first_person,"eye view")
	var previous_pitch: float = f.orders.pitch
	f.orders.look(Vector2(25,10000))
	var limit: float = f.orders.pitch
	f.orders.look(Vector2(0,-10000))
	check(is_equal_approx(absf(limit),1.4) and is_equal_approx(f.orders.pitch,-limit),"bounded camera")
	f.orders.pitch = previous_pitch
	u.cooldown_left = 0
	f.orders.drive(Vector2.ZERO,Vector2(-500,-500),true)
	u.tick(0.016,[u],f.navigation.grids.infantry,[],f.battlefield_half,f)
	check(u.kit.rounds()[0]==19 and not u.target,"free shot")
	f.orders.leave()
	check(u.visible and not f.orders.first_person,"view reset")
	f.neighborhood.rebuild(f.units)
	check(f.neighborhood.neighbors(u.position).has(enemy),"adjacent buckets")
	check(f.purchase("Armor","Dragoon"),"dispatch")
	f._deliver(10)
	var armor = f.units.back()
	check(armor.kit.item=="dragoon","vehicle profile")
	armor.kit.facing = 0
	u.position = armor.position+Vector3.FORWARD*6
	var front: float = u.impact_against(armor)
	u.position = armor.position+Vector3.BACK*6
	var rear: float = u.impact_against(armor)
	u.position = armor.position+Vector3.RIGHT*6
	check(rear>u.impact_against(armor) and u.impact_against(armor)>front,"armor zones")
	var hit := false
	for i in f.obstacles.size():
		var item: Dictionary = f.obstacles[i]
		if not item.has("garrison"):
			continue
		armor.position = item.position+Vector3.BACK*(item.radius+2)
		armor.fire_at_point(item.position+Vector3.UP,f,f.obstacles)
		hit = item.garrison.integrity==92
		break
	check(hit,"support gun structure damage")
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
