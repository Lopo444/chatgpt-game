extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const Entry := preload("res://src/tactical/entry_zone.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(value: bool, message: String) -> void:
	if not value:
		failures+=1
		printerr(message)

func body(field, point: Vector3, size: Vector3) -> StaticBody3D:
	var obstacle:=StaticBody3D.new()
	var shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size
	shape.shape=box
	obstacle.add_child(shape)
	field.add_child(obstacle)
	obstacle.position=point
	return obstacle

func sync_physics() -> void:
	await physics_frame
	await physics_frame

func run() -> void:
	for seed: int in [81214,81213]:
		var f = FIELD.instantiate()
		f.map_seed=seed
		f.map_size="local"
		f.strategic_region_metadata=""
		root.add_child(f)
		f.set_physics_process(false)
		f.set_process(false)
		await sync_physics()
		var before: int=f.units.size()
		f.objectives.command_points[0]=300.
		var original: Array=Entry.positions(f,[{"kind":"infantry"}],0)
		if original.is_empty():
			check(false,"Missing ordinary entry geometry")
			f.queue_free()
			continue
		var stock: Vector3=original[0]
		stock.y=f.terrain_height_at(stock)+1.2
		var small:=body(f,stock,Vector3(1.6,3.,1.6))
		await sync_physics()
		var aft: Array=Entry.positions(f,[{"kind":"infantry"}],0,0,false,true)
		check(not aft.is_empty() and Entry.positions(f,[{"kind":"infantry"}],0)==original and aft[0]!=original[0],
			"Stock placement must miss the physical-only blocker; new placement must avoid it")
		check(f.purchase("Infantry","Squad") and not f.purchase("Infantry","Squad"),"Pending order must charge once")
		check(f.reinforcement_status().state=="pending" and f.objectives.command_points[0]==225.,"Initial charge or state is wrong")
		f.paused=true
		f._step_field(30.)
		check(f.reinforcement_status().state=="pending" and f.units.size()==before,"Paused clock delivered a wave")
		f.paused=false
		var extent: float=f.battlefield_half*2.
		var center: Vector3=aft[0] if not aft.is_empty() else stock
		var full: Array[StaticBody3D]=[]
		for outward in [Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD,Vector3.BACK]:
			var size:=Vector3(extent*2.,200.,extent*2.)
			if outward.x!=0.:
				size.x=extent
			else:
				size.z=extent
			full.append(body(f,center+outward*(extent*.5+1.7),size))
		await sync_physics()
		check(Entry.positions(f,[{"kind":"infantry"}],0,0,false,true).size()==1,
			"A real single slot should remain open in the rejected group fixture")
		for i in 3:
			f._deliver(20.)
		check(f.units.size()==before and f.reinforcement_status().state=="blocked" and f.reinforcement_status().eta==0. and f.reinforcement_status().reason=="entry_clearance_retry"
			and f.objectives.command_points[0]==225.,"Blocked retries spawned a partial squad or charged again")
		f.hud.refresh(1.)
		check(f.hud.status.tooltip_text.contains("Will retry") and f.hud.status.text.contains("waiting"),"Paid pending wave should show automatic retry without an ETA")
		for slab: StaticBody3D in full:
			slab.queue_free()
		await process_frame
		await sync_physics()
		f._deliver(1.)
		f._deliver(20.)
		check(f.units.size()==before+6 and f.reinforcement_status().state=="arrived" and f.dispatch.is_empty(),
			"Cleared purchase did not deliver exactly once")
		for i in range(before,f.units.size()):
			var u: TacticalUnit=f.units[i]
			check(u.team==0 and u.deployed() and u.tactical_id==i+1
				and is_equal_approx(u.position.y,f.terrain_height_at(u.position)),
				"Arrival was not deployable, on its own side and terrain-aligned")
			check(u.position.distance_to(stock)>1.4,"Arrival overlapped physical-only blocker")
		small.queue_free()
		await process_frame
		var freeze:=body(f,Vector3.ZERO,Vector3(extent,200.,extent))
		await sync_physics()
		var key:=InputEventKey.new()
		key.keycode=KEY_F
		key.pressed=true
		f._unhandled_input(key)
		check(f.reinforcement_status().state=="blocked" and f.reinforcement_status().reason=="entry_clearance_not_queued" and f.units.size()==before+6 and f.objectives.command_points[0]==225.,
			"Instant rejected wave spent points or spawned a partial wave")
		f.hud.refresh(1.)
		check(f.hud.status.tooltip_text.contains("No wave was bought") and not f.hud.status.tooltip_text.contains("Will retry"),"Refused instant wave must not imply automatic retry")
		freeze.queue_free()
		await process_frame
		await sync_physics()
		f._unhandled_input(key)
		var count: int=f.catalog.wave.infantry+f.catalog.wave.vehicles
		f._unhandled_input(key)
		check(f.units.size()==before+6+count and f.reinforcement_status().count==count
			and f.objectives.command_points[0]==225.-f.catalog.wave.cost,
			"Instant retry failed or double charged")
		print("RALLY_WITNESS seed=",seed," original=",original[0]," alternate=",aft[0]," purchase=6 wave=",count)
		f.ended=true
		check(f.reinforcement_status().state=="idle","Ended battle must not show a stale arrival")
		f.queue_free()
		await process_frame
	print("QUICK_BATTLE_REINFORCEMENT errors=",failures)
	quit(int(failures!=0))