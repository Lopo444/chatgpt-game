extends SceneTree

const INVALID_SAVE := "{\"format_version\": 999, \"saved_at\": \"unsupported\", \"game_state\": {}}\n"
var failed := false

func _initialize() -> void:
	run.call_deferred()

func button(parent: Node, prefix: String) -> Button:
	for child in parent.get_children():
		if child is Button and child.text.begins_with(prefix):
			return child
	return null

func check(ok: bool, explanation: String) -> void:
	if not ok:
		failed = true
		printerr(explanation)

func click(target: Button, description: String) -> void:
	if target == null or not target.is_visible_in_tree() or target.disabled:
		check(false, "Unavailable button: " + description)
		return
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = target.get_global_rect().get_center()
		event.global_position = event.position
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)
	await process_frame

func run() -> void:
	var main := preload("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	var ui: MainUI = main.get_node("MainUI")
	var game: GameManager = ui.game_manager
	var directory := "user://save_overwrite_ui_%s" % Time.get_ticks_usec()
	game.save_system = SaveSystem.new(directory)
	game.start_new_game("usa")
	for frame in 4:
		await process_frame
	if not game.save_system.create_save_directory():
		check(false, "Could not create the isolated save directory")
		quit(1)
		return
	var path := game.save_system.get_save_path(1)
	var invalid := FileAccess.open(path, FileAccess.WRITE)
	if invalid == null:
		check(false, "Could not write the deliberately incompatible test save")
		quit(1)
		return
	invalid.store_string(INVALID_SAVE)
	invalid.close()

	await click(ui.bar.buttons.Save, "toolbar Save")
	var toolbar_slot: Button = ui.slot_buttons[1]
	check(toolbar_slot.text.contains("Invalid"), "Toolbar must identify the incompatible save")
	await click(toolbar_slot, "toolbar slot 1")
	check(FileAccess.get_file_as_string(path) == INVALID_SAVE, "BUG: toolbar replaced an existing incompatible save with one click")
	var popup := ui.get_node_or_null("SaveOverwriteConfirmation") as ConfirmationDialog
	check(popup != null and popup.visible, "Toolbar did not show overwrite confirmation")
	if popup and popup.visible:
		popup.canceled.emit()
		popup.hide()
		check(FileAccess.get_file_as_string(path) == INVALID_SAVE, "Toolbar Cancel changed the save")
		await click(toolbar_slot, "toolbar slot 1 again")
		popup.get_ok_button().pressed.emit()
		await process_frame
		check(game.get_save_slot_info(1).valid, "Toolbar confirmation did not write a valid replacement")
	else:
		ui._on_slot_back_pressed()

	var fixture := FileAccess.open(path, FileAccess.WRITE)
	fixture.store_string(INVALID_SAVE)
	fixture.close()
	for down in [true, false]:
		var escape := InputEventKey.new()
		escape.keycode = KEY_ESCAPE
		escape.pressed = down
		root.push_input(escape, true)
	for frame in 3:
		await process_frame
	var menu = main.get_node("SessionMenu")
	await click(button(menu.list, "Save Game"), "pause menu Save Game")
	var pause_slot := button(menu.list, "Slot 1")
	check(pause_slot != null and pause_slot.text.contains("Invalid"), "BUG: pause menu mislabels an incompatible save as empty")
	await click(pause_slot, "pause menu slot 1")
	check(FileAccess.get_file_as_string(path) == INVALID_SAVE, "BUG: pause menu replaced an existing incompatible save with one click")
	check(button(menu.list, "Confirm") != null, "Pause menu did not show overwrite confirmation")
	if button(menu.list, "Cancel"):
		await click(button(menu.list, "Cancel"), "pause menu Cancel")
		check(FileAccess.get_file_as_string(path) == INVALID_SAVE, "Pause menu Cancel changed the save")
		await click(button(menu.list, "Save Game"), "open pause menu Save Game again")
		await click(button(menu.list, "Slot 2"), "pause menu empty slot")
		check(game.get_save_slot_info(2).valid, "Saving to an empty slot should not require confirmation")
	menu.resume()

	if not failed:
		print("Overwrite protection passed in both menus.")
	quit(int(failed))
