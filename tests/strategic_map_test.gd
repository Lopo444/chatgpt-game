extends SceneTree
## Run directly after checkout/import. Send events through GUI hit testing.
var failed := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true

func button(at: Vector2, index: MouseButton, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = index
	event.pressed = down
	root.push_input(event,true)

func run() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var ui = main.get_node("MainUI")
	ui.game_manager.start_new_game("gbr")
	for i in 4:
		await process_frame
	var view = ui.map_view
	if not view.atlas or not view.is_visible_in_tree() or not view.game_state:
		printerr("Earth failed to initialize")
		quit(1)
		return
	check(view.material==view.atlas.material and view.material.get_shader_parameter("relief")!=null,"Missing Earth material")
	check(Input.mouse_mode==Input.MOUSE_MODE_VISIBLE,"Cursor hidden")
	var center: Vector2 = view.get_global_rect().get_center()
	var initial: float = view.zoom
	button(center,MOUSE_BUTTON_WHEEL_UP,true)
	button(center,MOUSE_BUTTON_WHEEL_UP,false)
	check(view.zoom>initial,"Wheel blocked")
	var start: Vector2 = view.camera_offset
	button(center,MOUSE_BUTTON_LEFT,true)
	var motion := InputEventMouseMotion.new()
	motion.position = center+Vector2(100,0)
	motion.global_position = motion.position
	motion.relative = Vector2(100,0)
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(motion,true)
	button(motion.position,MOUSE_BUTTON_LEFT,false)
	check(view.camera_offset!=start and not view.dragging,"Pan blocked")
	var point: Vector2 = view.global_position+view._map_to_screen(Vector2(-121.49,38.58))
	button(point,MOUSE_BUTTON_LEFT,true)
	button(point,MOUSE_BUTTON_LEFT,false)
	print("Map ",view.size," zoom ",initial," -> ",view.zoom," center ",view.camera_offset," click ",point," ",view.location," cursor ",Input.mouse_mode)
	check(view.location.get("territory_id")=="region_usa_california" and view.selected_region_id=="region_usa" and view.game_state.selected_country_id=="usa","Country or region selection")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var image := root.get_texture().get_image()
		image.save_png("res://tools/reports/"+"strategic_recovery.png")
		image.resize(800,450)
		image.save_png("res://tools/reports/"+"strategic_small.png")
	ui._on_regional_map_pressed()
	check(view.map_mode==view.MapMode.REGIONAL and view.material==null,"Regional mode")
	ui._on_global_map_pressed()
	check(view.map_mode==view.MapMode.GLOBAL and view.material==view.atlas.material,"Earth mode")
	main.free()
	if not failed:
		print("Strategic map tests passed.")
	quit(int(failed))
