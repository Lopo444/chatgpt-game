extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const GROUP := preload("res://src/tactical/group_navigation.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		errors+=1
		printerr("FORMATION ",what)

func key(f, code: Key) -> void:
	var input := InputEventKey.new()
	input.keycode=code
	input.pressed=true
	f._unhandled_input(input)

func click(f, screen: Vector2) -> void:
	var input := InputEventMouseButton.new()
	input.button_index=MOUSE_BUTTON_RIGHT
	input.pressed=true
	input.position=screen
	f._unhandled_input(input)

func orders(f, group: Array, point: Vector3) -> Dictionary:
	var result := GROUP.plan(f,point)
	var goals := {}
	var cells := {}
	for row: Dictionary in result.accepted:
		var cell: Vector2i = f.navigation.to_cell(row.goal)
		goals[row.unit.tactical_id]=row.goal
		cells[cell]=true
	check(cells.size()==goals.size() and goals.size()==group.size(),"formation lost clean distinct slots")
	return {"goals":goals,"lanes":result.lanes,"compressed":result.compressed}

func match_orders(group: Array, goals: Dictionary) -> bool:
	return group.all(func(u): return not u.path.is_empty() and goals.get(u.tactical_id,Vector3.INF)==u.path.back() and u.move_goal==u.path.back())

func run() -> void:
	for seed: int in [81214,81213]:
		root.size=Vector2i(1280,720) if seed==81214 else Vector2i(1920,1080)
		var f=FIELD.instantiate()
		f.map_size="local"
		f.map_seed=seed
		f.map_biome="forest" if seed==81213 else "temperate"
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		await physics_frame
		var roster: Array = f.units.filter(func(u): return u.team==0 and u.kind=="infantry" and u.deployed()).slice(0,6)
		f.direct.focused=true
		f.attack_move_enabled=seed==81213
		f.hud.select_group(roster)
		f.hud.layout_rts()
		f.hud.refresh(1.)
		var button: Button = f.hud.formation_button
		check(not button.disabled and f.hud.get_global_rect().encloses(button.get_global_rect()) and not f.hud.selection_frame.get_global_rect().intersects(button.get_global_rect()),"compact control is not in the usable HUD")
		check(f.orders.formation_mode==GROUP.Formation.AUTO and not f.snapshot_field().has("formation_mode"),"base compatibility changed")
		var origin: Vector3 = roster[0].position
		f.camera.global_position=origin+Vector3.UP*115.
		f.camera.look_at(origin,Vector3.FORWARD)
		var screen := Vector2.INF
		var point := Vector3.INF
		var tight := Vector3.INF
		var tight_screen := Vector2.INF
		f.orders.formation_mode=GROUP.Formation.LINE
		for radius: float in [24.,34.,49.]:
			for bearing in 16:
				var world := origin+Vector3.RIGHT.rotated(Vector3.UP,TAU*bearing/16.)*radius
				world.y=f.terrain_height_at(world)
				var px: Vector2=f.camera.unproject_position(world)
				var hit: Vector3=f._ground_at(px)
				if not hit.is_finite():
					continue
				var verify := GROUP.plan(f,hit)
				if verify.accepted.size()==roster.size() and verify.lanes>=5 and not screen.is_finite():
					screen=px
					point=hit
				if verify.compressed and verify.accepted.size()==roster.size():
					tight=hit
					tight_screen=px
		f.orders.formation_mode=GROUP.Formation.AUTO
		if not screen.is_finite():
			check(false,"missing usable open formation for seed %s" % seed)
			f.free()
			continue
		var auto := orders(f,roster,point)
		click(f,screen)
		check(match_orders(roster,auto.goals),"Auto click did not commit exact slots")
		var serials := roster.map(func(u): return u.movement_serial)
		var claims: Dictionary = f.navigation.reservations.duplicate()
		var icon := button.icon
		key(f,KEY_F8)
		check(f.orders.formation_mode==GROUP.Formation.COLUMN and button.icon!=icon,"F8 did not select visibly distinct Column")
		check(match_orders(roster,auto.goals) and serials==roster.map(func(u): return u.movement_serial) and claims==f.navigation.reservations,"switch changed a live order")
		var column := orders(f,roster,point)
		click(f,screen)
		check(column.lanes<=2 and match_orders(roster,column.goals),"ordinary Column route incorrect")
		button.pressed.emit()
		check(f.orders.formation_mode==GROUP.Formation.LINE,"button did not select Line")
		var line := orders(f,roster,point)
		check(line.lanes>auto.lanes and column.lanes<auto.lanes and line.goals!=column.goals,"formations did not produce distinct open frontage")
		click(f,screen)
		check(match_orders(roster,line.goals) and roster.all(func(u): return u.attack_move==f.attack_move_enabled),"ordinary Line route or Attack Move state incorrect")
		check(tight.is_finite(),"missing genuine narrow terrain on test seed")
		if tight.is_finite():
			var compressed := orders(f,roster,tight)
			check(compressed.compressed and compressed.lanes<line.lanes,"Line ignored tight terrain")
			click(f,tight_screen)
			f.hud.refresh(1.)
			check(match_orders(roster,compressed.goals) and f.hud.feedback.tooltip_text.contains("Line narrowed to fit this route"),"applied compression lacks exact routes or receipt")
			click(f,screen)
		var snap: Dictionary=f.snapshot_field()
		key(f,KEY_F8)
		check(f.orders.formation_mode==GROUP.Formation.AUTO,"cycle did not wrap")
		f.restore_field(snap)
		check(f.orders.formation_mode==GROUP.Formation.LINE and match_orders(roster,line.goals),"save restore lost formation or issued goals")
		snap.formation_mode={}
		f.restore_field(snap)
		check(f.orders.formation_mode==GROUP.Formation.AUTO,"invalid setting did not fall back to Auto")
		snap.erase("formation_mode")
		f.restore_field(snap)
		check(f.orders.formation_mode==GROUP.Formation.AUTO,"old save did not restore Auto")
		print("FORMATION seed=",seed," frontage=",column.lanes,"/",auto.lanes,"/",line.lanes," terrain_compression=",tight.is_finite())
		f.free()
		await process_frame
	print("FORMATION errors=",errors)
	quit(int(errors!=0))