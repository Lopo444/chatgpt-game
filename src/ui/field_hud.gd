extends Control
var field
const Deck = preload("res://src/ui/rts_hud_palette.gd")
const HoverCard = preload("res://src/ui/rts_hover_card.gd")
var hover := HoverCard.new()
const Clarity = preload("res://src/ui/rts_command_clarity.gd")
var command_clarity: Clarity
var show_move_endpoints := false
var previous_feedback := ""
var rts_ack_until := 0
var rts_ack_selection := ""
var last_building_feedback_serial := -1
const EquipmentState = preload("res://src/ui/direct_equipment_state.gd")
var equipment_state := EquipmentState.new()
const CHIP := 30.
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
var condition_label: Label
var hp_fill: StyleBoxFlat
var condition_unit := -1
var previous_hp := 0.
var recent_loss := 0.
var feedback_until := 0
const LOSS_TINT := Color("ffb789")
const PRESSURE_TINT := Color("ffd684")
const FEEDBACK_MS := 1250
var squad_scroll: ScrollContainer
var roster := HBoxContainer.new()
var map := Control.new()
const MapCartography := preload("res://src/ui/tactical_minimap_cartography.gd")
var map_land: ImageTexture
var map_intel: Control
var map_roads: Control
var map_pins: Control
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

func box(rect: Rect2, content: Control, tactical := true, floating := false) -> PanelContainer:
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
	if tactical:
		style = StyleBoxFlat.new() if floating else Deck.panel(Color("1a1f17a3"))
		if floating:
			style.bg_color = Color.TRANSPARENT
		style.set_content_margin_all(0. if floating else 5.)
	panel.add_theme_stylebox_override("panel",style)
	panel.mouse_filter = MOUSE_FILTER_IGNORE
	panel.add_child(content)
	return panel

