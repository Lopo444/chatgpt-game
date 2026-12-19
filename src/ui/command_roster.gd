extends VBoxContainer
const HQ = GameState.Command
var panel
var tree := Tree.new()
var label := LineEdit.new()
var destination := OptionButton.new()
var info := Label.new()
var member_ids := []
var target := ""
var rows := {}
var apply: Button
const UI = preload("res://src/ui/command_style.gd")
var level_picker := OptionButton.new()
var mission := OptionButton.new()
var place := Label.new()
var battles := OptionButton.new()
var set_task: Button
var reserve: Button
var send: Button

func select_ids(ids: Array) -> void:
	tree.deselect_all()
	for id in ids:
		if rows.has(id):
			rows[id].select(0)
	inspect()

func refresh_orders() -> void:
	var s: GameState = panel.game.game_state
	for id in rows:
		if s.commands.has(id):
			var stats := HQ.strength(s,[id])
			rows[id].set_text(2,UI.number(stats.people))
			rows[id].set_text(4,mission_text(s,id,true))
			rows[id].set_tooltip_text(4,mission_text(s,id)+"   /   %d formations" % stats.count)
		elif s.formations.has(id):
			var g: Dictionary = s.formations[id]
			var stock := GameState.Forces.resources(g,s.simulation_unix_time)
			rows[id].set_text(2,str(int(g.personnel)))
			rows[id].set_text(3,"%d%%" % (stock.y/100))
			rows[id].set_custom_color(3,Color("87dcc3") if stock.y>=6000 else Color("ffbd68"))
			var order: String = panel.layer.order_text(s,id) if g.origin else "Undeployed"
			if HQ.reserved(s,id):
				order = "Reserve / "+("Ready" if HQ.available(s,id) else order)
			rows[id].set_text(4,order)
			rows[id].set_tooltip_text(4,g.target.get("name",g.origin.get("name","Home reserve")))
	inspect()

func setup(owner_panel) -> void:
	panel = owner_panel
	var row = panel.row(self)
	for level in HQ.ORDER.slice(1):
		level_picker.add_item(HQ.LEVELS[level],level)
	row.add_child(level_picker)
	UI.nav(row,"Forces","Create an empty headquarters",func(): make(level_picker.get_selected_id()),"Create HQ")
	UI.expand(label)
	label.max_length = 32
	label.placeholder_text = "Call sign"
	label.custom_minimum_size.x = 160
	row.add_child(label)
	panel.button(row,"Rename",rename_selected)
	tree.select_mode = Tree.SELECT_MULTI
	tree.hide_root = true
	tree.columns = 5
	tree.column_titles_visible = true
	for i in 5:
		tree.set_column_title(i,["Formation","Echelon","Personnel","Ready","Mission / orders"][i])
		tree.set_column_title_alignment(i,HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i,[215,102,96,66,175][i])
	tree.add_theme_constant_override("v_separation",9)
	tree.add_theme_constant_override("item_margin",23)
	tree.add_theme_color_override("font_selected_color",Color("ffdb94"))
	tree.set_column_expand_ratio(0,3)
	tree.set_column_expand_ratio(1,2)
	tree.custom_minimum_size.y = 210
	tree.size_flags_vertical = SIZE_EXPAND_FILL
	tree.item_mouse_selected.connect(context_menu)
	tree.multi_selected.connect(func(_a,_b,_c): inspect())
	tree.set_drag_forwarding(begin_drag,accept_drag,drop)
	tree.tooltip_text = "Ctrl-click to select peers. Drag onto a headquarters or choose a destination below."
	add_child(tree)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.modulate = UI.MINT
	add_child(info)
	var actions = panel.row(self)
	destination.fit_to_longest_item = false
	destination.custom_minimum_size.x = 240
	actions.add_child(destination)
	panel.button(actions,"Assign",assign)
	panel.button(actions,"Detach",confirm_move.bind(""))
	panel.button(actions,"Locate",locate)
	apply = panel.button(actions,"Confirm move",commit)
	apply.disabled = true
	setup_operations()
	destination.item_selected.connect(func(_i):
		apply.disabled = true
		member_ids.clear())

func setup_operations() -> void:
	var ops := UI.row(self,8)
	for kind in HQ.MISSIONS:
		mission.add_item(kind)
	mission.tooltip_text = "Inherit removes the local assignment. Hold protects current positions. Reserve holds the whole branch."
	mission.item_selected.connect(func(_i): show_target())
	ops.add_child(mission)
	UI.expand(place)
	place.clip_text = true
	place.mouse_filter = MOUSE_FILTER_PASS
	place.modulate = UI.MUTED
	ops.add_child(place)
	battles.fit_to_longest_item = false
	UI.expand(battles)
	ops.add_child(battles)
	set_task = UI.nav(ops,"Political","Store the objective without changing current orders",assign_task,"Set mission")
	send = UI.nav(ops,"Intercept","Send idle deployed subordinates using the stored mission. Moving, engaged and reserve units stay committed.",dispatch,"Dispatch")
	reserve = UI.nav(ops,"Forces","Hold selected formations out of command dispatch and reinforcement requests",toggle_reserve,"Reserve")
	show_target()
	panel.game.battle_view_changed.connect(func(_active):
		if is_visible_in_tree():
			show_target()
			refresh_orders())

