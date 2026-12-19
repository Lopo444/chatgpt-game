extends Control
var field
const Deck = preload("res://src/ui/rts_hud_palette.gd")
var map_frame: PanelContainer
var overview_frame: PanelContainer
var pause_button: Button
var detail_frame: PanelContainer
var orders_frame: PanelContainer
var selection_frame: PanelContainer
var squad_frame: PanelContainer
var menu_frame: PanelContainer
var strip_frame: PanelContainer
var drawer_toggle: Button
var request_button: Button
var map_title := Label.new()
var squad_list := VBoxContainer.new()
var squad_buttons: Dictionary = {}
var squad_clock := 0.0
var drawer_open := false
var group_view: Label
var attribution: Label
var overview := Label.new()
var control_badge := Label.new()
var status := Label.new()
var detail := Label.new()
var unit_title: Label
var unit_health := ProgressBar.new()
var unit_gauge := HBoxContainer.new()
var health_label: Label
var squad_scroll: ScrollContainer
var roster := HBoxContainer.new()
var map := Control.new()
var menu := VBoxContainer.new()
var sector: OptionButton
var entry: HBoxContainer
var support: OptionButton
var feedback := Label.new()
var waves: OptionButton
var blocked := {}
var last_ids := []
var last_pool := []
var buttons := {}
var crew_panel := VBoxContainer.new()
var stations := HBoxContainer.new()
var crew_hint := Label.new()
var strip := HBoxContainer.new()
var group_strip := VBoxContainer.new()
var group_buttons: Array[Button] = []
var control_groups := {}
var commands := GridContainer.new()
var tick := 0.0
var signature := ""
const MINT := Color("80e6ce")
const GOLD := Color("ffce80")

func box(rect: Rect2, content: Control, tactical := true) -> PanelContainer:
	var panel := PanelContainer.new()
	add_child(panel)
	panel.position = rect.position
	panel.size = rect.size
	var style := StyleBoxFlat.new()
	style.bg_color = Color("0a1826ed")
	style.set_content_margin_all(10)
	style.set_corner_radius_all(5)
	style.border_width_top = 2
	style.border_color = Color("49948d")
	panel.add_theme_stylebox_override("panel",Deck.panel() if tactical else style)
	panel.add_child(content)
	return panel