func action(parent: Control, title: String, callback: Callable, hint := "", glyph := "", icon_only := false) -> Button:
	var button := Button.new()
	button.text = "" if icon_only else title
	button.custom_minimum_size = Vector2(CHIP,CHIP) if icon_only else Vector2(0.,27.)
	button.add_theme_font_size_override("font_size",12)
	button.focus_mode = FOCUS_NONE
	Deck.button(button,glyph,icon_only)
	if icon_only:
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hover.attach(button,title,hint)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func setup(game) -> void:
	field = game
	command_clarity=Clarity.new()
	show_move_endpoints=Clarity.FLAG in OS.get_cmdline_user_args()
	get_window().focus_exited.connect(clear_order_receipt)
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(hover)
	map_frame = box(Rect2(12,29,144,144),map)
	map.mouse_filter = MOUSE_FILTER_STOP
	map_title.text = "SECTOR MAP  /  N"
	map_title.modulate = Deck.ACCENT
	map_title.add_theme_font_size_override("font_size",11)
	map_title.add_theme_constant_override("outline_size",4)
	map_title.position = Vector2(13,11)
	map_title.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(map_title)
	if field.campaign.is_empty() and get_tree().current_scene==field:
		sector = OptionButton.new()
		sector.position = Vector2(12,179)
		sector.size = Vector2(144,27)
		sector.focus_mode = FOCUS_NONE
		sector.add_theme_font_size_override("font_size",11)
		sector.fit_to_longest_item = false
		sector.clip_text = true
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
			attribution.position = Vector2(12,209)
			attribution.mouse_filter = MOUSE_FILTER_IGNORE
			add_child(attribution)
	map.get_parent().clip_contents = true
	var chart_image := MapCartography.build(field.battlefield_generator.district,field.battlefield_generator.biome)
	if chart_image:
		map_land=ImageTexture.create_from_image(chart_image)
	map.draw.connect(draw_map_base)
	map_intel=make_map_layer("LiveIntel",draw_map_intel)
	map_roads=make_map_layer("StaticRoads",draw_map_roads)
	map_pins=make_map_layer("LiveMarkers",draw_map_pins)
	map.resized.connect(invalidate_map_layout)
	map.visibility_changed.connect(on_map_visibility)
	map.gui_input.connect(pan)
	build_squads()
	setup_control_groups()
	var header := HBoxContainer.new()
	overview_frame = box(Rect2(340,12,480,37),header,true,true)
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	header.add_child(overview)
	pause_button = action(header,"Pause",toggle_pause,"Space  /  Pause or resume","pause",true)
	pause_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	pause_button.add_theme_font_size_override("font_size",12)
	overview.clip_text = true
	overview.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	overview.add_theme_font_size_override("font_size",12)
	overview.add_theme_constant_override("outline_size",5)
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
		"Show or hide reserves and arrival controls","box",true)
	drawer_toggle.toggle_mode = true
	menu_frame = box(Rect2(1040,156,226,100),menu)
	menu_frame.add_theme_stylebox_override("panel",Deck.panel(Color("171c14e5")))
	menu_frame.hide()
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	status.mouse_filter = MOUSE_FILTER_PASS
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
	feedback.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	feedback.add_theme_font_size_override("font_size",12)
	feedback.custom_minimum_size.y = 16
	feedback.max_lines_visible = 1
	feedback.add_theme_constant_override("outline_size",4)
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
	unit_title.add_theme_font_size_override("font_size",13)
	inspector.add_theme_constant_override("separation",1)
	unit_gauge.mouse_filter = MOUSE_FILTER_IGNORE
	inspector.add_child(unit_gauge)
	health_label = heading(unit_gauge,"HP")
	health_label.modulate = Deck.MUTED
	unit_health.show_percentage = false
	unit_health.mouse_filter = MOUSE_FILTER_IGNORE
	unit_health.custom_minimum_size.y = 7
	unit_health.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	unit_health.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hp_fill = StyleBoxFlat.new()
	hp_fill.bg_color = Deck.ACCENT
	var backing := StyleBoxFlat.new()
	backing.bg_color = Color("3c4432")
	unit_health.add_theme_stylebox_override("fill",hp_fill)
	unit_health.add_theme_stylebox_override("background",backing)
	unit_gauge.add_child(unit_health)
	condition_label = heading(unit_gauge,"")
	condition_label.custom_minimum_size.x = 91.
	condition_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	condition_label.add_theme_font_size_override("font_size",11)
	unit_gauge.hide()
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.max_lines_visible = 3
	detail.custom_minimum_size.y = 41
	detail.mouse_filter = MOUSE_FILTER_IGNORE
	inspector.add_child(detail)
	detail_frame.mouse_filter = MOUSE_FILTER_IGNORE
	var context_scroll := ScrollContainer.new()
	context_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	context_scroll.custom_minimum_size.y = CHIP
	strip_frame = box(Rect2(338,536,380,37),context_scroll,true,true)
	context_scroll.add_child(strip)
	for item in [
		["Select squad",KEY_T,"squad","Select available members of this squad"],
		["Detach unit",KEY_J,"split","Separate this unit from its squad"],
		["Change posture",KEY_C,"pose","Cycle the selected unit’s posture"],
		["Switch equipment",KEY_Y,"slots","Cycle available equipment"],
		["Reload",KEY_R,"reload","Reload what the unit has equipped"],
		["Direct control",KEY_V,"view","Take over the selected unit"],
		["Toggle walking",KEY_L,"walk","Change the selected squad’s pace"],
		["Squad spacing",KEY_Z,"gap","Change spacing for the selected formation"],
		["Board transport",KEY_N,"load","Assign nearby units or crew"],
		["Disembark",KEY_O,"unload","Unload this transport or leave the vehicle"],
		["Resupply",KEY_M,"supply","Request supply for this unit"],
		["Repair",KEY_P,"repair","Order repairs for the selected vehicle"]
	]:
		action(strip,item[0],field.orders.command.bind(item[1]),"%s  /  %s" % [OS.get_keycode_string(item[1]),item[3]],item[2],true)
	detail.add_theme_font_size_override("font_size",12)
	var column := VBoxContainer.new()
	selection_frame = box(Rect2(338,580,320,64),column,true,true)
	column.add_theme_constant_override("separation",2)
	group_view = heading(column,"SELECTION")
	group_view.add_theme_constant_override("outline_size",4)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 29
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column.add_child(scroll)
	scroll.add_child(roster)
	column.add_child(feedback)
	commands.columns = 8
	orders_frame = box(Rect2(846,668,210,32),commands,true,true)
	action(commands,"Stop",stop_units,"Clear queued movement","stop",true)
	action(commands,"Attack move",func(): field.attack_move_enabled = not field.attack_move_enabled,"G  /  Toggle attack move","move",true).toggle_mode = true
	action(commands,"Fire stance",field._cycle_stance,"H  /  Change fire stance","stance",true)
	action(commands,"Garrison",func(): field.boarding = not field.boarding,"B  /  Choose a building","inside",true).toggle_mode = true
	action(commands,"Leave building",field.evacuate,"X  /  Cancel entry or leave","outside",true)
	var find_cover := action(commands,"Find Cover",func(): field.tactics.find_cover_for_selection(field),"Move selected infantry to nearby reachable cover","cover",true)
	find_cover.name = "FindCover"
	action(commands,"Select all",select_all,"Select all available friendly units","select",true)
	formation_button = action(commands,"Formation",field.cycle_formation,"F8 / Cycle next move formation","formation_auto",true)
	formation_button.name = "Formation"
	sync_formation()
	resized.connect(layout_rts)
	layout_rts()

var formation_button: Button

func sync_formation() -> void:
	if not is_instance_valid(formation_button):
		return
	var index: int = field.orders.formation_mode
	formation_button.icon = Deck.icon(["formation_auto","formation_column","formation_line"][index])
	var title: String = field.GroupNavigation.FORMATION_NAMES[index]
	var hint: String = ["Fit balanced ranks to terrain","Move up to two abreast","Move up to eight abreast"][index]
	hover.set_copy(formation_button,"Formation: "+title,"F8 / "+hint+" on the next move")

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
	var left := 234.
	var orders_width := float(commands.columns)*CHIP+20.
	var middle := minf(410.,maxf(242.,w-left-orders_width-60.))
	var center := (w-middle)*.5
	layout_inspector()
	set_rect(selection_frame,center,h-78.,middle,66)
	set_rect(orders_frame,w-orders_width-12.,h-43.,orders_width,31)
	var squad_top := 244. if attribution else (214. if sector else 180.)
	var squad_height := clampf(25.+30.*squad_buttons.size(),51.,minf(252.,maxf(51.,h-squad_top-144.)))
	set_rect(squad_frame,12,squad_top,144,squad_height)
	var status_width := minf(530.,w-330.)
	set_rect(overview_frame,(w-status_width)*.5,10,status_width,38)
	set_rect(control_badge.get_parent(),w*.5-205.,control_badge_top(),410,48)
	set_rect(crew_panel.get_parent(),w*.5-300.,63,600,72)
	var drawer_y := 136. if not field.campaign.is_empty() else 11.
	set_rect(drawer_toggle,w-44.,drawer_y,32,31)
	set_rect(menu_frame,w-244.,drawer_y+37.,232,100.)
	layout_context()

