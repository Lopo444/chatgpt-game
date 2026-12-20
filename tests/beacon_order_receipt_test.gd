extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const GROUP := preload("res://src/tactical/group_navigation.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		printerr(label)
		errors+=1

func count_markers(f) -> int:
	var count := 0
	for n in f.get_children():
		if n is TacticalOrderMarker and not n.is_queued_for_deletion():
			count+=1
	return count

func click(f, screen: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index=MOUSE_BUTTON_RIGHT
	e.position=screen
	e.pressed=true
	f._unhandled_input(e)
	f.hud.refresh(1.)

func sealed(source: AStarGrid2D) -> AStarGrid2D:
	var blocked := AStarGrid2D.new()
	blocked.region=source.region
	blocked.update()
	blocked.fill_solid_region(blocked.region,true)
	return blocked

func run() -> void:
	for seed_id in [81210,81213]:
		root.size=Vector2i(1280,720) if seed_id==81210 else Vector2i(1920,1080)
		var f=FIELD.instantiate()
		f.map_seed=seed_id
		f.map_biome="forest" if seed_id==81213 else "temperate"
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		await physics_frame
		var infantry: Array=f.units.filter(func(u): return u.team==0 and u.kind=="infantry" and u.deployed())
		var vehicles: Array=f.units.filter(func(u): return u.team==0 and u.kind=="vehicle" and u.deployed())
		if infantry.is_empty() or vehicles.is_empty():
			printerr("BEACON missing mixed roster")
			quit(1)
			return
		var lead: TacticalUnit=infantry[0]
		var wheels: TacticalUnit=vehicles[0]
		f.hud.select_group([lead,wheels])
		f.direct.focused=true
		var start:=lead.position
		f.camera.global_position=start+Vector3.UP*55.
		f.camera.look_at(start,Vector3.FORWARD)
		var screen:=Vector2.INF
		var target:=Vector3.INF
		for offset in [Vector3(16,0,-12),Vector3(-16,0,-12),Vector3(24,0,0),Vector3(-24,0,0),Vector3(0,0,20)]:
			var p: Vector3=start+offset
			p.y=f.terrain_height_at(p)
			var candidate: Vector2=f.camera.unproject_position(p)
			var hit: Vector3=f._ground_at(candidate)
			if hit.is_finite() and GROUP.plan(f,hit).accepted.size()==2:
				screen=candidate
				target=hit
				break
		if not screen.is_finite():
			printerr("BEACON missing live group route")
			quit(1)
			return
		click(f,screen)
		check(lead.path_index<lead.path.size() and wheels.path_index<wheels.path.size(),"BEACON click never issued both real routes")
		var before:=count_markers(f)
		var grid_i: AStarGrid2D=f.navigation.grids.infantry
		var grid_v: AStarGrid2D=f.navigation.grids.vehicle
		f.navigation.grids.infantry=sealed(grid_i)
		f.navigation.grids.vehicle=sealed(grid_v)
		var old_goal:=lead.move_goal
		var old_path:=lead.path.duplicate()
		var old_vehicle_path:=wheels.path.duplicate()
		var lead_serial := lead.movement_serial
		var vehicle_serial := wheels.movement_serial
		var old_claims: Dictionary=f.navigation.reservations.duplicate(true)
		click(f,screen)
		print("BEACON DENIAL ",seed_id," finite=",target.is_finite()," markers_before=",before,
			" markers_after=",count_markers(f)," text=",f.hud.feedback.text)
		check(count_markers(f)==0,"BEACON rejected click incorrectly displayed a success marker")
		check(f.hud.feedback.text=="No route  /  2 kept route","BEACON blocked reason must be visible without hover or flag")
		check(lead.path==old_path and lead.move_goal==old_goal and wheels.path==old_vehicle_path and f.navigation.reservations==old_claims and lead.movement_serial==lead_serial and wheels.movement_serial==vehicle_serial,"BEACON denial altered issued routes")
		f.navigation.grids.infantry=grid_i
		click(f,screen)
		check(f.hud.feedback.text=="1 assigned  /  1 kept route" and count_markers(f)==1,"BEACON mixed receipt missing")
		var label: Label=f.hud.feedback
		var font:=label.get_theme_font("font")
		check(font.get_string_size(label.text,HORIZONTAL_ALIGNMENT_LEFT,-1,label.get_theme_font_size("font_size")).x<=label.size.x,"BEACON partial notice overflows the existing feedback line")
		if is_instance_valid(f.clarity_marker):
			var p: Vector3=f.clarity_marker.global_position
			check(Vector2(p.x,p.z)==Vector2(lead.move_goal.x,lead.move_goal.z),"BEACON marker did not point to accepted endpoint")
		check(lead.movement_serial>lead_serial and wheels.movement_serial==vehicle_serial,"BEACON retained versus newly accepted order serials wrong")
		check(wheels.path==old_vehicle_path,"BEACON mixed order discarded previous vehicle route")
		f.navigation.grids.vehicle=grid_v
		click(f,screen)
		check(f.hud.feedback.text=="Move assigned to 2" and count_markers(f)==1,"BEACON later success did not replace denial")
		var same_paths := [lead.path.duplicate(),wheels.path.duplicate()]
		root.focus_exited.emit()
		check(count_markers(f)==0 and lead.path==same_paths[0] and wheels.path==same_paths[1],"BEACON window focus loss did not independently dismiss the marker")
		f.direct.focused=true
		f.hud.select_group([lead])
		click(f,screen)
		var parked:=lead.path.duplicate()
		f.orders.command(KEY_V)
		f.hud.refresh(1.)
		check(f.orders.actor==lead and count_markers(f)==0,"BEACON RTS marker leaked into direct control")
		f.orders.command(KEY_V)
		f.hud.refresh(1.)
		check(not f.orders.actor and lead.path==parked and not f.hud.feedback.text.contains("Move assigned"),"BEACON direct handoff lost route or restored stale notice")
		f.free()
		await process_frame
	print("BEACON errors=",errors)
	quit(int(errors!=0))