func action(parent: Control, title: String, callback: Callable, hint := "", glyph := "") -> Button:
	var button := Button.new()
	button.text = title
	button.tooltip_text = hint
	button.custom_minimum_size.y = 32
	button.add_theme_font_size_override("font_size",14)
	button.focus_mode = FOCUS_NONE
	Deck.button(button,glyph)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func setup(game) -> void:
	field = game
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	map_frame = box(Rect2(14,40,182,182),map)
	map_title.text = "SECTOR MAP  /  N"
	map_title.modulate = Deck.ACCENT
	map_title.add_theme_font_size_override("font_size",13)
	map_title.position = Vector2(18,17)
	map_title.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(map_title)
	if field.campaign.is_empty() and get_tree().current_scene==field:
		sector = OptionButton.new()
		sector.position = Vector2(14,230)
		sector.size = Vector2(185,32)
		sector.focus_mode = FOCUS_NONE
		sector.add_theme_font_size_override("font_size",13)
		var options := {"local":"1 km · Local","sector":"2 km · Sector","region":"4 km · Region","theater":"8 km · Experimental","bavaria":"Bavaria · 2 km","ukraine":"Ukraine · 2 km"}
		for key in options:
			if key in ["bavaria","ukraine"] and (OS.get_environment("FIELD_PORTABLE")=="1" or not FileAccess.file_exists("res://assets/local_detail/geography/"+key+".json")):
				continue
			sector.add_item(options[key])
			sector.set_item_metadata(sector.item_count-1,key)
			if key==field.map_size:
				sector.select(sector.item_count-1)
		sector.item_selected.connect(func(i):field.call_deferred("switch_sector",sector.get_item_metadata(i)))
		add_child(sector)
		if field.battlefield_generator.district and not field.battlefield_generator.district.origin.is_empty():
			attribution = Label.new()
			attribution.text = "© OpenStreetMap contributors\nODbL 1.0 · Geofabrik"
			attribution.add_theme_font_size_override("font_size",12)
			attribution.add_theme_constant_override("outline_size",5)
			attribution.position = Vector2(15,267)
			attribution.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(attribution)
	map.get_parent().clip_contents = true
	map.draw.connect(draw_map)
	map.gui_input.connect(pan)
	build_squads()
	setup_control_groups()
	var header := HBoxContainer.new()
	overview_frame = box(Rect2(340,14,600,72),header)
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(overview)
	pause_button = action(header,"Pause",toggle_pause,"Space / Pause or resume","pause")
	pause_button.custom_minimum_size.x = 80
	pause_button.add_theme_font_size_override("font_size",12)
	overview.clip_text = true
	overview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	overview.add_theme_font_size_override("font_size",14)
	overview.mouse_filter = MOUSE_FILTER_IGNORE
	overview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overview.modulate = Deck.ACCENT
	box(Rect2(435,89,410,48),control_badge,false)
	control_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	control_badge.add_theme_font_size_override("font_size",15)
	control_badge.mouse_filter = MOUSE_FILTER_IGNORE
	control_badge.get_parent().mouse_filter = MOUSE_FILTER_IGNORE
	control_badge.get_parent().hide()
	drawer_toggle = action(self,"Reinforcements" if field.campaign.is_empty() else "Field support",toggle_drawer,
		"Show or hide reserves and arrival controls","box")
	drawer_toggle.toggle_mode = true
	menu_frame = box(Rect2(1040,156,226,100),menu)
	menu_frame.hide()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.modulate = GOLD
	menu.add_child(status)
	if field.campaign.is_empty():
		for category in field.purchases:
			var heading := Label.new()
			heading.text = category.to_upper()
			heading.modulate = MINT
			menu.add_child(heading)
			for title in field.purchases[category]:
				var spec: Dictionary = field.purchases[category][title]
				var b := action(menu,"%s   /   %d" % [title,spec.cost],buy.bind(category,title),"%d units   /   %d seconds to south zone" % [spec.count,spec.delay])
				buttons[b] = spec
		action(menu,"Pause / resume",toggle_pause,"Space   /   Queue before resuming")
	else:
		support = OptionButton.new()
		support.fit_to_longest_item = false
		support.clip_text = true
		menu.add_child(support)
		request_button = action(menu,"Request support",request_support,"Dispatch an idle formation from Earth")
		waves = OptionButton.new()
		waves.fit_to_longest_item = false
		waves.clip_text = true
		waves.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		menu.add_child(waves)
		entry = HBoxContainer.new()
		menu.add_child(entry)
		for lane in [-1,0,1]:
			action(entry,["West","Mid","East"][lane+1],land.bind(lane),"Attempt safe entry on the friendly edge")
		entry.hide()
	var blood := OptionButton.new()
	for label in ["Blood / Off","Blood / Reduced","Blood / Full"]:
		blood.add_item(label)
	blood.select(field.effects.blood)
	blood.focus_mode = FOCUS_NONE
	blood.item_selected.connect(field.effects.set_blood)
	menu.add_child(blood)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size",12)
	feedback.custom_minimum_size.y = 31
	feedback.max_lines_visible = 2
	feedback.modulate = Deck.MUTED
	box(Rect2(340,94,600,82),crew_panel,false)
	crew_panel.get_parent().hide()
	crew_panel.add_child(stations)
	for i in 4:
		var seat := action(stations,"",field.orders.command.bind(KEY_1+i),"Stand down, return or dismount this crew member")
		seat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crew_hint.add_theme_font_size_override("font_size",13)
	crew_hint.modulate = MINT
	crew_panel.add_child(crew_hint)
	var inspector := VBoxContainer.new()
	inspector.mouse_filter = MOUSE_FILTER_IGNORE
	detail_frame = box(Rect2(14,580,312,126),inspector)
	unit_title = heading(inspector,"UNIT INSPECTOR")
	unit_title.clip_text = true
	unit_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	unit_title.add_theme_font_size_override("font_size",15)
	unit_gauge.mouse_filter = MOUSE_FILTER_IGNORE
	inspector.add_child(unit_gauge)
	health_label = heading(unit_gauge,"HP")
	health_label.modulate = Deck.MUTED
	unit_health.show_percentage = false
	unit_health.mouse_filter = MOUSE_FILTER_IGNORE
	unit_health.custom_minimum_size.y = 7
	unit_health.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var fill := StyleBoxFlat.new()
	fill.bg_color = Deck.ACCENT
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("3c4432")
	unit_health.add_theme_stylebox_override("fill",fill)
	unit_health.add_theme_stylebox_override("background",backing)
	unit_gauge.add_child(unit_health)
	unit_gauge.hide()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.max_lines_visible = 3
	detail.custom_minimum_size.y = 54
	detail.mouse_filter = MOUSE_FILTER_IGNORE
	inspector.add_child(detail)
	detail_frame.mouse_filter = MOUSE_FILTER_IGNORE
	var context_scroll := ScrollContainer.new()
	context_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	context_scroll.custom_minimum_size.y = 27
	strip_frame = box(Rect2(338,536,620,44),context_scroll)
	context_scroll.add_child(strip)
	for entry in [["Squad T",KEY_T],["Detach J",KEY_J],["Pose C",KEY_C],["Gun Y",KEY_Y],["Reload R",KEY_R],["Direct V",KEY_V],["Walk L",KEY_L],["Gap Z",KEY_Z],["Load N",KEY_N],["Unload O",KEY_O],["Supply M",KEY_M],["Repair P",KEY_P]]:
		var caption: String = entry[0]
		var b := action(strip,caption,field.orders.command.bind(entry[1]),caption,"view" if entry[1]==KEY_V else "")
		b.custom_minimum_size.y = 26
		b.add_theme_font_size_override("font_size",12)
	detail.add_theme_font_size_override("font_size",14)
	var column := VBoxContainer.new()
	selection_frame = box(Rect2(338,580,496,126),column)
	group_view = heading(column,"SELECTION")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 42
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	scroll.add_child(roster)
	column.add_child(feedback)
	commands.columns = 3
	var order_column := VBoxContainer.new()
	orders_frame = box(Rect2(846,580,420,126),order_column)
	heading(order_column,"ORDERS  /  RIGHT-CLICK TO SEND")
	order_column.add_child(commands)
	action(commands,"Stop",stop_units,"Clear queued movement","stop")
	action(commands,"Attack move",func(): field.attack_move_enabled = not field.attack_move_enabled,"G / Toggle attack move","move").toggle_mode = true
	action(commands,"Stance",field._cycle_stance,"H / Change fire stance","stance")
	action(commands,"Garrison",func(): field.boarding = not field.boarding,"B / Choose a building","inside").toggle_mode = true
	action(commands,"Exit",field.evacuate,"X / Cancel entry or leave","outside")
	action(commands,"Select all",select_all,"Select all available friendly units","select")
	for b in commands.get_children():
		b.custom_minimum_size.x = 85
		b.add_theme_font_size_override("font_size",12)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(layout_rts)
	layout_rts()