func control_badge_top() -> float:
	# The crew station panel occupies the same column on tracked vehicles.
	# Keep both existing controls legible rather than stacking them.
	var crew := crew_panel.get_parent() as Control
	return maxf(89.,crew.position.y+crew.size.y+6.) if crew.visible else 89.

func layout_inspector() -> void:
	if not detail_frame:
		return
	var inspector_h := maxf(88.,detail_frame.get_combined_minimum_size().y)
	var top := size.y-inspector_h-12.
	set_rect(detail_frame,12,top,234.,inspector_h)
	set_rect(group_strip.get_parent(),12,(top if detail_frame.visible else size.y-12.)-29.,234.,25.)

func layout_context() -> void:
	var visible_count := 0
	for control in strip.get_children():
		if control.visible:
			visible_count += 1
	var extent := clampf(float(visible_count)*34.,CHIP,minf(size.x-36.,410.))
	set_rect(strip_frame,(size.x-extent)*.5,size.y-(49. if field.orders.actor else 119.),extent,35.)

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
	squad_frame = box(Rect2(12,180,144,200),panel,true,true)
	var title := heading(panel,"QUICK SELECT")
	title.add_theme_constant_override("outline_size",4)
	squad_scroll = ScrollContainer.new()
	squad_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	squad_scroll.custom_minimum_size.y = 44
	squad_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(squad_scroll)
	squad_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	squad_scroll.add_child(squad_list)
	panel.add_theme_constant_override("separation",3)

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
		hover.set_copy(chip,title,"%d available  /  Double-click to focus" % units.size())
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
	box(Rect2(12,271,234,27),group_strip,true,true)
	var row := HBoxContainer.new()
	group_strip.add_child(row)
	for slot in range(1,10):
		var chip := action(row,str(slot),recall_control_group.bind(slot),"Ctrl + %d assigns the current selection  /  Shift + number recalls it" % slot)
		hover.set_copy(chip,"Control group %d" % slot,"Ctrl + %d assigns the current selection" % slot)
		chip.custom_minimum_size = Vector2(21,23)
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
	hover.set_copy(chip,"Control group %d" % slot,"%d assigned  /  Click or Shift + %d to select" % [choices.size(),slot])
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
	var ids := friendly_wave_ids(s.formations,record.waves,s.selected_country_id)
	waves.visible = not ids.is_empty()
	waves.tooltip_text = ""
	if ids.is_empty():
		waves.text = ""
	for id in blocked.keys():
		if id not in ids:
			blocked.erase(id)
	entry.hide()
	status.text = "SUPPORT"
	status.tooltip_text = ""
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
		var at_site := wave_at_site(g,record)
		var entry_reason := _support_entry_reason(g,record) if at_site and wave.sector=="" and id not in record.participants else ""
		var can_land: bool = at_site and wave.sector=="" and id not in record.participants and entry_reason.is_empty()
		if not can_land:
			blocked.erase(id)
		var label := "Not at battle"
		if wave.sector!="" or id in record.participants:
			label = "Deployed"+(" / "+wave.sector if wave.sector!="" else "")
		elif not g.target.is_empty():
			var seconds: float = wave.arrival-s.simulation_unix_time
			label = "Traveling / %dm" % ceili(seconds/60.0) if seconds>0 else "Traveling / ETA unavailable"
		elif can_land:
			label = blocked.get(id,"Ready / choose entry")
		elif at_site:
			label = entry_reason
		var title := GameState.Command.title(s,id)+" / "+label
		if waves.get_item_text(i)!=title:
			waves.set_item_text(i,title)
		if i==waves.selected:
			var caption := "%d/%d   %s" % [i+1,ids.size(),GameState.Command.title(s,id)]
			if waves.text!=caption:
				waves.text = caption
			entry.visible = can_land
			var items := PackedStringArray()
			for item in g.equipment:
				items.append("%d %s" % [g.equipment[item],item.replace("_"," ").replace("rifle squad","squad kits")])
			status.modulate = MINT if can_land and not blocked.has(id) else GOLD
			status.text = "%s   /   %d people" % [label,g.personnel]
			status.tooltip_text = "%s\n%s\n%s" % [title,GameState.Forces.templates[g.kind].name,", ".join(items)]
			waves.tooltip_text = status.tooltip_text

static func friendly_wave_ids(formations: Dictionary, waves_by_id: Dictionary, owner: String) -> Array:
	var ids := []
	for id in waves_by_id:
		if formations.get(id,{}).get("owner","") == owner and not owner.is_empty():
			ids.append(id)
	return ids

static func wave_at_site(formation: Dictionary, record: Dictionary) -> bool:
	return formation.target.is_empty() and not formation.origin.is_empty() and GameState.Forces.xy(formation.origin).distance_to(GameState.Forces.xy(record.site))<=.001

static func reserve_status_line(snapshot: Dictionary) -> String:
	var count: int = snapshot.get("count",0)
	match snapshot.get("state","idle"):
		"pending":
			return "%d pending / %ds" % [count,maxi(0,ceili(float(snapshot.get("eta",0.))))]
		"blocked":
			return "%d waiting / entry blocked" % count
		"arrived":
			return "%d arrived" % count
	return ""

