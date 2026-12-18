extends SceneTree

var failures := 0
var view: StrategicMapView
const ID := "formation_usa_line"

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func click(point: Vector2, button: MouseButton) -> void:
	for pressed in [true,false]:
		var event := InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		event.position = view._map_to_screen(point)
		view._gui_input(event)

func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var manager: GameManager = main.get_node("GameManager")
	manager.save_system = SaveSystem.new("user://operations_test_saves")
	manager.start_new_game("usa")
	await process_frame
	await process_frame
	view = main.get_node("MainUI").map_view
	var start := Time.get_ticks_usec()
	var index = preload("res://src/world/admin_index.gd").new()
	print("Admin index us ",Time.get_ticks_usec()-start)
	check(index.regions.size()==4596,"Admin coverage")
	start = Time.get_ticks_usec()
	for i in 100:
		for location in [[-81.7,41.45,"usa"],[2.35,48.85,"fra"],[139.7,35.68,"jpn"],[151.2,-33.87,"aus"],[-30,0,""]]:
			check(index.lookup(Vector2(location[0],location[1])).get("adm0","")==location[2],"Admin lookup")
	print("500 queries us ",Time.get_ticks_usec()-start)
	var old := manager.game_state.to_dictionary()
	old.erase("formations")
	old.military_formation_refs = ["formation_usa_1"]
	var migrated := GameState.new()
	check(migrated.from_dictionary(old,3) and migrated.formations.size()==6,"v3 migration")
	var a := Vector2(-81.7,41.45)
	var b := Vector2(-80.7,41.45)
	view.zoom = 180
	view.camera_offset = (a+b)*0.5
	var anchor := view._map_to_screen(a)
	click(a,MOUSE_BUTTON_WHEEL_DOWN)
	check(view.zoom<180 and view._map_to_screen(a).distance_to(anchor)<0.1,"zoom anchor")
	click(a,MOUSE_BUTTON_WHEEL_UP)
	check(is_equal_approx(view.zoom,180),"restore zoom")
	view.operations.cycle()
	click(a,MOUSE_BUTTON_LEFT)
	var group: Dictionary = manager.game_state.formations[ID]
	check(group.origin.get("name")=="Ohio","deploy")
	view.operations.clear_selection()
	click(a,MOUSE_BUTTON_LEFT)
	check(view.operations.selected==ID,"marker pick")
	check(not manager.order_formation(ID,Vector2(2.35,48.85)),"foreign order")
	check(not manager.order_formation("formation_fra_line",a),"wrong owner")
	check(not manager.order_formation(ID,Vector2(-87,44)),"Lake Michigan")
	check(not manager.order_formation(ID,Vector2(-30,0)),"water")
	click(b,MOUSE_BUTTON_RIGHT)
	check(not group.target.is_empty(),"move")
	manager.set_paused(true)
	var time := manager.game_state.simulation_unix_time
	manager._process(60.0)
	check(manager.game_state.simulation_unix_time==time,"pause")
	manager.set_paused(false)
	manager._process(60.0)
	var pos := GameState.Forces.position(group,time+3600)
	check(pos.x>a.x and pos.x<b.x,"progress")
	check(manager.save_game(1),"save")
	check(manager.load_game(1),"load")
	group = manager.game_state.formations[ID]
	check(GameState.Forces.position(group,manager.game_state.simulation_unix_time).distance_to(pos)<0.0001,"round trip")
	var bad := manager.game_state.to_dictionary()
	bad.formations[ID].target.territory_id="invalid"
	check(not GameState.is_valid_state_dictionary(bad,5),"forged territory")
	view.operations.cycle()
	view.zoom=180
	view.camera_offset=(a+b)*0.5
	view.queue_redraw()
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://tools/reports/operations.png")
		var timings := []
		for i in 80:
			var frame := Time.get_ticks_usec()
			view.camera_offset.x += 0.08
			view.queue_redraw()
			await RenderingServer.frame_post_draw
			timings.append(Time.get_ticks_usec()-frame)
		timings.sort()
		print("Regional frame median/p95 us ",timings[39],"/",timings[75])
	manager.set_paused(false)
	for i in 4:
		manager._process(60.0)
	check(group.target.is_empty() and GameState.Forces.position(group,manager.game_state.simulation_unix_time).distance_to(b)<0.001,"arrival")
	var site := manager.formation_location(ID)
	check(site.get("name")=="Ohio","current location")
	var battle = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	check(battle.set_campaign_location(site),"formation location handoff")
	root.add_child(battle)
	check(battle.battlefield_generator.metadata.region_id == site.territory_id,"battle region")
	battle.free()
	main.free()
	if failures==0:
		print("Operations tests passed.")
	quit(1 if failures else 0)