func heading(parent: Container, title: String) -> Label:
	var label := Label.new()
	label.text = title
	label.modulate = Deck.ACCENT
	label.add_theme_font_size_override("font_size",12)
	label.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func set_rect(control: Control, x: float, y: float, w: float, h: float) -> void:
	control.position = Vector2(x,y)
	control.size = Vector2(w,h)

func layout_rts() -> void:
	if not orders_frame:
		return
	var w := size.x
	var h := size.y
	var left := clampf(w*.24,250.,320.)
	var right := clampf(w*.245,285.,340.)
	var middle := maxf(180.,w-left-right-44.)
	var base := h-138.
	set_rect(detail_frame,14,base,left,124)
	set_rect(selection_frame,left+22.,base,middle,124)
	set_rect(orders_frame,w-right-14.,base,right,124)
	set_rect(strip_frame,left+22.,base-48.,middle,42)
	set_rect(group_strip.get_parent(),14,base-64.,left,58)
	var squad_top := 313. if attribution else (270. if sector else 230.)
	var squad_height := clampf(58.+32.*squad_buttons.size(),112.,maxf(112.,base-squad_top-72.))
	set_rect(squad_frame,14,squad_top,182,squad_height)
	var status_width := minf(600.,w-450.)
	set_rect(overview_frame,(w-status_width)*.5,14,status_width,57)
	set_rect(control_badge.get_parent(),w*.5-205.,89,410,48)
	set_rect(crew_panel.get_parent(),w*.5-300.,80,600,82)
	var drawer_y := 136. if not field.campaign.is_empty() else 14.
	set_rect(drawer_toggle,w-246.,drawer_y,232,33)
	set_rect(menu_frame,w-246.,drawer_y+39.,232,100.)

func toggle_pause() -> void:
	if field.ended:
		return
	if field.host:
		field.host.manager.toggle_pause()
	else:
		field.paused = not field.paused
	refresh(1.)

func toggle_drawer() -> void:
	drawer_open = not drawer_open
	drawer_toggle.set_pressed_no_signal(drawer_open)
	menu_frame.visible = drawer_open and not field.orders.actor
	fit_drawer.call_deferred()

func fit_drawer() -> void:
	if menu_frame.visible:
		menu_frame.size = Vector2(232.,menu_frame.get_combined_minimum_size().y)

func build_squads() -> void:
	var panel := VBoxContainer.new()
	squad_frame = box(Rect2(14,230,182,275),panel)
	heading(panel,"QUICK SELECT")
	squad_scroll = ScrollContainer.new()
	squad_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	squad_scroll.custom_minimum_size.y = 44
	squad_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(squad_scroll)
	squad_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_scroll.add_child(squad_list)
	var hint := heading(panel,"DOUBLE-CLICK TO FOCUS")
	hint.modulate = Deck.MUTED
	hint.add_theme_font_size_override("font_size",10)

func squad_key(unit) -> String:
	if unit.kind=="infantry" and unit.kit.squad>0 and not unit.kit.detached:
		return "squad:%d" % unit.kit.squad
	return "unit:%d" % unit.tactical_id

func refresh_squads() -> void:
	if squad_clock>0.:
		return
	squad_clock = .24
	var previous_count := squad_buttons.size()
	var groups := {}
	var marked := {}
	for unit in field.units:
		if unit.team!=0 or not unit.deployed():
			continue
		var key := squad_key(unit)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(unit)
		if unit.selected:
			marked[key] = int(marked.get(key,0))+1
	for key in squad_buttons.keys():
		if not groups.has(key):
			var old: Button = squad_buttons[key]
			squad_list.remove_child(old)
			old.queue_free()
			squad_buttons.erase(key)
	for key in groups:
		var units: Array = groups[key]
		var lead = units[0]
		var squad: bool = key.begins_with("squad:")
		var title := "Squad %02d" % lead.kit.squad if squad else "%s #%d" % [lead.kit.spec.name,lead.tactical_id]
		if not squad_buttons.has(key):
			var badge := "squad" if squad else "vehicle" if lead.kind=="vehicle" else "person"
			var chip := action(squad_list,"",select_squad_card.bind(key),title,badge)
			chip.custom_minimum_size.y = 27
			chip.alignment = HORIZONTAL_ALIGNMENT_LEFT
			chip.add_theme_font_size_override("font_size",12)
			chip.clip_text = true
			chip.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			chip.toggle_mode = true
			chip.gui_input.connect(focus_squad_card.bind(key))
			squad_buttons[key] = chip
		var chip: Button = squad_buttons[key]
		chip.text = "%s  /  %d" % [title,units.size()] if squad else title
		chip.tooltip_text = "%s / %d available / Double-click to focus" % [title,units.size()]
		chip.set_pressed_no_signal(marked.has(key))
	if previous_count!=squad_buttons.size():
		layout_rts()

func select_squad_card(key: String) -> void:
	if field.orders.actor or field.ended:
		return
	var members: Array = field.units.filter(func(u): return u.team==0 and u.deployed() and squad_key(u)==key)
	if not members.is_empty():
		select_group(members)
		field.feedback = "%d selected" % members.size()
		squad_clock = 0.
		refresh(1.)

func focus_squad_card(event: InputEvent, key: String) -> void:
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.double_click and event.pressed and not field.orders.actor and not field.ended:
		select_squad_card(key)
		if not field.selected.is_empty():
			var lead = field.selected[0]
			var direction: Vector3 = -field.camera.global_basis.z
			var offset: Vector3 = direction*field.camera_position.y/maxf(-direction.y,.15)
			field.camera_position.x = lead.position.x-offset.x
			field.camera_position.z = lead.position.z-offset.z
			field._update_camera()