func _support_entry_reason(formation: Dictionary, record: Dictionary) -> String:
	if field.ended or field.operation.retreat[0] or not field.host or String(record.site.get("adm0","")).is_empty():
		return "Entry unavailable"
	if not field.host.manager.routes.access(formation.owner,record.site.adm0):
		return "Land access denied"
	var count := preload("res://src/military/engagement.gd").roster(formation).size()
	if count==0:
		return "No deployable roster"
	if field.units.size()+count>field.unit_limit:
		return "Field capacity reached"
	return ""

func land(lane: int) -> void:
	var host = field.host
	if waves.selected<0 or lane not in [-1,0,1]:
		return
	var id: String = waves.get_item_metadata(waves.selected)
	var record: Dictionary = field.campaign
	var g: Dictionary = host.manager.game_state.formations.get(id,{})
	if id not in record.waves or id in record.participants or g.get("owner","")!=host.manager.game_state.selected_country_id or not wave_at_site(g,record):
		return
	var reason := _support_entry_reason(g,record)
	if not reason.is_empty():
		field.feedback=reason
		return
	if host.manager.deploy_support(host.key,lane,id):
		blocked.erase(id)
		field.feedback = "Wave deployed"
	else:
		blocked[id] = "Last attempt failed / "+["West","Mid","East"][lane+1]
		field.feedback = "No safe route or space. Retry or switch sector."

func request_support() -> void:
	if support.selected>=0:
		var host = field.host
		field.feedback = "Support en route" if host.manager.reinforce(host.key,support.get_item_metadata(support.selected)) else "No valid route"

func stop_units() -> void:
	clear_order_receipt()
	for unit in field.selected:
		field.orders.cancel_parked_move(unit)
		if not unit.seated:
			field.release_slot(unit.tactical_id-1)
			unit.intent = Vector3.INF
			unit.autonomy = 0
			unit.task = "Hold"
			field.release_route_reservation(unit.tactical_id)
			unit.path.clear()
			unit.move_goal = unit.position
			unit.target = null

func select_group(candidates: Array) -> void:
	clear_order_receipt()
	for previous in field.selected:
		if is_instance_valid(previous):
			previous.select(false)
	field.selected.clear()
	for unit in candidates:
		if is_instance_valid(unit) and unit.deployed() and unit.team == 0 and field.units.has(unit) and not field.selected.has(unit):
			unit.select(true)
			field.selected.append(unit)

func select_all(only = null) -> void:
	clear_order_receipt()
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

func publish_move_receipt(accepted: int, rejected: int, confirmed: PackedVector3Array = PackedVector3Array(), retained := 0, failure := "", note := "") -> void:
	if command_clarity:
		command_clarity.publish(field.selected,accepted,rejected,Time.get_ticks_msec(),confirmed,retained,failure)
		if not command_clarity.receipt_line.is_empty():
			command_clarity.receipt_detail = note

func publish_building_entry_receipt(counts: Dictionary, total: int) -> void:
	if not command_clarity:
		return
	var accepted: int=counts.get(&"accepted",0)
	var declined := total-accepted
	var short := "%d heading in" % accepted if accepted else "No new entry"
	var details := PackedStringArray()
	for reason in ENTRY_REASONS:
		var n: int=counts.get(reason,0)
		if n>0:
			details.append("%d %s" % [n,ENTRY_REASONS[reason][1]])
			if not accepted and n==total:
				short=ENTRY_REASONS[reason][0]
	if declined>0 and (accepted>0 or details.size()>1):
		short+="  /  %d unchanged" % declined
	command_clarity.publish_notice(field.selected,Time.get_ticks_msec(),short,"  /  ".join(details))

const ENTRY_REASONS := {
	&"no_building":["Choose a building","no building selected"],
	&"no_approach":["No clear doorway","no clear doorway"],
	&"full":["Building full","no room"],
	&"assigned":["Already assigned","already assigned"],
	&"vehicle":["Infantry only","vehicle"],
	&"unavailable":["Units unavailable","unavailable"],
}
func clear_order_receipt() -> void:
	if is_instance_valid(field):
		field.clear_move_marker()
	if command_clarity:
		command_clarity.clear()

# Friendly-only contact counts retain the existing intelligence boundary.
func nearby_intel_summary(u) -> String:
	if not Clarity.friendly(u):
		return ""
	var seen := 0
	var reports := 0
	for contact in field.intel.contacts[0].values():
		if field.intel.B.vec(contact.p).distance_to(u.position)<90:
			if contact.state=="observed":
				seen += 1
			else:
				reports += 1
	return "Nearby   %d seen   %d reports" % [seen,reports]

