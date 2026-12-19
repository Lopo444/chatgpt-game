extends PopupPanel

var game: GameManager
var view: StrategicMapView
var rows := VBoxContainer.new()
var notice := Label.new()
var signature := ""
var labels := {}
var confirm := ""
var debrief = preload("res://src/ui/battle_debrief.gd").new()

func setup(manager: GameManager, map: StrategicMapView) -> void:
	game = manager
	view = map
	add_child(debrief)
	var surface := StyleBoxFlat.new()
	surface.bg_color = Color("#101e2b")
	surface.set_content_margin_all(22)
	surface.set_border_width_all(1)
	surface.border_color = Color("#41627a")
	add_theme_stylebox_override("panel",surface)
	var column := VBoxContainer.new()
	add_child(column)
	column.add_theme_constant_override("separation",12)
	var header := HBoxContainer.new()
	column.add_child(header)
	var title := Label.new()
	title.text = "Campaign battles"
	title.add_theme_font_size_override("font_size",24)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	button(header,"Back to Earth",hide)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(notice)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",10)
	scroll.add_child(rows)
	var timer := Timer.new()
	timer.wait_time = 0.5
	timer.autostart = true
	timer.timeout.connect(refresh)
	add_child(timer)
	game.battle_view_changed.connect(func(active):
		if active:
			hide())

func button(parent: Control, text: String, callback: Callable) -> void:
	var b := Button.new()
	b.custom_minimum_size = Vector2(128,34)
	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(4)
	style.bg_color = Color("#1d6674") if text=="Take control" else Color("#243d50")
	if text=="Withdraw":
		style.bg_color = Color("#633740")
	b.add_theme_stylebox_override("normal",style)
	b.text = text
	b.pressed.connect(callback)
	parent.add_child(b)

func show_board() -> void:
	confirm = ""
	notice.text = "To reinforce, first select a deployed group on Earth. The campaign clock controls all battles."
	signature = ""
	popup_centered(Vector2i(860,560))
	refresh()

func refresh() -> void:
	if not visible:
		return
	var state := game.game_state
	var stamp := str(state.active_battle_refs)+str(state.battle_history.size())
	if stamp!=signature:
		signature = stamp
		for child in rows.get_children():
			rows.remove_child(child)
			child.queue_free()
		labels.clear()
		for key in state.active_battle_refs:
			add_battle(key)
		var heading := Label.new()
		heading.text = "Recent outcomes" if not state.battle_history.is_empty() else "No completed battles yet"
		heading.modulate = Color("#8ecad7")
		rows.add_child(heading)
		for i in range(state.battle_history.size()-1,-1,-1):
			var entry: Dictionary = state.battle_history[i]
			var line := Label.new()
			var outcome := "Draw"
			if entry.winner>=0:
				outcome = display_name(entry.participants[int(entry.winner)])+" won"
			if entry.withdrawn:
				outcome += " (withdrawal)"
			var losses := PackedStringArray()
			for loss in entry.losses:
				losses.append(str(int(loss.personnel)))
			line.text = "%s   |   %s   |   %s   |   Personnel lost %s" % [entry.id.trim_prefix("battle_field_"),entry.site.name,outcome," / ".join(losses)]
			var row := HBoxContainer.new()
			rows.add_child(row)
			line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			if preload("res://src/tactical/first_battle.gd").applies(entry):
				line.text = "Orchard Crossing   |   "+line.text
			row.add_child(line)
			button(row,"Debrief",show_debrief.bind(entry))
	for key in labels:
		var record: Dictionary = state.battles[key]
		var field = game.battle_hosts[key].field
		var participants := PackedStringArray()
		for id in record.participants:
			participants.append(display_name(id))
		var status := "Paused" if game.is_paused() else "AI command"
		var support := ""
		var ready := 0
		var moving := 0
		for id in record.waves:
			if id in record.participants:
				continue
			if state.formations[id].target.is_empty():
				ready += 1
			else:
				moving += 1
		if moving+ready>0:
			support = "   |   %d traveling / %d ready" % [moving,ready]
		labels[key].text = "%s   /   %s   /   %ds   /   %s%s\n%s" % [record.site.name,status,field.time_elapsed,field.operation.orders[0],support,"    /    ".join(participants)]

func show_debrief(result: Dictionary) -> void:
	hide()
	debrief.open(result,display_name)


func display_name(id: String) -> String:
	if not game.game_state.formations.has(id):
		return id+" (retired)"
	var g: Dictionary = game.game_state.formations[id]
	return g.owner.to_upper()+" "+GameState.Forces.templates[g.kind].name+" "+id.get_slice("_",3)

func add_battle(key: String) -> void:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	labels[key] = label
	rows.add_child(label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation",10)
	rows.add_child(actions)
	button(actions,"Take control",game.enter_battle.bind(key))
	button(actions,"Locate",func():
		if game.game_state.battles.has(key):
			view.set_map_mode(StrategicMapView.MapMode.GLOBAL)
			view.camera_offset = GameState.Forces.xy(game.game_state.battles[key].site)
			view.zoom = 80
			view.queue_redraw()
			hide())
	button(actions,"Reinforce",func():
		var ok := game.reinforce(key,view.operations.selected)
		notice.text = "Support dispatched." if ok else "Choose an idle deployed group with a valid route. Release reserves in Forces first.")
	button(actions,"Withdraw",func():
		if confirm!=key:
			confirm=key
			notice.text = "Withdraw from "+key+"? Press Withdraw again to order a physical retreat."
		else:
			confirm=""
			notice.text = "Withdrawal ordered. Resume the clock to move. F7 in the field cancels." if game.withdraw(key) else "Only the initiating country can withdraw."
			refresh())
	rows.add_child(HSeparator.new())