func setup_control_groups() -> void:
	box(Rect2(14,271,294,74),group_strip)
	var hint := Label.new()
	hint.text = "GROUPS  /  CTRL+# SAVE  /  SHIFT+# SELECT"
	hint.add_theme_font_size_override("font_size",12)
	hint.modulate = Deck.ACCENT
	group_strip.add_child(hint)
	var row := HBoxContainer.new()
	group_strip.add_child(row)
	for slot in range(1,10):
		var chip := action(row,str(slot),recall_control_group.bind(slot),"Ctrl + %d assigns the current selection" % slot)
		chip.custom_minimum_size = Vector2(0,26)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.disabled = true
		group_buttons.append(chip)

func available_group_members(candidates: Array) -> Array:
	var available := []
	for unit in candidates:
		if is_instance_valid(unit) and unit.get_parent() == field and unit.team == 0 and unit.deployed() and not available.has(unit):
			available.append(unit)
	return available

func assign_control_group(slot: int) -> void:
	if field.orders.actor or field.ended or slot < 1 or slot > group_buttons.size():
		return
	var choices := available_group_members(field.selected)
	if choices.is_empty():
		field.feedback = "Select units before assigning group %d" % slot
		return
	control_groups[slot] = choices
	var chip := group_buttons[slot-1]
	chip.disabled = false
	chip.modulate = MINT
	chip.tooltip_text = "%d assigned  /  Click or Shift + %d to select" % [choices.size(),slot]
	field.feedback = "Group %d saved / %d units" % [slot,choices.size()]

func recall_control_group(slot: int) -> void:
	if field.orders.actor or field.ended:
		return
	var choices := available_group_members(control_groups.get(slot,[]))
	if choices.is_empty():
		field.feedback = "Group %d has no available units" % slot
		return
	select_group(choices)
	field.feedback = "Group %d / %d selected" % [slot,field.selected.size()]

func buy(category: String,title: String) -> void:
	if field.purchase(category,title):
		field.feedback = title+" ordered"

func refresh_waves(s: GameState, record: Dictionary) -> void:
	var selected_id: String = waves.get_item_metadata(waves.selected) if waves.selected>=0 else ""
	var ids: Array = record.waves.keys()
	waves.visible = not ids.is_empty()
	entry.hide()
	status.text = "SUPPORT"
	status.modulate = GOLD
	if last_ids!=ids:
		last_ids = ids
		waves.clear()
		for id in ids:
			waves.add_item(id)
			waves.set_item_metadata(waves.item_count-1,id)
			if id==selected_id:
				waves.select(waves.item_count-1)
	for i in ids.size():
		var id: String = ids[i]
		var g: Dictionary = s.formations[id]
		var wave: Dictionary = record.waves[id]
		var label := "Arrived / choose entry"
		if blocked.has(id):
			label = blocked[id]
		if not g.target.is_empty():
			label = "Traveling / %dm" % ceili((wave.arrival-s.simulation_unix_time)/60.0)
		elif wave.sector!="":
			label = "Deployed / "+wave.sector
		var title := GameState.Command.title(s,id)+" / "+label
		if waves.get_item_text(i)!=title:
			waves.set_item_text(i,title)
		if i==waves.selected:
			var caption := "%d/%d   %s" % [i+1,ids.size(),GameState.Command.title(s,id)]
			if waves.text!=caption:
				waves.text = caption
			waves.tooltip_text = title
			entry.visible = g.target.is_empty() and wave.sector==""
			var items := PackedStringArray()
			for item in g.equipment:
				items.append("%d %s" % [g.equipment[item],item.replace("_"," ").replace("rifle squad","squad kits")])
			status.modulate = GOLD if blocked.has(id) else MINT
			status.text = "%s / %d people\n%s\n%s" % [GameState.Forces.templates[g.kind].name,g.personnel,", ".join(items),label]

func land(lane: int) -> void:
	var host = field.host
	if waves.selected<0:
		return
	var id: String = waves.get_item_metadata(waves.selected)
	var record: Dictionary = field.campaign
	if id not in record.waves or id in record.participants:
		return
	if host.manager.deploy_support(host.key,lane,id):
		blocked.erase(id)
		field.feedback = "Wave deployed"
	else:
		var g: Dictionary = host.manager.game_state.formations[id]
		if g.target:
			field.feedback = "Still traveling"
			return
		blocked[id] = "Blocked / "+["West","Mid","East"][lane+1]
		if field.units.size()+preload("res://src/military/engagement.gd").roster(g).size()>field.unit_limit:
			field.feedback = "Field capacity reached. Wait for space."
		elif not host.manager.routes.access(g.owner,record.site.adm0):
			field.feedback = "Land access denied."
		else:
			field.feedback = "No safe route or space. Retry or switch sector."

func request_support() -> void:
	if support.selected>=0:
		var host = field.host
		field.feedback = "Support en route" if host.manager.reinforce(host.key,support.get_item_metadata(support.selected)) else "No valid route"

func stop_units() -> void:
	for unit in field.selected:
		if not unit.seated:
			field.release_slot(unit.tactical_id-1)
			unit.intent = Vector3.INF
			unit.autonomy = 0
			unit.task = "Hold"
			unit.path.clear()
			unit.move_goal = unit.position
			unit.target = null

func select_group(candidates: Array) -> void:
	for previous in field.selected:
		if is_instance_valid(previous):
			previous.select(false)
	field.selected.clear()
	for unit in candidates:
		if is_instance_valid(unit) and unit.deployed() and unit.team == 0 and field.units.has(unit) and not field.selected.has(unit):
			unit.select(true)
			field.selected.append(unit)