func refresh(dt: float) -> void:
	squad_clock -= dt
	tick -= dt
	if tick>0:
		return
	tick = 0.1
	if sector:
		sector.disabled = field.time_elapsed>0 or not field.dispatch.is_empty() or not field.paused
	map_intel.queue_redraw()
	map_pins.queue_redraw()
	queue_redraw()
	for i in 5:
		commands.get_child(i).disabled = field.selected.is_empty() or field.ended
	commands.get_child(3).disabled = field.ended or not field.selected.any(func(u): return u.kind=="infantry" and u.shelter<0)
	commands.get_child(4).disabled = field.ended or not field.selected.any(func(u): return u.shelter>=0)
	formation_button.disabled = field.ended or field.orders.actor!=null or field.selected.size()<2
	var now := Time.get_ticks_msec()
	var note: String = field.feedback
	var building_ack := note.begins_with("Exit blocked / ") or note.begins_with("Evacuated / ")
	var new_building_event: bool = building_ack and last_building_feedback_serial!=field.building_feedback_serial
	last_building_feedback_serial=field.building_feedback_serial
	if previous_feedback!=field.feedback or field.orders.actor or new_building_event:
		var has_ack: bool = (building_ack or note.begins_with("RTS control")) and not field.orders.actor and not field.ended
		rts_ack_until = now+Clarity.SHOW_MS if has_ack else 0
		rts_ack_selection = Clarity.key(field.selected) if has_ack else ""
		previous_feedback = field.feedback if not field.orders.actor else ""
	if now<rts_ack_until and rts_ack_selection!=Clarity.key(field.selected):
		rts_ack_until=0
	var active_ack := now<rts_ack_until
	var visible_note := "" if building_ack and not active_ack else note
	feedback.text=visible_note
	if field.selected and not field.orders.actor:
		var lead = field.selected[0]
		feedback.tooltip_text = visible_note+"\n"+Clarity.roster_hint(lead,field.orders)+"\n"+nearby_intel_summary(lead)
	else:
		feedback.tooltip_text = visible_note
		clear_order_receipt()
	if command_clarity and (not field.direct.focused or field.ended):
		clear_order_receipt()
	if field.selected and not field.orders.actor and not field.ended:
		var parts := Clarity.selection_parts(field.selected)
		var line := "  /  ".join(parts)
		var receipt := command_clarity.visible_receipt(field.selected,now) if command_clarity else ""
		if receipt.is_empty():
			field.clear_move_marker()
		if not line.is_empty():
			feedback.tooltip_text = line+"\n"+feedback.tooltip_text
			feedback.text = Clarity.compact_line(parts,feedback.get_theme_font("font"),feedback.get_theme_font_size("font_size"),maxf(0.,feedback.size.x-4.))
		if active_ack:
			feedback.text = field.feedback
		if not receipt.is_empty():
			feedback.text = receipt
			var details := command_clarity.receipt_detail
			if not details.is_empty():
				details += "\n"
			feedback.tooltip_text = receipt+"\n"+details+feedback.tooltip_text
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
	if field.FirstBattle.applies(field.campaign):
		overview.text = field.FirstBattle.TITLE.to_upper()+"   /   "+field.FirstBattle.status(field.time_elapsed,obj.objectives)+"\n"+state+"   /   Hold BRAVO when time expires"
	var actor = field.orders.actor
	var mode := "RTS COMMAND" if not actor else "DIRECT CONTROL"
	overview.text = mode+"   /   "+overview.text
	if field.campaign.is_empty():
		var snapshot: Dictionary = field.reinforcement_status() if field.has_method("reinforcement_status") else ({"state":"pending","count":field.dispatch.count,"eta":field.eta} if not field.dispatch.is_empty() else {})
		var line := reserve_status_line(snapshot)
		var points := "%d CP" % obj.command_points[0]
		status.text = points+("   /   "+line if not line.is_empty() else "   /   Reserves")
		status.tooltip_text = status.text
		if snapshot.get("state","")=="blocked":
			if field.dispatch.is_empty():
				status.text = points+"   /   Entry blocked"
				status.tooltip_text = status.text+"\nNo wave was bought. Try again when there is room."
			else:
				status.tooltip_text += "\nWill retry when entry clears."
		hover.set_copy(drawer_toggle,"Reinforcements",status.tooltip_text+"\nShow or hide reserves")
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
		if support.item_count==0 and waves.item_count==0:
			status.text += "   /   None available"
	var direct: bool = field.orders.first_person and actor and actor.kit.fire
	# Actor ownership and live pointer capture are distinct.
	control_badge.get_parent().visible = actor!=null and not field.ended
	if actor:
		var input_live: bool = field.direct.captured and not field.paused
		control_badge.modulate = MINT if input_live else GOLD
		var title := "FIRST PERSON" if field.orders.first_person else "VEHICLE CONTROL"
		var first_line := "%s   /   #%d" % [title,actor.tactical_id]
		var hint := "V return to RTS   /   Space pause"
		if field.paused:
			hint = "PAUSED   /   Space resume   /   V return to RTS"
		elif not input_live:
			hint = "INPUT RELEASED   /   Refocus window" if not field.direct.focused else "INPUT RELEASED"
		if direct and field.FirstBattle.applies(field.campaign):
			first_line = field.FirstBattle.status(field.time_elapsed,obj.objectives)
		control_badge.text = first_line+"\n"+hint
	var rts: bool = not field.orders.actor
	pause_button.icon = Deck.icon("play" if field.paused else "pause")
	hover.set_copy(pause_button,"Resume" if field.paused else "Pause","Space  /  Pause or resume")
	pause_button.disabled = field.ended
	for panel in [map_frame,map_title,overview_frame]:
		panel.visible = not direct
	detail_frame.visible = not direct and not field.selected.is_empty()
	if direct:
		hover.dismiss()
	if sector:
		sector.visible = not direct
	if attribution:
		attribution.visible = not direct
	drawer_toggle.visible = rts
	menu_frame.visible = rts and drawer_open
	if menu_frame.visible:
		fit_drawer.call_deferred()
	strip_frame.visible = not direct and not field.selected.is_empty()
	strip_frame.position.y = size.y-(49 if field.orders.actor else 119)
	orders_frame.visible = rts
	squad_frame.visible = rts
	group_strip.get_parent().visible = rts and not field.ended
	selection_frame.visible = rts and (not field.selected.is_empty() or not field.feedback.is_empty())
	if rts:
		refresh_squads()
	group_view.visible = not field.selected.is_empty()
	roster.get_parent().visible = not field.selected.is_empty()
	group_view.text = "%d SELECTED" % field.selected.size()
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
			hover.set_copy(chip,"#%d" % u.tactical_id,Clarity.roster_hint(u,field.orders))
	if rts and is_instance_valid(hover.anchor_button):
		var active_chip := hover.anchor_button
		var roster_index := active_chip.get_index()
		if active_chip.get_parent()==roster and roster_index<field.selected.size():
			var picked = field.selected[roster_index]
			if is_instance_valid(picked) and picked.deployed():
				hover.set_copy(active_chip,"#%d" % picked.tactical_id,Clarity.roster_hint(picked,field.orders))
	crew_panel.get_parent().hide()
	unit_title.text = "UNIT INSPECTOR"
	unit_gauge.hide()
	detail.text = "Drag to select  /  WASD pan\nV direct control  /  Space pause"
	if field.selected.is_empty():
		condition_unit = -1
	else:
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
			strip.get_child(6).icon = Deck.icon("hatch")
			hover.set_copy(strip.get_child(6),"Toggle hatch","L  /  Open or close the vehicle hatch")
		else:
			strip.get_child(6).icon = Deck.icon("walk")
			hover.set_copy(strip.get_child(6),"Toggle walking","L  /  Change the selected squad’s pace")
		strip.get_child(1).icon = Deck.icon("join" if u.kit.detached else "split")
		hover.set_copy(strip.get_child(1),"Join squad" if u.kit.detached else "Detach unit","J  /  Change squad membership")
		hover.set_copy(strip.get_child(5),"Return to RTS" if field.orders.actor else "Direct control","V  /  Switch control mode")
		var pose: String = ["Stand","Crouch","Prone"][u.kit.posture] if infantry else "Armor %d" % u.kit.spec.armor
		var group := "Detached" if u.kit.detached else "Squad %d" % u.kit.squad
		if u.kit.spec.has("seats"):
			group = "%d/%d aboard  %d ammo" % [field.Carriers.count(field,u),u.kit.spec.seats,u.cargo]
		var order: String = "Entering" if u.shelter>=0 and not u.seated else Clarity.STATES[Clarity.unit_state(u)]
		if not infantry:
			order += " / %s / %d spare" % [u.kit.condition(),u.kit.spares]
		if u.kit.item=="dragoon" and not field.orders.actor:
			feedback.tooltip_text += "\nCtrl + RMB   Fire / Shift   Smoke"
		var title: String = u.kit.spec.name
		if u.presentation and u.presentation.finish:
			title = u.presentation.finish.model.capitalize()+" "+title
		unit_title.text = "%s  #%d" % [title,u.tactical_id]
		unit_title.tooltip_text = unit_title.text
		unit_gauge.show()
		update_selected_condition(u, Time.get_ticks_msec())
		var state_text: String = group if infantry or u.kit.spec.has("seats") else ("Damaged" if u.hp<u.max_hp*0.5 else "Operational")
		var ammo: String = "Reload %.1fs" % u.kit.remaining if u.kit.remaining else "%d + %d" % [u.kit.rounds()[0],u.kit.rounds()[1]]
		var stance: String = ["Hold","Return fire","Fire at will"][u.stance]
		detail.text = "%s  /  %s  /  Stress %d%%\n%s  /  %s\n%s  /  %s" % [state_text,pose,u.suppression*100,u.kit.rule().name,ammo,order,stance]
		detail.tooltip_text = detail.text+"\n"+Clarity.ownership(u,field.orders)+"  /  "+Clarity.status_detail(u)
	if field.boarding:
		unit_title.text = "GARRISON"
		detail.text = "Right-click a building.  /  B cancels."
	elif field.attack_move_enabled:
		detail.text += "   /   Attack move"
	control_badge.get_parent().position.y = control_badge_top()
	layout_context()
	layout_inspector.call_deferred()