func show_target() -> void:
	var kind: String = HQ.MISSIONS[mission.selected]
	place.visible = kind!="Support"
	battles.visible = not place.visible
	if kind=="Support":
		battles.clear()
		var s: GameState = panel.game.game_state
		for key in s.battles:
			if s.formations[s.battles[key].participants[0]].owner==s.selected_country_id:
				battles.add_item(s.battles[key].site.name+" / "+key.trim_prefix("battle_field_"))
				battles.set_item_metadata(battles.item_count-1,key)
		if not battles.item_count:
			battles.add_item("No friendly battles")
		return
	var point: Dictionary = panel.layer.view.location
	if kind in ["Move","Defend"]:
		place.text = "%s  %.2f, %.2f" % [point.area_name,point.latitude,point.longitude] if point.has("area_name") else "Select land on Earth first"
	else:
		place.text = {"Hold":"Hold current positions","Reserve":"Hold entire branch","Inherit":"Use parent mission"}[kind]
	place.tooltip_text = place.text

func assign_task() -> void:
	var ids := selection()
	if ids.size()!=1:
		return
	var kind: String = HQ.MISSIONS[mission.selected]
	var location: Dictionary = panel.layer.view.location
	var pos := GameState.Forces.xy(location) if location.has("area_name") else Vector2.INF
	var key := str(battles.get_item_metadata(battles.selected)) if battles.selected>=0 else ""
	if not HQ.assign(panel.game,ids[0],kind,pos,key):
		panel.notice.text = "Choose accessible land on Earth or a friendly battle that is not withdrawing."
		return
	panel.notice.text = "Mission saved. Dispatch sends eligible units. Existing orders continue."
	refresh_orders()

func dispatch() -> void:
	var ids := selection()
	if ids.size()==1:
		var sent := HQ.dispatch(panel.game,ids[0])
		panel.notice.text = "%d orders accepted. Only idle, deployed units with access and a valid route can respond." % sent
		refresh_orders()

func toggle_reserve() -> void:
	var s: GameState = panel.game.game_state
	var ids := selection()
	var held := ids.all(func(id): return HQ.record(s,id).get("reserve",false))
	if HQ.set_reserve(s,ids,not held):
		panel.notice.text = "Personal designation cleared. Parent reserve orders still apply." if held else "Held in reserve. Current orders continue."
		refresh_orders()

func mission_text(s: GameState, id: String, compact := false) -> String:
	var source := HQ.authority(s,id)
	if source=="":
		return "Unassigned"
	var task: Dictionary = s.commands[source].objective
	var text: String = task.kind
	if task.has("point"):
		text += " / "+task.point.name
	if task.has("battle"):
		text += " / "+task.battle.trim_prefix("battle_field_")
	if source==id:
		return text
	return "^ "+text if compact else text+" (inherited)"

func context_menu(pos: Vector2, mouse_button: int) -> void:
	if mouse_button!=MOUSE_BUTTON_RIGHT:
		return
	var popup := PopupMenu.new()
	add_child(popup)
	popup.add_item("Locate on Earth")
	popup.add_item("Detach from command")
	popup.add_item("Rename")
	popup.index_pressed.connect(func(i):
		match i:
			0: locate()
			1: confirm_move("")
			2: label.grab_focus()
	)
	popup.popup_hide.connect(popup.queue_free)
	popup.position = Vector2i(tree.get_global_transform_with_canvas()*pos)
	popup.popup()

func draw_branch(root: TreeItem, parent: String) -> void:
	var s: GameState = panel.game.game_state
	for id in s.commands.keys()+s.formations.keys():
		var node := HQ.record(s,id)
		if node.owner!=s.selected_country_id or node.get("hq","")!=parent:
			continue
		var item := tree.create_item(root)
		rows[id] = item
		item.set_metadata(0,id)
		for col in range(1,5):
			item.set_selectable(col,false)
		item.set_tooltip_text(0,HQ.title(s,id))
		item.set_text(0,HQ.title(s,id))
		var level := HQ.rank_of(s,id)
		item.set_text(1,HQ.LEVELS[level] if level else node.kind.capitalize())
		if level:
			item.set_custom_color(0,Color("73e6cd"))
			draw_branch(item,id)