func select_all(only = null) -> void:
	if only!=null:
		for previous in field.selected:
			previous.select(false)
		field.selected.clear()
		if only.deployed() and only.team==0:
			only.select(true)
			field.selected.append(only)
		return
	field.selected.clear()
	for unit in field.units:
		var active: bool = unit.deployed() and unit.team==0 and (only==null or unit==only)
		unit.select(active)
		if active:
			field.selected.append(unit)

func intent_text(u) -> String:
	var route: bool = u.path_index<u.path.size()
	var state := "Holding"
	if u.seated:
		state = "Garrison"
	elif u.target and field.intel.observed(0,u.target):
		state = "Attacking" if u.position.distance_to(u.target.position)<=u.weapon_range else "Closing"
	elif u.replan_cooldown>0 or u.stuck_seconds>1.:
		state = "Replanning" if u.replan_cooldown<=0 else "Replanned"
	elif route:
		state = "Attack move" if u.attack_move else "Moving"
	var goal: Vector3 = u.move_goal if route else u.intent
	var label := "Hold position"
	if goal.is_finite():
		label = "Grid %d, %d" % [goal.x,goal.z]
		for point in field.objectives.objectives:
			if point.position.distance_to(goal)<32:
				label = point.name
				break
	var seen := 0
	var reports := 0
	for contact in field.intel.contacts[0].values():
		if field.intel.B.vec(contact.p).distance_to(u.position)<90:
			if contact.state=="observed":
				seen += 1
			else:
				reports += 1
	return "F6  %s  /  %s\n%s  /  %s\nNearby   %d seen   %d reports" % [field.tactics.MODES[u.autonomy],u.task,state,label,seen,reports]