# Same existing selected friendly only: no target position, AI event or extra world query.
func update_selected_condition(unit, now: int) -> void:
	var identity: int = unit.get_instance_id()
	var current := float(unit.hp)
	if condition_unit != identity or current > previous_hp + .01:
		recent_loss = 0.
		feedback_until = 0
	elif current < previous_hp - .01:
		recent_loss = (recent_loss if now < feedback_until else 0.) + previous_hp-current
		feedback_until = now + FEEDBACK_MS
	condition_unit = identity
	previous_hp = current
	health_label.text = "HP %d / %d" % [ceili(current),ceili(unit.max_hp)]
	unit_health.max_value = unit.max_hp
	unit_health.value = current
	var remaining := clampf(float(feedback_until-now)/FEEDBACK_MS,0.,1.)
	var stress := clampf(float(unit.suppression),0.,1.)
	condition_label.text = "−%d HP" % maxi(1,roundi(recent_loss)) if remaining>0. else ("HIGH STRESS" if stress>=.66 else ("STRESS" if stress>=.33 else ""))
	condition_label.modulate = LOSS_TINT if remaining>0. else PRESSURE_TINT
	condition_label.tooltip_text = "Recent health loss; stress is shown below." if remaining>0. else "Stress is independent of health."
	var steady := Deck.ACCENT if current >= unit.max_hp*.35 else LOSS_TINT.darkened(.10)
	var tint := steady.lerp(LOSS_TINT,remaining*.7)
	if hp_fill.bg_color != tint:
		hp_fill.bg_color = tint

