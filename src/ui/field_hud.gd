extends Control
var field
var overview := Label.new()
var status := Label.new()
var detail := Label.new()
var roster := HBoxContainer.new()
var map := Control.new()
var menu := VBoxContainer.new()
var support: OptionButton
var feedback := Label.new()
var last_pool := []
var buttons := {}
var tick := 0.0
var signature := ""
const MINT := Color("80e6ce")
const GOLD := Color("ffce80")

func box(rect: Rect2, content: Control) -> void:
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
	panel.add_theme_stylebox_override("panel",style)
	panel.add_child(content)

func action(parent: Control, title: String, callback: Callable, hint := "") -> Button:
	var button := Button.new()
	button.text = title
	button.tooltip_text = hint
	button.custom_minimum_size.y = 32
	button.add_theme_font_size_override("font_size",14)
	button.focus_mode = FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)
	return button

func setup(game) -> void:
	field = game
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box(Rect2(14,14,180,180),map)
	map.draw.connect(draw_map)
	map.gui_input.connect(pan)
	box(Rect2(340,14,600,72),overview)
	overview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overview.modulate = MINT
	box(Rect2(1040,156,226,100),menu)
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
		action(menu,"Pause / resume",func(): field.paused = not field.paused,"Space   /   Queue before resuming")
	else:
		support = OptionButton.new()
		menu.add_child(support)
		action(menu,"Request support",request_support,"Dispatch an idle formation from Earth")
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.add_theme_font_size_override("font_size",14)
	menu.add_child(feedback)
	box(Rect2(14,604,312,102),detail)
	detail.add_theme_font_size_override("font_size",15)
	var column := VBoxContainer.new()
	box(Rect2(338,604,496,102),column)
	var help := Label.new()
	help.text = "ROSTER    /    Click to isolate    /    RMB orders"
	help.modulate = MINT
	column.add_child(help)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 51
	column.add_child(scroll)
	scroll.add_child(roster)
	var commands := GridContainer.new()
	commands.columns = 3
	box(Rect2(846,604,420,102),commands)
	action(commands,"Stop",stop_units)
	action(commands,"Attack move",func(): field.attack_move_enabled = not field.attack_move_enabled,"G   /   Toggle before issuing an order")
	action(commands,"Fire stance",field._cycle_stance,"H   /   Cycle orders")
	action(commands,"Garrison",func(): field.boarding = not field.boarding,"B   /   Right-click a building")
	action(commands,"Exit building",field.evacuate,"X   /   Cancel entry or leave")
	action(commands,"Select all",select_all)
	for b in commands.get_children():
		b.custom_minimum_size.x = 128

func buy(category: String,title: String) -> void:
	if field.purchase(category,title):
		field.feedback = title+" ordered"

func request_support() -> void:
	if support.selected>=0:
		var host = field.host
		field.feedback = "Support en route" if host.manager.reinforce(host.key,support.get_item_metadata(support.selected)) else "No valid route"

func stop_units() -> void:
	for unit in field.selected:
		if not unit.seated:
			field.release_slot(unit.tactical_id-1)
			unit.path.clear()
			unit.move_goal = unit.position
			unit.target = null

func select_all(only = null) -> void:
	field.selected.clear()
	for unit in field.units:
		var active: bool = unit.alive and unit.team==0 and (only==null or unit==only)
		unit.select(active)
		if active:
			field.selected.append(unit)

func refresh(dt: float) -> void:
	tick -= dt
	if tick>0:
		return
	tick = 0.1
	map.queue_redraw()
	feedback.text = field.feedback
	var obj = field.objectives
	var state := "PAUSED" if field.paused else "LIVE"
	if field.ended:
		state = ["VICTORY","DEFEAT","DRAW"][field.winner_team]
	overview.text = "%s     %02d:%02d     /     BLUE  %d       RED  %d\n%s" % [state,int(field.time_elapsed/60),int(field.time_elapsed)%60,obj.tickets[0],obj.tickets[1],obj.summary()]
	if field.campaign.is_empty():
		status.text = "RESERVES     %d CP" % obj.command_points[0]
		if not field.dispatch.is_empty():
			status.text += "   /   %ds" % ceili(field.eta)
		for b in buttons:
			b.disabled = field.ended or not field.dispatch.is_empty() or buttons[b].cost>obj.command_points[0] or field.units.size()+buttons[b].count>field.MAX_UNITS
	elif field.host:
		var s = field.host.manager.game_state
		var record = field.campaign
		status.text = "SUPPORT"
		var pool := []
		if record.pending!="":
			status.text += "   /   %dm" % ceili((s.formations[record.pending].arrival-s.simulation_unix_time)/60.0)
		elif record.participants.size()==2:
			for id in s.formations:
				var g: Dictionary = s.formations[id]
				if g.owner==s.selected_country_id and not g.origin.is_empty() and g.target.is_empty() and not s.engaged(id) and g.personnel>0:
					pool.append(id)
		if pool!=last_pool:
			last_pool = pool
			support.clear()
			for id in pool:
				support.add_item(id.trim_prefix("formation_"))
				support.set_item_metadata(support.item_count-1,id)
		menu.get_child(2).disabled = support.item_count==0
		if support.item_count==0 and record.pending=="":
			status.text += "   /   None available"
	var ids := PackedStringArray()
	for u in field.selected:
		ids.append(str(u.tactical_id))
	var key := ",".join(ids)
	if key!=signature:
		signature = key
		for child in roster.get_children():
			child.queue_free()
		for u in field.selected:
			action(roster,u.kind.left(1).to_upper()+" "+str(u.tactical_id),select_all.bind(u))
	detail.text = "FIELD COMMAND\nDrag to select   /   WASD pan\nQ E rotate   /   Scroll zoom"
	if not field.selected.is_empty():
		var u = field.selected[0]
		detail.text = "%s %d   /   %d selected\nHP %d/%d    Stress %d%%\n%s" % [u.kind.capitalize(),u.tactical_id,ids.size(),u.hp,u.max_hp,u.suppression*100,"Garrisoned" if u.seated else ("Entering" if u.shelter>=0 else ["Hold","Return fire","Fire at will"][u.stance])]
	if field.boarding:
		detail.text = "GARRISON\nRight-click a building\nB cancels"
	elif field.attack_move_enabled:
		detail.text += "   /   Attack move"

func project(p: Vector3) -> Vector2:
	return (Vector2(p.x,p.z)/field.battlefield_half+Vector2.ONE)*map.size*0.5

func pan(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p: Vector2 = (event.position/map.size*2-Vector2.ONE)*field.battlefield_half
		field.camera_position.x = p.x
		field.camera_position.z = p.y

func draw_map() -> void:
	map.draw_rect(Rect2(Vector2.ZERO,map.size),Color("213d42"))
	for item in field.obstacles:
		if item.has("garrison") and not item.destroyed:
			map.draw_rect(Rect2(project(item.position),Vector2(4,4)),Color("919b92"))
	for point in field.objectives.objectives:
		map.draw_circle(project(point.position),7,GOLD,false,2)
	for unit in field.units:
		if unit.alive:
			map.draw_circle(project(unit.position),3 if unit.selected else 2,Color.WHITE if unit.selected else (MINT if unit.team==0 else Color("ff856b")))