func rebuild() -> void:
	member_ids = []
	apply.disabled = true
	rows.clear()
	tree.clear()
	draw_branch(tree.create_item(),"")
	destination.clear()
	show_target()
	var s: GameState = panel.game.game_state
	for id in s.commands:
		if s.commands[id].owner==s.selected_country_id:
			destination.add_item(HQ.title(s,id))
			destination.set_item_metadata(destination.item_count-1,id)
	refresh_orders()

func selection() -> Array:
	var ids := []
	var item := tree.get_next_selected(null)
	while item:
		ids.append(item.get_metadata(0))
		item = tree.get_next_selected(item)
	return ids

func inspect() -> void:
	var s: GameState = panel.game.game_state
	var ids := selection()
	if ids!=member_ids:
		member_ids = []
		apply.disabled = true
	var single_hq := ids.size()==1 and s.commands.has(ids[0])
	set_task.disabled = not single_hq
	mission.disabled = not single_hq
	reserve.disabled = ids.is_empty() or not ids.all(func(id): return s.formations.has(id))
	reserve.text = "Release" if not reserve.disabled and ids.all(func(id): return s.formations[id].get("reserve",false)) else "Reserve"
	var source := HQ.authority(s,ids[0]) if single_hq else ""
	send.disabled = source=="" or HQ.reserved(s,ids[0]) or s.commands[source].objective.kind in ["Hold","Reserve"]
	if ids.is_empty():
		info.text = "Select a headquarters to assign a mission or select formations to designate reserves."
		return
	var stats := HQ.strength(s,ids)
	var vehicles := 0
	for k in ["main_battle_tank","dragoon","btr82at"]:
		vehicles += int(stats.equipment.get(k,0))
	var parent: String = HQ.record(s,ids[0]).get("hq","")
	var context := "Independent" if parent=="" else "Under "+HQ.title(s,parent)
	if ids.size()>1:
		context = "%d selected" % ids.size()
	else:
		context += "    /    "+mission_text(s,ids[0])
	info.text = context+"    /    Reserves %d    /    %d available\n" % [stats.held,stats.ready]
	info.text += "%d units     %s personnel     %d kits     %d vehicles     Mean supply %d%%" % [stats.count,UI.number(stats.people),stats.equipment.get("rifle_squad",0),vehicles,stats.supply/(100.0*maxi(1,stats.count))]

func make(level: int) -> void:
	var s: GameState = panel.game.game_state
	HQ.create(s,s.selected_country_id,level)
	rebuild()
	destination.select(destination.item_count-1)

func rename_selected() -> void:
	var ids := selection()
	if ids.size()==1 and HQ.rename(panel.game.game_state,ids[0],label.text):
		label.clear()
		rebuild()
		select_ids(ids)
		panel.layer.update_status()
	else:
		panel.notice.text = "Select one unit and enter a call sign."

func locate() -> void:
	var ids := selection()
	if ids.size()==1 and panel.game.game_state.formations.has(ids[0]):
		panel.selected = ids[0]
		panel.focus_group()
	else:
		panel.notice.text = "Select one subordinate formation to locate it."

func assign() -> void:
	if destination.selected>=0:
		confirm_move(destination.get_item_metadata(destination.selected))
	else:
		panel.notice.text = "Create a higher headquarters before assigning units."

func confirm_move(id: String) -> void:
	member_ids = selection()
	target = id
	var s: GameState = panel.game.game_state
	apply.disabled = true
	if not HQ.can_attach(s,s.selected_country_id,member_ids,id):
		member_ids = []
		panel.notice.text = "Select units and a headquarters of a higher echelon."
		return
	apply.disabled = false
	panel.notice.text = "Confirm move of %d to %s. Command only. No travel."%[member_ids.size(),"independent command" if id=="" else HQ.title(panel.game.game_state,id)]

func commit() -> void:
	var s: GameState = panel.game.game_state
	if not apply.disabled and member_ids==selection() and HQ.attach(s,s.selected_country_id,member_ids,target):
		panel.layer.update_status()
		panel.notice.text = "Command updated. Select an HQ to set its mission."
		var moved := member_ids
		rebuild()
		select_ids(moved)
	else:
		panel.notice.text = "Choose a higher headquarters and confirm the transfer."

func begin_drag(pos: Vector2):
	var item := tree.get_item_at_position(pos)
	if item and item.get_metadata(0) in selection():
		tree.drop_mode_flags = Tree.DROP_MODE_ON_ITEM
		return selection()
	return null

func accept_drag(pos: Vector2, data) -> bool:
	var item := tree.get_item_at_position(pos)
	return item!=null and data is Array and data==selection() and panel.game.game_state.commands.has(item.get_metadata(0))

func drop(pos: Vector2, _data) -> void:
	confirm_move(tree.get_item_at_position(pos).get_metadata(0))