func project(p: Vector3) -> Vector2:
	return MapCartography.project(p,field.battlefield_half,map.size)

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

func make_map_layer(name_for_layer: String, draw_layer: Callable) -> Control:
	var node := Control.new()
	node.name=name_for_layer
	node.mouse_filter=Control.MOUSE_FILTER_IGNORE
	map.add_child(node)
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	node.draw.connect(draw_layer)
	return node

func on_map_visibility() -> void:
	if map.is_visible_in_tree():
		invalidate_map_layout()

func invalidate_map_layout() -> void:
	map.queue_redraw()
	map_roads.queue_redraw()
	map_intel.queue_redraw()
	map_pins.queue_redraw()

func draw_map_base() -> void:
	map.draw_rect(Rect2(Vector2.ZERO,map.size),Color("22291ed9"))
	if map_land:
		map.draw_texture_rect(map_land,Rect2(Vector2.ZERO,map.size),false)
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

func draw_map_intel() -> void:
	for eye in field.intel.observers:
		map_intel.draw_circle(project(eye[0]),eye[1]*map.size.x/(2*field.battlefield_half),Color("37635e66"))
	for c in field.intel.contacts[0].values():
		if c.state!="observed":
			var at := project(field.intel.B.vec(c.p))
			var paint := Color(1.,.74,.32,clampf(.4+c.confidence,.4,1.))
			map_intel.draw_circle(at,6 if c.source=="sound" else 4,paint,false,1.)
			if c.source=="sound":
				map_intel.draw_string(ThemeDB.fallback_font,at+Vector2(-3,4),"?",0,-1,11,paint)
	if field.battlefield_half>=1000:
		map_intel.draw_string(ThemeDB.fallback_font,Vector2(4,map.size.y*.46),"%d km" % (field.battlefield_half/500.),0,-1,12,Color.WHITE)

func draw_map_roads() -> void:
	var plan = field.battlefield_generator.district
	if not plan:
		return
	var lines := MapCartography.road_batches(plan.roads,field.battlefield_half,map.size)
	if not lines[0].is_empty():
		map_roads.draw_multiline(lines[0],Color("65716b"),1.0)
	if not lines[1].is_empty():
		map_roads.draw_multiline(lines[1],Color("989a85"),1.1)

func map_unit_visible(unit) -> bool:
	return unit.deployed() and (unit.team==0 or field.intel.observed(0,unit))

func map_structure_visible(item: Dictionary) -> bool:
	return item.has("garrison") and not item.destroyed

func draw_map_pins() -> void:
	for item in field.obstacles:
		if map_structure_visible(item):
			map_pins.draw_rect(Rect2(project(item.position),Vector2.ONE*(1.5 if field.battlefield_half>=500 else 4.0)),Color("919b92"))
	for point in field.objectives.objectives:
		var at := project(point.position)
		if field.FirstBattle.applies(field.campaign) and point.name==field.FirstBattle.OBJECTIVE:
			var ink: Color = [MINT,Color("ff8975"),GOLD][int(point.owner)]
			map_pins.draw_circle(at,9,Color("122131ee"))
			map_pins.draw_circle(at,9,ink,false,2)
			map_pins.draw_string(ThemeDB.fallback_font,at+Vector2(-4,4),"B",0,-1,12,ink)
		else:
			map_pins.draw_circle(at,7,GOLD,false,2)
	for unit in field.units:
		if map_unit_visible(unit):
			var at := project(unit.position)
			var ink := Color.WHITE if unit.selected else (MINT if unit.team==0 else Color("ff856b"))
			if unit.kind=="infantry":
				map_pins.draw_circle(at,3. if unit.selected else 2.,ink)
			else:
				map_pins.draw_rect(Rect2(at-Vector2(2,2),Vector2(5,5)),ink,false,1.4)
	var eye: Vector3 = field.camera.global_position
	var facing: Vector3 = -field.camera.global_basis.z
	var look := Vector2(facing.x,facing.z).normalized()
	var focus := eye+facing*maxf(0.,eye.y)/maxf(.25,-facing.y)
	var marker := project(focus)
	map_pins.draw_circle(marker,6,Deck.ACCENT,false,1.)
	map_pins.draw_line(marker,marker+look*11.,Deck.ACCENT,1.4,true)