func refresh(dt: float) -> void:
	squad_clock -= dt
	tick -= dt
	if tick>0:
		return
	tick = 0.1
	if sector:
		sector.disabled = field.time_elapsed>0 or not field.dispatch.is_empty() or not field.paused
	map.queue_redraw()
	queue_redraw()
	for i in 5:
		commands.get_child(i).disabled = field.selected.is_empty() or field.ended
	commands.get_child(3).disabled = field.ended or not field.selected.any(func(u): return u.kind=="infantry" and u.shelter<0)
	commands.get_child(4).disabled = field.ended or not field.selected.any(func(u): return u.shelter>=0)
	feedback.text = field.feedback
	if field.selected and not field.orders.actor:
		var lead = field.selected[0]
		var intent := intent_text(lead)
		feedback.tooltip_text = field.feedback+"\n"+intent
		feedback.text = (field.feedback+"  /  " if not field.feedback.is_empty() else "")+intent.get_slice("\n",1)
	else:
		feedback.tooltip_text = field.feedback
	if feedback.text.is_empty():
		feedback.text = "Drag to select  /  Right-click to move  /  V direct"
	commands.get_child(1).set_pressed_no_signal(field.attack_move_enabled)
	commands.get_child(3).set_pressed_no_signal(field.boarding)
	var obj = field.objectives
	var state := "PAUSED" if field.paused else "LIVE"
	if field.ended:
		state = ["VICTORY","DEFEAT","DRAW"][field.winner_team]
	overview.text = "%s     %02d:%02d     /     BLUE  %d       RED  %d\n%s" % [state,int(field.time_elapsed/60),int(field.time_elapsed)%60,obj.tickets[0],obj.tickets[1],obj.summary()]
	if not field.campaign.is_empty():
		var policy := "Cancel exit" if field.operation.retreat[0] else ("Auto exit" if field.operation.automatic else "Manual exit")
		overview.text = "%s   %02d:%02d   /   %s   /   F7 %s\n%s" % [state,int(field.time_elapsed/60),int(field.time_elapsed)%60,field.operation.orders[0],policy,obj.summary()]
	var actor = field.orders.actor
	var mode := "RTS COMMAND" if not actor else "DIRECT CONTROL"
	overview.text = mode+"   /   "+overview.text
	if field.campaign.is_empty():
		status.text = "RESERVES     %d CP" % obj.command_points[0]
		drawer_toggle.text = "Reinforcements  /  %d CP" % obj.command_points[0]
		if not field.dispatch.is_empty():
			status.text += "   /   %ds" % ceili(field.eta)
		for b in buttons:
			b.disabled = field.ended or not field.dispatch.is_empty() or buttons[b].cost>obj.command_points[0] or field.units.size()+buttons[b].count>field.unit_limit
	elif field.host:
		var s = field.host.manager.game_state
		var record = field.campaign
		refresh_waves(s,record)
		var pool := []
		for id in s.formations:
			var g: Dictionary = s.formations[id]
			if g.owner==s.selected_country_id and not g.origin.is_empty() and g.target.is_empty() and not s.engaged(id) and not GameState.Command.reserved(s,id) and g.personnel>0:
				pool.append(id)
		if pool!=last_pool:
			last_pool = pool
			support.clear()
			for id in pool:
				support.add_item(GameState.Command.title(s,id))
				support.set_item_metadata(support.item_count-1,id)
		support.visible = support.item_count>0
		request_button.visible = support.visible
		if support.item_count==0 and record.waves.is_empty():
			status.text += "   /   None available"
	var direct: bool = field.orders.first_person and actor and actor.kit.fire
	control_badge.get_parent().visible = direct and not field.ended
	if direct:
		control_badge.modulate = GOLD if field.paused else MINT
		var first_line := "FIRST PERSON   /   %s #%d" % [str(actor.kind).to_upper(),actor.tactical_id]
		var hint := "PAUSED   /   Space resume   /   V return to RTS" if field.paused else "V return to RTS   /   Space pause"
		control_badge.text = first_line+"\n"+hint
	var rts: bool = not field.orders.actor
	pause_button.text = "Resume" if field.paused else "Pause"
	pause_button.disabled = field.ended
	for panel in [map_frame,map_title,overview_frame,detail_frame]:
		panel.visible = not direct
	if sector:
		sector.visible = not direct
	if attribution:
		attribution.visible = not direct
	drawer_toggle.visible = rts
	menu_frame.visible = rts and drawer_open
	if menu_frame.visible:
		fit_drawer.call_deferred()
	strip_frame.visible = not direct and not field.selected.is_empty()
	strip_frame.position.y = size.y-(50 if field.orders.actor else 185)
	orders_frame.visible = rts
	squad_frame.visible = rts
	group_strip.get_parent().visible = rts and not field.ended
	selection_frame.visible = rts
	if rts:
		refresh_squads()
	group_view.text = "SELECTION  /  %d %s" % [field.selected.size(),"UNIT" if field.selected.size()==1 else "UNITS"]
	var ids := PackedStringArray()
	for u in field.selected:
		ids.append(str(u.tactical_id))
	var key := ",".join(ids)
	if key!=signature:
		signature = key
		for child in roster.get_children():
			roster.remove_child(child)
			child.queue_free()
		for u in field.selected:
			var name: String = u.kit.spec.name
			var chip := action(roster,"#%d" % u.tactical_id,select_all.bind(u),"%s / Select this unit" % name,
				"person" if u.kind=="infantry" else "vehicle")
			chip.custom_minimum_size.y = 29
	crew_panel.get_parent().hide()
	unit_title.text = "UNIT INSPECTOR"
	unit_gauge.hide()
	detail.text = "Drag to select  /  WASD pan\nV direct control  /  Space pause"
	if not field.selected.is_empty():
		var u = field.selected[0]
		var infantry: bool = u.kind=="infantry"
		for i in strip.get_child_count():
			strip.get_child(i).visible = (infantry and i<8) or i in [4,5,7] or (i>=8 and u.kit.spec.has("seats")) or (i==11 and not infantry)
		if u.kit.item=="main_battle_tank":
			var machine = u.kit.vehicle
			crew_panel.get_parent().show()
			for i in 4:
				stations.get_child(i).text = "%d  %s  %s" % [i+1,machine.spec.stations[i],machine.tag(i)]
			crew_hint.text = "N  Assign nearby    O  Exit    L  Hatch %s    V  Control    I  Crew view" % ("open" if machine.cover_open else "closed")
			for i in [5,6,8,9]:
				strip.get_child(i).show()
			strip.get_child(6).text = "Hatch L"
		else:
			strip.get_child(6).text = "Walk L"
		strip.get_child(1).text = "Join J" if u.kit.detached else "Detach J"
		strip.get_child(5).text = "RTS V" if field.orders.actor else "Direct V"
		var pose: String = ["Stand","Crouch","Prone"][u.kit.posture] if infantry else "Armor %d" % u.kit.spec.armor
		var group := "Detached" if u.kit.detached else "Squad %d" % u.kit.squad
		if u.kit.spec.has("seats"):
			group = "%d/%d aboard  %d ammo" % [field.Carriers.count(field,u),u.kit.spec.seats,u.cargo]
		var order := "Inside" if u.seated else ("Entering" if u.shelter>=0 else ("Attack" if u.target else ("Moving" if u.velocity.length()>0.1 else "Idle")))
		if not infantry:
			order += " / %s / %d spare" % [u.kit.condition(),u.kit.spares]
		if u.kit.item=="dragoon" and not field.orders.actor:
			feedback.text += "\nCtrl + RMB   Fire / Shift   Smoke"
		var title: String = u.kit.spec.name
		if u.presentation and u.presentation.finish:
			title = u.presentation.finish.model.capitalize()+" "+title
		unit_title.text = "%s  #%d" % [title,u.tactical_id]
		unit_title.tooltip_text = unit_title.text
		unit_gauge.show()
		health_label.text = "HP %d / %d" % [u.hp,u.max_hp]
		unit_health.max_value = u.max_hp
		unit_health.value = u.hp
		var state_text: String = group if infantry or u.kit.spec.has("seats") else ("Damaged" if u.hp<u.max_hp*0.5 else "Operational")
		var ammo: String = "Reload %.1fs" % u.kit.remaining if u.kit.remaining else "%d + %d" % [u.kit.rounds()[0],u.kit.rounds()[1]]
		var stance: String = ["Hold","Return fire","Fire at will"][u.stance]
		detail.text = "%s  /  %s  /  Stress %d%%\n%s  /  %s\n%s  /  %s" % [state_text,pose,u.suppression*100,u.kit.rule().name,ammo,order,stance]
		detail.tooltip_text = detail.text
	if field.boarding:
		unit_title.text = "GARRISON"
		detail.text = "Right-click a building.  /  B cancels."
	elif field.attack_move_enabled:
		detail.text += "   /   Attack move"

func project(p: Vector3) -> Vector2:
	return (Vector2(p.x,p.z)/field.battlefield_half+Vector2.ONE)*map.size*0.5

