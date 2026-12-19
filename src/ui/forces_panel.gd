extends PanelContainer
const M = GameState.Mobilization
var command = preload("res://src/ui/command_roster.gd").new()
var procurement := VBoxContainer.new()
var game: GameManager
var layer: Control
var roster := ItemList.new()
var peer := OptionButton.new()
var totals := Label.new()
var details := Label.new()
var notice := Label.new()
var orders := Label.new()
func display(id: String) -> String:
	return id.get_slice("_",1).to_upper()+"  /  "+id.get_slice("_",2).capitalize()+" "+id.get_slice("_",3)

var selected := ""
var confirm := ""
var controls := {}
signal closed

func row(parent: Control) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation",8)
	parent.add_child(box)
	return box

func button(parent: Control, title: String, callback: Callable, hint := "") -> Button:
	var control := Button.new()
	control.text = title
	controls[title] = control
	control.add_theme_font_size_override("font_size",14)
	control.tooltip_text = hint
	control.custom_minimum_size.y = 38
	control.pressed.connect(callback)
	parent.add_child(control)
	return control

func setup(manager: GameManager, operations: Control) -> void:
	game = manager
	layer = operations
	custom_minimum_size = Vector2(846,540)
	# Discard transient wrapped-label heights when switching or refreshing tabs.
	minimum_size_changed.connect(reset_size)
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("0c1d2dfc")
	skin.border_color = Color("426176")
	skin.set_border_width_all(1)
	skin.set_corner_radius_all(6)
	skin.set_content_margin_all(16)
	skin.shadow_size = 8
	add_theme_stylebox_override("panel",skin)
	totals.modulate = Color("a5bfd3")
	details.modulate = Color("95e2ce")
	orders.modulate = Color("e0c28b")
	roster.add_theme_constant_override("v_separation",10)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	position = Vector2(14,58)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation",8)
	add_child(layout)
	var head := row(layout)
	var title := Label.new()
	title.text = "LAND FORCES"
	title.modulate = Color("83e2c8")
	head.add_child(title)
	button(head,"Mobilization",switch.bind(false))
	button(head,"Chain of command",switch.bind(true))
	title.add_theme_font_size_override("font_size",24)
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	button(head,"Return to Earth",func(): closed.emit())
	command.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(command)
	command.setup(self)
	command.hide()
	layout.add_child(procurement)
	procurement.size_flags_vertical = SIZE_EXPAND_FILL
	procurement.add_child(totals)
	var programs := GridContainer.new()
	programs.columns = 3
	procurement.add_child(programs)
	for item in M.definitions.programs:
		var spec: Dictionary = M.definitions.programs[item]
		button(programs,"%s +%d   /   $%d" % [spec.label,spec.batch,spec.cost],fund.bind(item),
			"Base %d min   |   Inputs (milli-units) %s" % [spec.minutes,str(spec.inputs)])
	procurement.add_child(orders)
	procurement.add_child(HSeparator.new())
	var columns := row(procurement)
	columns.size_flags_vertical = SIZE_EXPAND_FILL
	roster.custom_minimum_size.x = 192
	roster.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	columns.add_child(roster)
	roster.item_selected.connect(func(i):
		selected = roster.get_item_metadata(i)
		confirm = ""
		rebuild())
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation",8)
	columns.add_child(right)
	var creation := row(right)
	for kind in GameState.Forces.templates:
		var spec: Dictionary = GameState.Forces.templates[kind]
		button(creation,"Raise "+spec.name,raise_group.bind(kind),"%d trained, %s, $100 and 10 fuel" % [spec.personnel,str(spec.equipment)])
	right.add_child(details)
	var actions := row(right)
	button(actions,"Select on Earth",focus_group)
	button(actions,"Toggle replacements",change.bind("priority"),"Hourly delivery to idle home groups. Uses reserves, funds and fuel.")
	button(actions,"Split",change.bind("split"))
	button(actions,"Disband",change.bind("disband"))
	var merge := row(right)
	peer.fit_to_longest_item = false
	peer.custom_minimum_size.x = 260
	merge.add_child(peer)
	button(merge,"Merge reserves",change.bind("merge"))
	var hint := Label.new()
	hint.text = "Restructure idle reserves up to template strength."
	right.add_child(hint)
	notice.add_theme_color_override("font_color",Color("ffc982"))
	layout.add_child(notice)
	for line in [totals,notice,orders,hint,details]:
		line.add_theme_font_size_override("font_size",15)
	game.simulation_advanced.connect(func():
		if visible and command.visible:
			command.refresh_orders()
		elif visible:
			refresh())

func switch(hierarchy: bool) -> void:
	controls["Mobilization"].disabled = not hierarchy
	controls["Chain of command"].disabled = hierarchy
	procurement.visible = not hierarchy
	command.visible = hierarchy
	notice.text = "Ctrl-select or drag peers onto their parent. Confirm to apply." if hierarchy else "Select a formation to deploy."
	if hierarchy:
		command.rebuild()
	else:
		rebuild()