func draw_weapon(u) -> void:
	var kit = u.kit
	var font := ThemeDB.fallback_font
	var viewport := get_viewport_rect().size
	var center := viewport*.5
	var ink := Color("0b171dcc")
	var muted := Color("b3c6c6")
	var active: bool = field.direct.captured and not field.paused
	equipment_state.project(kit,u.cooldown_left,active,u.possessed)
	var status := equipment_state.status
	var accent := MINT if status==EquipmentState.State.READY else (muted if status==EquipmentState.State.SUSPENDED else GOLD)
	var width := minf(280.,viewport.x-24.)
	var base := viewport-Vector2(width+16.,87.)
	draw_rect(Rect2(base,Vector2(width,69)),ink)
	draw_rect(Rect2(base,Vector2(3.,69.)),accent)
	var name: String = kit.rule().name
	if kit.slot==0:
		name += " / "+kit.variant.capitalize()
	draw_string(font,base+Vector2(11,21),name.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,maxf(0.,width-85.),13,muted)
	draw_string(font,base+Vector2(width-68.,21),equipment_state.selector,HORIZONTAL_ALIGNMENT_RIGHT,58.,12,muted)
	draw_string(font,base+Vector2(11,51),"%02d" % equipment_state.loaded,HORIZONTAL_ALIGNMENT_LEFT,-1,27,Color.WHITE)
	draw_string(font,base+Vector2(50,50),"/ %03d" % equipment_state.reserve,HORIZONTAL_ALIGNMENT_LEFT,-1,14,muted)
	draw_string(font,base+Vector2(99,50),equipment_state.label(),HORIZONTAL_ALIGNMENT_RIGHT,maxf(0.,width-109.),13,accent)
	if equipment_state.progress>=0.:
		draw_rect(Rect2(base+Vector2(3,66),Vector2(width-3.,3.)),Color("566161"))
		draw_rect(Rect2(base+Vector2(3,66),Vector2((width-3.)*equipment_state.progress,3.)),accent)
	var start := Vector2(16.,viewport.y-22.)
	var help_text := "#%d   V  RTS    ESC  Menu" % u.tactical_id
	draw_string(font,start,help_text,HORIZONTAL_ALIGNMENT_LEFT,maxf(0.,viewport.x-width-48.),13,muted)
	if active and not kit.fire.aiming:
		for axis in [Vector2.UP,Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN]:
			var tip: Vector2 = center+axis*(7+kit.fire.impulse*11+u.velocity.length())
			draw_line(tip,tip+axis*6,ink,3,true)
			draw_line(tip,tip+axis*6,Color.WHITE,1.5,true)
	if active:
		draw_circle(center,2.2,ink)
		draw_circle(center,1.4,GOLD if kit.fire.aiming else Color.WHITE)
		if equipment_state.progress>=0.:
			draw_arc(center,16.,.20*PI,.80*PI,14,Color("182b2ee0"),3.,true)
			if equipment_state.progress>.001:
				draw_arc(center,16.,.20*PI,lerpf(.20*PI,.80*PI,equipment_state.progress),14,accent,2.,true)

func direct_strip(u) -> void:
	var input = field.direct
	var font := ThemeDB.fallback_font
	var items: Dictionary = input.slots(u)
	var w := get_viewport_rect().size.x
	var width := EquipmentState.strip_width(w,items.size())
	var x := (w-width*items.size()-5.*maxi(0,items.size()-1))*.5
	for i in range(1,10):
		if not items.has(i):
			continue
		var item: Dictionary = items[i]
		var active: bool = item.get("kind","-")==input.tool or (input.tool=="" and item.get("index",-1)==u.kit.slot)
		var ink := Color("092120") if active else Color.WHITE
		draw_rect(Rect2(x,13.,width,27.),MINT if active else Color("0b171dc7"))
		var queued: bool = input.pending_slot==i
		if queued:
			draw_rect(Rect2(x,13.,width,27.),GOLD,false,1.5)
		var key_text := "%d+" % i if queued else str(i)
		var title := "%s  %s" % [key_text,item.name] if width>=43. else key_text
		draw_string(font,Vector2(x+5.,32.),title,HORIZONTAL_ALIGNMENT_LEFT,maxf(0.,width-10.),13,ink)
		x += width+5.
	var label: String = "LMB   Treat self or nearby casualty" if input.tool else ("SPRINT" if u.sprinting else "")
	if input.until>Time.get_ticks_msec():
		label = input.message
	if label:
		draw_rect(Rect2(0,49,w,24),Color("0b171dbb"))
		draw_string(font,Vector2(0,66),label,HORIZONTAL_ALIGNMENT_CENTER,w,14,MINT)

func draw_confirmed_destinations() -> void:
	if not show_move_endpoints or not command_clarity or field.orders.actor or not field.direct.focused or field.ended:
		return
	var now := Time.get_ticks_msec()
	if command_clarity.visible_receipt(field.selected,now).is_empty():
		return
	var alpha := clampf(float(command_clarity.expires_at-now)/630.,0.,1.)
	var ink := GOLD if command_clarity.partial else MINT
	ink.a = .80*alpha
	var safe := get_viewport_rect().grow(-8.)
	for point in command_clarity.destinations:
		if field.camera.is_position_behind(point):
			continue
		var at: Vector2 = field.camera.unproject_position(point)
		if not safe.has_point(at):
			continue
		var corners := PackedVector2Array([at+Vector2(0.,-6.),at+Vector2(6.,0.),at+Vector2(0.,6.),at+Vector2(-6.,0.),at+Vector2(0.,-6.)])
		draw_polyline(corners,Color(.02,.10,.12,.73*alpha),3.,true)
		draw_polyline(corners,ink,1.3,true)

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
	draw_confirmed_destinations()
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
		if field.FirstBattle.applies(field.campaign) and p.name==field.FirstBattle.OBJECTIVE:
			var label_at := at+Vector2(19,5)
			draw_string_outline(ThemeDB.fallback_font,label_at,p.name,0,-1,14,4,Color("122131"))
			draw_string(ThemeDB.fallback_font,label_at,p.name,0,-1,14,color)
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
