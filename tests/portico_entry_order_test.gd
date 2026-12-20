extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ENTRY := preload("res://src/tactical/entry_zone.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func expect(ok: bool, label: String) -> void:
	if not ok:
		printerr(label)
		errors+=1

func order(f, screen: Vector2) -> void:
	var key := InputEventKey.new()
	key.keycode=KEY_B
	key.pressed=true
	f._unhandled_input(key)
	var click := InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_RIGHT
	click.pressed=true
	click.position=screen
	f._unhandled_input(click)
	f.hud.refresh(1.)

func run() -> void:
	root.size=Vector2i(1280,720)
	for seed in [81214,81213]:
		await case_for(seed)
	print("PORTICO errors=",errors)
	quit(int(errors!=0))

func case_for(seed: int) -> void:
	var f=FIELD.instantiate()
	f.map_seed=seed
	f.map_size="local"
	f.strategic_region_metadata=""
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	await physics_frame
	await physics_frame
	var i := -1
	for j in f.obstacles.size():
		var item: Dictionary=f.obstacles[j]
		if not item.has("garrison") or item.garrison.capacity<2 or item.garrison.entrances.size()<2:
			continue
		if ENTRY.clear(f,f.doorway_point(item,0),"infantry") and ENTRY.clear(f,f.doorway_point(item,1),"infantry"):
			i=j
			break
	var infantry: Array=f.units.filter(func(u):return u.team==0 and u.kind=="infantry" and u.deployed())
	var vehicles: Array=f.units.filter(func(u):return u.team==0 and u.kind=="vehicle" and u.deployed())
	expect(i>=0 and infantry.size()>=3 and not vehicles.is_empty(),"PORTICO missing live mixed fixture")
	if i<0 or infantry.size()<3 or vehicles.is_empty():
		f.free()
		return
	var lead: TacticalUnit=infantry[0]
	var already: TacticalUnit=infantry[1]
	var extra: TacticalUnit=infantry[2]
	var truck: TacticalUnit=vehicles[0]
	var building: Dictionary=f.obstacles[i]
	var center: Vector3=building.position
	var door: Vector3=f.doorway_point(building,0)
	var outside := door-center
	outside.y=0.
	outside=outside.normalized()
	lead.position=door+outside*5.
	lead.position.y=f.terrain_height_at(lead.position)+.08
	expect(f.reserve_slot(i,already.tactical_id-1,1),"PORTICO prior pending slot missing")
	already.shelter=i
	already.doorway=1
	var booked_goal: Vector3=f.doorway_point(building,1)
	already.order_move([booked_goal])
	var earlier: Array[Vector3]=[lead.position+Vector3.RIGHT*9.]
	lead.order_move(f.navigation.reserve_route(lead.tactical_id,earlier,lead.speed,0.))
	var vehicle_order: Array[Vector3]=[truck.position+Vector3.RIGHT*9.]
	truck.order_move(f.navigation.reserve_route(truck.tactical_id,vehicle_order,truck.speed,0.))
	var old_keys: Array=f.navigation.by_unit[lead.tactical_id].duplicate()
	var vehicle_keys: Array=f.navigation.by_unit[truck.tactical_id].duplicate()
	var old_serial:=lead.movement_serial
	var pending_serial:=already.movement_serial
	var truck_serial:=truck.movement_serial
	f.hud.select_group([lead,already,truck])
	f.camera.global_position=center+Vector3.UP*45.
	f.camera.look_at(center,Vector3.FORWARD)
	var screen: Vector2=f.camera.unproject_position(center+Vector3.UP*3.)
	await physics_frame
	order(f,screen)
	print("PORTICO MIXED ",seed," booked=",lead.shelter==i," stale_move_claim=",f.navigation.by_unit.has(lead.tactical_id)," text=",f.hud.feedback.text)
	expect(lead.shelter==i and not lead.seated and lead.movement_serial==old_serial+1,"PORTICO new entry did not commit")
	expect(not f.navigation.by_unit.has(lead.tactical_id),"PORTICO accepted entrant retained stale movement claims")
	for key in old_keys:
		expect(f.navigation.reservations.get(key)!=lead.tactical_id,"PORTICO old route still owns an abandoned slot")
	expect(already.shelter==i and already.doorway==1 and already.movement_serial==pending_serial and already.move_goal==booked_goal,
		"PORTICO earlier building booking changed")
	expect(truck.path==vehicle_order and truck.movement_serial==truck_serial and f.navigation.by_unit[truck.tactical_id]==vehicle_keys,
		"PORTICO vehicle orders or bookings changed")
	expect(f.hud.feedback.text=="1 heading in  /  2 unchanged" and f.hud.feedback.tooltip_text.contains("1 already assigned") and f.hud.feedback.tooltip_text.contains("1 vehicle"),
		"PORTICO mixed result was not shown accurately")
	var prior: Dictionary=building.garrison.occupants.duplicate()
	order(f,screen)
	expect(f.hud.feedback.text=="No new entry  /  3 unchanged" and building.garrison.occupants==prior,
		"PORTICO duplicate click rebooked or concealed failure")
	var cap: int=building.garrison.capacity
	building.garrison.capacity=prior.size()
	extra.position=lead.position+outside*2.5
	extra.position.y=f.terrain_height_at(extra.position)+.08
	var extra_route: Array[Vector3]=[extra.position+Vector3.LEFT*12.]
	extra.order_move(f.navigation.reserve_route(extra.tactical_id,extra_route,extra.speed,0.))
	var extra_claims: Array=f.navigation.by_unit[extra.tactical_id].duplicate()
	f.hud.select_group([extra])
	order(f,screen)
	expect(f.hud.feedback.text=="Building full" and extra.shelter<0 and building.garrison.occupants==prior
		and extra.path==extra_route and f.navigation.by_unit[extra.tactical_id]==extra_claims,
		"PORTICO full building did not refuse without modifying earlier order")
	f.hud.select_group([truck])
	f.hud.refresh(1.)
	expect(not f.hud.feedback.text.contains("Building full"),"PORTICO changed selection kept stale acknowledgment")
	building.garrison.capacity=cap
	f.release_slot(already.tactical_id-1)
	f.hud.select_group([extra])
	order(f,screen)
	expect(f.hud.feedback.text=="1 heading in" and extra.shelter==i and not extra.seated and not f.navigation.by_unit.has(extra.tactical_id),
		"PORTICO freeing one slot did not allow explicit retry")
	var exit_key := InputEventKey.new()
	exit_key.keycode=KEY_X
	exit_key.pressed=true
	f._unhandled_input(exit_key)
	f.hud.refresh(1.)
	expect(extra.shelter<0 and not building.garrison.occupants.has(extra.tactical_id-1) and not f.hud.feedback.text.contains("heading in"),"PORTICO exit command kept stale entry receipt")
	f.free()
	await process_frame
