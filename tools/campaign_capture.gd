extends SceneTree
var main
func _initialize() -> void:
	run.call_deferred()
func shot(key: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var image = root.get_texture().get_image()
	var path = "res://tools/reports/"+key+str(image.get_width())
	image.save_png(path+".png")
	image.resize(720,405,Image.INTERPOLATE_LANCZOS)
	image.save_png(path+"-small.png")
func run() -> void:
	if DisplayServer.get_name()=="headless":
		quit(1)
		return
	root.borderless = true
	root.size = Vector2i(1920,1080) if "normal" in OS.get_cmdline_user_args() else Vector2i(2560,1440)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var game: GameManager = main.get_node("GameManager")
	var ui = main.get_node("MainUI")
	game.set_process(false)
	game.start_new_game("gbr")
	var view = ui.map_view
	await process_frame
	ui.open_foreign()
	var office = ui.foreign
	for i in office.country.item_count:
		if office.country.get_item_metadata(i)=="fra":
			office.country.select(i)
	office.propose("war")
	office.propose("war")
	office.locate(true)
	var line = "formation_gbr_line"
	view.operations.select_group(line)
	assert(view.operations.click(view.size*0.5,false))
	assert(game.game_state.formations[line].origin.adm0=="gbr")
	ui.open_foreign()
	for i in office.country.item_count:
		if office.country.get_item_metadata(i)=="fra":
			office.country.select(i)
	office.dispatch()
	assert(game.game_state.formations[line].lift)
	office.closed.emit()
	game.set_paused(false)
	game._process(60.0)
	view.camera_offset = Vector2(1.2,50.3)
	view.zoom = 65
	view.queue_redraw()
	await shot("lift")
	for i in 4:
		game._process(60.0)
	assert(game.game_state.engaged(line))
	var key = game.game_state.active_battle_refs[0]
	game.enter_battle(key)
	await shot("paris")
	game.battle_host.focus_battle(false)
	assert(ui.strategic_panel.visible)
	await shot("return")
	main.free()
	print("Playthrough passed")
	quit()