func open() -> void:
	controls["Mobilization"].disabled = true
	controls["Chain of command"].disabled = false
	command.hide()
	procurement.show()
	selected = layer.selected
	notice.text = "Select a group to inspect it. Deploy reserves by clicking home territory on Earth."
	confirm = ""
	rebuild()

func rebuild() -> void:
	var s := game.game_state
	roster.clear()
	peer.clear()
	for id in s.formations:
		var g: Dictionary = s.formations[id]
		if g.owner!=s.selected_country_id:
			continue
		var i := roster.add_item(g.get("callsign",display(id)))
		roster.set_item_metadata(i,id)
		if id==selected:
			roster.select(i)
		elif g.origin.is_empty() and s.formations.get(selected,{}).get("kind")==g.kind:
			peer.add_item(display(id))
			peer.set_item_metadata(peer.item_count-1,id)
	refresh()

func refresh() -> void:
	var s := game.game_state
	var d: Dictionary = s.depots[s.selected_country_id]
	var e: Dictionary = s.economic_state[s.selected_country_id]
	var b: Dictionary = d.stock
	totals.text = "Treasury   $%d   /   Military spent   $%d   /   Fuel   %.1f   /   Components   %.1f\nEligible   %d   /   Recruits   %d   /   Trained   %d   /   Squad kits   %d   /   Armor   %d   /   Dragoon %d   BTR %d" % [
		e.treasury,d.spent,e.inventories.refined_fuel/1000.0,e.inventories.military_components/1000.0,b.eligible,b.recruits,b.personnel,b.rifle_squad,b.main_battle_tank,b.dragoon,b.btr82at]
	orders.text = "Production idle   /   Recruit first, then train. Manufacturing speed depends on staffed industry."
	if not d.queue.is_empty():
		var job: Dictionary = d.queue[0]
		var speed := M.capacity(e,job.item)
		var eta := "%d min left" % ceili(float(job.work)/speed) if speed else "Waiting for capacity"
		orders.text = "Queue   %d   /   %s   /   %s" % [d.queue.size(),M.definitions.programs[job.item].label,eta]
	details.text = "Choose a formation"
	for action in ["Select on Earth","Toggle replacements","Split","Disband","Merge reserves"]:
		controls[action].disabled = true
	if not s.formations.has(selected):
		return
	var g: Dictionary = s.formations[selected]
	var stock := GameState.Forces.resources(g,s.simulation_unix_time)
	var reserve: bool = g.origin.is_empty()
	controls["Select on Earth"].disabled = g.personnel<=0
	controls["Toggle replacements"].disabled = not M.idle(s,selected)
	controls["Split"].disabled = not reserve or g.personnel<2 or g.equipment.rifle_squad<2
	controls["Disband"].disabled = not reserve
	controls["Merge reserves"].disabled = not reserve or peer.item_count==0
	var location: String = layer.order_text(s,selected)+"   /   "+g.target.get("name",g.origin.get("name","Home"))
	details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.text = "%s    /    %s\n%d personnel    /    %d kits    /    %d armor\nReadiness %d%%    /    Supply %d%%    /    Replacements %s" % [
		GameState.Command.title(s,selected),location,g.personnel,g.equipment.rifle_squad,g.equipment.get("main_battle_tank",0)+g.equipment.get("dragoon",0)+g.equipment.get("btr82at",0),stock.y/100,stock.x/100,"ON" if g.get("priority",false) else "OFF"]

	if g.kind=="mechanized":
		details.text += "\nDragoon %d   /   BTR %d" % [g.equipment.dragoon,g.equipment.btr82at]

func fund(item: String) -> void:
	notice.text = M.commission(game.game_state,item)
	refresh()

func raise_group(kind: String) -> void:
	var id := M.create(game.game_state,kind)
	if id.is_empty():
		notice.text = "Insufficient trained reserves, equipment, treasury or fuel. Hover for requirements."
		return
	selected = id
	notice.text = "Raised "+display(id)
	rebuild()

func change(action: String) -> void:
	if selected.is_empty():
		return
	if action in ["split","merge"] and confirm!=selected+action+str(peer.selected):
		confirm = selected+action+str(peer.selected)
		notice.text = "Press again to confirm %s. This redistributes personnel and equipment."%action
		return
	if action=="disband" and confirm!=selected:
		notice.text = "Press Disband again to return survivors and equipment to reserve."
		confirm = selected
		return
	confirm = ""
	var other := str(peer.get_item_metadata(peer.selected)) if peer.selected>=0 else ""
	if not M.reorganize(game.game_state,selected,action,other):
		notice.text = "Check reserve status, available strength and battle commitments."
		return
	layer.clear_selection()
	if action=="disband":
		selected = ""
	notice.text = "Formation updated."
	rebuild()

func focus_group() -> void:
	if game.game_state.formations.get(selected,{}).get("personnel",0)<=0:
		notice.text = "Select a staffed formation."
		return
	layer.select_group(selected)
	closed.emit()
