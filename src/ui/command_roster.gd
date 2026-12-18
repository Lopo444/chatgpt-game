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

func select_ids(ids: Array) -> void:
	tree.deselect_all()
	for id in ids:
		if rows.has(id):
			rows[id].select(0)
	inspect()

func refresh_orders() -> void:
	var s: GameState = panel.game.game_state
	for id in rows:
		if s.formations.has(id):
			var g: Dictionary = s.formations[id]
			var stock := GameState.Forces.resources(g,s.simulation_unix_time)
			rows[id].set_text(2,str(int(g.personnel)))
			rows[id].set_text(3,"%d%%" % (stock.y/100))
			rows[id].set_custom_color(3,Color("87dcc3") if stock.y>=6000 else Color("ffbd68"))
			rows[id].set_text(4,panel.layer.order_text(s,id))
			rows[id].set_tooltip_text(4,g.target.get("name",g.origin.get("name","Home reserve")))
	inspect()

func setup(owner_panel) -> void:
	panel = owner_panel
	var row = panel.row(self)
	for level in range(1,4):
		panel.button(row,"+ "+HQ.LEVELS[level],make.bind(level))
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
		tree.set_column_title(i,["Formation","Echelon","Personnel","Ready","Orders"][i])
		tree.set_column_title_alignment(i,HORIZONTAL_ALIGNMENT_LEFT)
		tree.set_column_custom_minimum_width(i,[230,112,100,72,134][i])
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
	info.modulate = Color("95dcca")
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
	destination.item_selected.connect(func(_i):
		apply.disabled = true
		member_ids.clear())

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
			var children := HQ.leaves(s,id)
			var count := children.size()
			var people := 0
			for leaf in children:
				people += int(s.formations[leaf].personnel)
			item.set_text(2,str(people))
			item.set_text(4,"%d unit%s"%[count,"" if count==1 else "s"])
			draw_branch(item,id)

func rebuild() -> void:
	member_ids = []
	apply.disabled = true
	rows.clear()
	tree.clear()
	draw_branch(tree.create_item(),"")
	destination.clear()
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
	var leaves := {}
	for id in ids:
		for leaf in HQ.leaves(s,id):
			leaves[leaf] = true
	var people := 0
	var kits := 0
	var vehicles := 0
	var supply := 0
	for id in leaves:
		var g: Dictionary = s.formations[id]
		people += int(g.personnel)
		kits += int(g.equipment.rifle_squad)
		for k in ["main_battle_tank","dragoon","btr82at"]:
			vehicles += int(g.equipment.get(k,0))
		supply += GameState.Forces.resources(g,s.simulation_unix_time).x
	if ids.is_empty():
		info.text = "Select a command to inspect its subordinate strength."
		return
	var parent: String = HQ.record(s,ids[0]).get("hq","")
	var context := "Independent" if parent=="" else "Under "+HQ.title(s,parent)
	if ids.size()>1:
		context = "%d selected" % ids.size()
	info.text = context+"    /    %d personnel     %d kits     %d vehicles     Mean supply %d%%" % [people,kits,vehicles,supply/(100.0*maxi(1,leaves.size()))]

func make(level: int) -> void:
	var s: GameState = panel.game.game_state
	HQ.create(s,s.selected_country_id,level)
	rebuild()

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
	if member_ids.is_empty() or (id!="" and member_ids.any(func(child): return HQ.rank_of(s,id)!=HQ.rank_of(s,child)+1)):
		member_ids = []
		panel.notice.text = "Select units and a headquarters exactly one level above them."
		return
	apply.disabled = false
	panel.notice.text = "Confirm move of %d to %s. Command only. No travel."%[member_ids.size(),"independent command" if id=="" else HQ.title(panel.game.game_state,id)]

func commit() -> void:
	var s: GameState = panel.game.game_state
	if not apply.disabled and member_ids==selection() and HQ.attach(s,s.selected_country_id,member_ids,target):
		panel.layer.update_status()
		panel.notice.text = "Command updated. Use Battles to dispatch support."
		rebuild()
	else:
		panel.notice.text = "Select peers and assign to the next higher level first."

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