func pan(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var p: Vector2 = (event.position/map.size*2-Vector2.ONE)*field.battlefield_half
		field.camera_position.x = p.x
		field.camera_position.z = p.y
		var forward: Vector3 = -field.camera.global_basis.z
		var offset: Vector3 = forward*field.camera_position.y/maxf(-forward.y,0.1)
		field.camera_position.x -= offset.x
		field.camera_position.z -= offset.z
		field._update_camera()
		map.accept_event()

func draw_map() -> void:
	map.draw_rect(Rect2(Vector2.ZERO,map.size),Color("252b22"))
	for i in range(1,8):
		var stripe := float(i)/8.
		map.draw_line(Vector2(map.size.x*stripe,0),Vector2(map.size.x*stripe,map.size.y),Color("555d4544"))
		map.draw_line(Vector2(0,map.size.y*stripe),Vector2(map.size.x,map.size.y*stripe),Color("555d4544"))
	if field.battlefield_half>=1000:
		var depth: float = 226.*map.size.y/(2.*field.battlefield_half)
		var margin: float = 24.*map.size.y/(2.*field.battlefield_half)
		for side in 2:
			var y: float = margin if side else map.size.y-depth-margin
			map.draw_rect(Rect2(0,y,map.size.x,depth),Color("ae554348") if side else Color("278b8055"))
	for eye in field.intel.observers:
		map.draw_circle(project(eye[0]),eye[1]*map.size.x/(2*field.battlefield_half),Color("28474a"))
	for c in field.intel.contacts[0].values():
		if c.state!="observed":
			var at := project(field.intel.B.vec(c.p))
			var paint := Color(1.,.74,.32,clampf(.4+c.confidence,.4,1.))
			map.draw_circle(at,6 if c.source=="sound" else 4,paint,false,1.)
			if c.source=="sound":
				map.draw_string(ThemeDB.fallback_font,at+Vector2(-3,4),"?",0,-1,11,paint)
	if field.battlefield_half>=1000:
		map.draw_string(ThemeDB.fallback_font,Vector2(4,map.size.y*.46),"%d km" % (field.battlefield_half/500.),0,-1,12,Color.WHITE)
	var plan = field.battlefield_generator.district
	if plan:
		for road in plan.roads:
			var a := Vector3(road.a.x,0,road.a.y)
			var b := Vector3(road.b.x,0,road.b.y)
			map.draw_line(project(a),project(b),Color("637d79"),1.0)
	for item in field.obstacles:
		if item.has("garrison") and not item.destroyed:
			map.draw_rect(Rect2(project(item.position),Vector2.ONE*(1.5 if field.battlefield_half>=500 else 4.0)),Color("919b92"))
	for point in field.objectives.objectives:
		map.draw_circle(project(point.position),7,GOLD,false,2)
	for unit in field.units:
		if unit.deployed() and (unit.team==0 or field.intel.observed(0,unit)):
			var at := project(unit.position)
			var ink := Color.WHITE if unit.selected else (MINT if unit.team==0 else Color("ff856b"))
			if unit.kind=="infantry":
				map.draw_circle(at,3. if unit.selected else 2.,ink)
			else:
				map.draw_rect(Rect2(at-Vector2(2,2),Vector2(5,5)),ink,false,1.4)
	var eye: Vector3 = field.camera.global_position
	var facing: Vector3 = -field.camera.global_basis.z
	var look := Vector2(facing.x,facing.z).normalized()
	var focus := eye+facing*maxf(0.,eye.y)/maxf(.25,-facing.y)
	var marker := project(focus)
	map.draw_circle(marker,6,Deck.ACCENT,false,1.)
	map.draw_line(marker,marker+look*11.,Deck.ACCENT,1.4,true)

func draw_weapon(u) -> void:
	var kit = u.kit
	var font := ThemeDB.fallback_font
	var viewport := get_viewport_rect().size
	var center := viewport*.5
	var ink := Color("0b171dee")
	var accent := GOLD if kit.fire.mode(kit)=="safe" or kit.remaining>0 else MINT
	var base := viewport-Vector2(316,107)
	draw_rect(Rect2(base,Vector2(292,84)),ink)
	draw_rect(Rect2(base,Vector2(4,84)),accent)
	var name: String = kit.rule().name
	if kit.slot==0:
		name += "  /  "+kit.variant.capitalize()
	draw_string(font,base+Vector2(16,24),name.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("cad6d6"))
	draw_string(font,base+Vector2(15,65),"%02d" % kit.rounds()[0],HORIZONTAL_ALIGNMENT_LEFT,-1,36,Color.WHITE)
	draw_string(font,base+Vector2(72,63),"/ %03d" % kit.rounds()[1],HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color("a7baba"))
	var state: String = "RELOAD  %.1f" % kit.remaining if kit.remaining>0 else "[M]  "+kit.fire.mode(kit).to_upper()
	draw_string(font,base+Vector2(148,61),state,HORIZONTAL_ALIGNMENT_RIGHT,126,17,accent)
	if kit.remaining>0:
		draw_rect(Rect2(base+Vector2(4,81),Vector2(288*(1.-kit.remaining/kit.rule().reload),3)),accent)
	var start := Vector2(24,viewport.y-63)
	draw_rect(Rect2(start,Vector2(680,40)),ink)
	draw_string(font,start+Vector2(13,25),"#%d    RMB  Aim    LMB  Fire    Shift  Sprint    Ctrl  Crouch    Z  Prone    R  Reload    M  Mode    V  RTS" % u.tactical_id,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("dae4df"))
	if not kit.fire.aiming:
		for axis in [Vector2.UP,Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN]:
			var tip: Vector2 = center+axis*(7+kit.fire.impulse*11+u.velocity.length())
			draw_line(tip,tip+axis*6,ink,3,true)
			draw_line(tip,tip+axis*6,Color.WHITE,1.5,true)
	draw_circle(center,2.2,ink)
	draw_circle(center,1.4,GOLD if kit.fire.aiming else Color.WHITE)

func direct_strip(u) -> void:
	var input = field.direct
	var font := ThemeDB.fallback_font
	var items: Dictionary = input.slots(u)
	var x := (get_viewport_rect().size.x-382.-65.*items.size())*.5
	for i in range(1,10):
		var item: Dictionary = items.get(i,{})
		var active: bool = item.get("kind","-")==input.tool or (input.tool=="" and item.get("index",-1)==u.kit.slot)
		var width := 103. if item else 38.
		draw_rect(Rect2(x,16,width,32),MINT if active else Color("0b171de6"))
		var title := "%d  %s" % [i,item.get("name","–")]
		draw_string(font,Vector2(x+6,37),title,0,width-8,14,Color("092120") if active else (Color.WHITE if item else Color("818f92")))
		x += width+5
	var label: String = "LMB   Treat self or nearby casualty" if input.tool else ("SPRINT" if u.sprinting else "")
	if input.until>Time.get_ticks_msec():
		label = input.message
	if label:
		draw_rect(Rect2(0,55,get_viewport_rect().size.x,26),Color("0b171dbb"))
		draw_string(font,Vector2(0,74),label,HORIZONTAL_ALIGNMENT_CENTER,get_viewport_rect().size.x,15,MINT)

func _draw() -> void:
	if not field or not field.objectives:
		return
	if field.orders.actor and not field.direct.captured:
		var w := get_viewport_rect().size.x
		draw_rect(Rect2(0,200,w,42),Color("0b171def"))
		draw_string(ThemeDB.fallback_font,Vector2(0,227),"Paused   /   Space to resume   /   V for RTS" if field.paused else "Return to the window to resume control",HORIZONTAL_ALIGNMENT_CENTER,w,19,MINT)
	if field.orders.first_person and field.orders.actor and field.orders.actor.kit.fire:
		direct_strip(field.orders.actor)
		if not field.direct.tool:
			draw_weapon(field.orders.actor)
		return
	for p in field.objectives.objectives:
		var point: Vector3 = p.position
		point.y = field.terrain_height_at(point)+1
		if field.camera.is_position_behind(point):
			continue
		var at: Vector2 = field.camera.unproject_position(point)
		var color: Color = [MINT,Color("ff8975"),GOLD][int(p.owner)]
		draw_circle(at,13,Color("122131cc"))
		draw_arc(at,13,0,TAU,24,color,2,true)
		draw_string(ThemeDB.fallback_font,at+Vector2(-5,5),p.name.left(1),HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
	if field.orders.actor:
		var center: Vector2 = get_viewport_rect().size*.5
		draw_arc(center,8,0,TAU,24,Color.BLACK,3)
		draw_arc(center,8,0,TAU,24,MINT,1)
	for e in field.ballistics.pending:
		if not e.has("mission") or e.team!=0:
			continue
		var b = field.ballistics
		var pos: Vector3 = b.at(b.vec(e.from),b.vec(e.launch),0.,e.duration-e.time)
		if not field.camera.is_position_behind(pos):
			draw_circle(field.camera.unproject_position(pos),3,GOLD)
		if not field.camera.is_position_behind(b.vec(e.aim)):
			var at: Vector2 = field.camera.unproject_position(b.vec(e.aim))
			draw_arc(at,22,0,TAU,32,GOLD,2)
			draw_string(ThemeDB.fallback_font,at+Vector2(24,6),"%s %.1fs" % [e.mission,e.time],0,-1,15,GOLD)
	for patient in field.triage.patients:
		if patient.team!=0 or patient.carrier or patient.exited or not patient.alive or field.camera.is_position_behind(patient.position):
			continue
		var screen: Vector2 = field.camera.unproject_position(patient.position+Vector3.UP*1.9)
		var urgent: bool = patient.medical.bleed>0
		var code := "+ F9" if urgent else "+ Stable"
		draw_string(ThemeDB.fallback_font,screen,code,HORIZONTAL_ALIGNMENT_LEFT,-1,14,Color("ff875d") if urgent else MINT)
	for unit in field.selected:
		if field.camera.is_position_behind(unit.position):
			continue
		if not field.orders.actor and unit.path_index<unit.path.size() and unit==field.selected[0]:
			var start: Vector2 = field.camera.unproject_position(unit.position)
			for i in range(unit.path_index,mini(unit.path.size(),unit.path_index+64)):
				var goal: Vector3 = unit.path[i]
				goal.y = field.terrain_height_at(goal)+.15
				if field.camera.is_position_behind(goal):
					break
				var stop: Vector2 = field.camera.unproject_position(goal)
				draw_dashed_line(start,stop,Color("80e6cecd"),2.,7.)
				start = stop
			draw_arc(start,7,0,TAU,16,MINT,2.)
		var at: Vector2 = field.camera.unproject_position(unit.position+Vector3.UP*2.4)
		draw_rect(Rect2(at-Vector2(10,0),Vector2(20,4)),Color("122131"))
		draw_rect(Rect2(at-Vector2(10,0),Vector2(20*unit.hp/unit.max_hp,3)),MINT)
	for item in field.obstacles:
		if not item.has("garrison") or item.destroyed:
			continue
		var known := 0
		for index in item.garrison.occupants:
			var occupant = field.units[index]
			if occupant.team==0 or field.intel.observed(0,occupant):
				known += 1
		if not field.boarding and not known:
			continue
		if field.camera.is_position_behind(item.position):
			continue
		var at: Vector2 = field.camera.unproject_position(item.position+Vector3.UP*3)
		draw_rect(Rect2(at-Vector2(22,12),Vector2(44,24)),Color("102236"))
		draw_string(ThemeDB.fallback_font,at+Vector2(-15,5),"%d / %d" % [known,item.garrison.capacity],HORIZONTAL_ALIGNMENT_LEFT,-1,14,GOLD)
