extends SceneTree
var ui: MainUI
var view: StrategicMapView
var game: GameManager
var graphics := DisplayServer.get_name()!="headless"

func _initialize() -> void:
	run.call_deferred()

func capture(label: String) -> void:
	for i in 4:
		await process_frame
	if not graphics:
		return
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	var path := "res://tools/reports/".path_join("command_"+label)
	assert(picture.save_png(path+".png")==OK)
	picture.resize(960,540,Image.INTERPOLATE_LANCZOS)
	picture.save_png(path+"_small.png")

func click(map, p: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = map._map_to_screen(p)
	e.button_index = button
	e.pressed = true
	map._gui_input(e)
	e.pressed = false
	map._gui_input(e)

func run() -> void:
	if graphics:
		root.borderless = true
	root.size = Vector2i(1920,1080) if graphics else Vector2i(1280,720)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	ui = main.get_node("MainUI")
	game = ui.game_manager
	game.set_process(false)
	game.save_system = SaveSystem.new("user://command_ui_test")
	await capture("picker")
	var picker = ui.picker
	assert(ui.size.x>=ui.main_menu_panel.size.x and ui.size.y>=ui.main_menu_panel.size.y)
	picker.search.text = "king"
	picker.filter("king")
	assert(not ui.country_buttons.usa.visible and ui.country_buttons.gbr.visible)
	picker.submit("king")
	assert(picker.selected=="gbr" and not game.game_active)
	picker.reset()
	click(picker.map,Vector2(2.35,48.85))
	assert(picker.selected=="fra" and not game.game_active)
	picker.start.pressed.emit()
	view = ui.map_view
	assert(game.game_active and game.game_state.selected_country_id=="fra")
	await capture("global")
	assert(view.global_position.x+view.size.x<=ui.size.x and ui.strategic_panel.size.y<=ui.size.y)
	var old := view.zoom
	click(view,Vector2.ZERO,MOUSE_BUTTON_WHEEL_UP)
	assert(view.zoom>old)
	var down := InputEventMouseButton.new()
	down.button_index = MOUSE_BUTTON_LEFT
	down.pressed = true
	down.position = view.size*.5
	view._gui_input(down)
	var drag := InputEventMouseMotion.new()
	drag.position = down.position+Vector2(50,20)
	view._gui_input(drag)
	down.position = drag.position
	down.pressed = false
	view._gui_input(down)
	assert(view.camera_offset.x<0)
	ui._layer_selected(ui.LAYERS.keys().find("Political"))
	view.focus_point(Vector2(-111,38),10.)
	click(view,Vector2(-98,38))
	assert(game.get_selected_country_id()=="usa")
	ui.context.open_nation()
	await capture("nation")
	assert(ui.context.visible and ui.context.country=="usa")
	game.set_paused(false)
	game._process(60./game.get_speed_multiplier())
	game.set_paused(true)
	ui._layer_selected(ui.LAYERS.keys().find("Resources"))
	for id in view.labels.regions:
		var anchor: Vector2 = view.labels.regions[id].pos
		assert(game.world_simulation.subdivision_at(anchor).get("territory_id")==id,id)
		assert(view.atlas.countries[view.atlas.code_at(anchor.x,anchor.y)].id==view.labels.regions[id].id,id)
	ui.context.locate("region_usa_california")
	await capture("resources")
	assert(ui.context.area=="region_usa_california" and view.overlay=="Resources")
	assert(ui.context.visible and ui.context.size.y<view.size.y)
	var nevada := false
	for pin in view.labels.symbols:
		if pin.name=="Nevada":
			assert(pin.tip.contains("Coal") and pin.tip.contains("Oil"))
			click(view,view._screen_to_map(pin.rect.get_center()))
			nevada = ui.context.area=="region_usa_nevada"
	assert(nevada,"Nevada production pin")
	ui._layer_selected(ui.LAYERS.keys().find("Provinces"))
	view.focus_point(Vector2(-119.1,34.35),68.)
	await process_frame
	click(view,Vector2(-118.24,34.05))
	await capture("region")
	assert(ui.context.title=="California")
	assert(view.location.get("city")=="Los Angeles" and view.location.territory_id=="region_usa_california")
	assert(game.save_game(1) and game.load_game(1))
	assert(game.get_selected_country_id()=="usa" and Input.mouse_mode==Input.MOUSE_MODE_VISIBLE)
	main.queue_free()
	await process_frame
	await process_frame
	print("Command UI tests passed.")
	quit()
