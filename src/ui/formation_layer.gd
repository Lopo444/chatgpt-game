extends Control

const Forces = preload("res://src/military/formations.gd")
var view: Control
var manager: GameManager
var info: Label
var selected := ""
var picked := []
var card := PanelContainer.new()
var heading := Label.new()
var summary := Label.new()
var progress := ProgressBar.new()
var halt := Button.new()
var intercept_button: Button
var battle_key := ""
signal organize
var deploying := false

func setup(map: Control, game: GameManager, label: Label) -> void:
	view = map
	manager = game
	info = label
	mouse_filter = MOUSE_FILTER_IGNORE
	view.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(card)
	card.set_anchors_preset(PRESET_TOP_RIGHT)
	card.position = Vector2(-338,14)
	card.custom_minimum_size.x = 324
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color("0b1c2bf5")
	skin.border_color = Color("538e98")
	skin.set_border_width_all(1)
	skin.set_content_margin_all(12)
	skin.set_corner_radius_all(5)
	card.add_theme_stylebox_override("panel",skin)
	var box := VBoxContainer.new()
	card.add_child(box)
	heading.modulate = Color("86e2cc")
	heading.add_theme_font_size_override("font_size",18)
	for line in [heading,summary]:
		line.custom_minimum_size.x = 300
		line.size.x = 300
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(line)
	summary.add_theme_font_size_override("font_size",14)
	progress.show_percentage = false
	progress.custom_minimum_size.y = 6
	box.add_child(progress)
	var row := HBoxContainer.new()
	box.add_child(row)
	var manage := Button.new()
	manage.text = "Organize"
	manage.pressed.connect(func(): organize.emit())
	row.add_child(manage)
	halt.text = "Halt"
	halt.pressed.connect(stop_orders)
	row.add_child(halt)
	var close := Button.new()
	close.text = "Clear"
	close.pressed.connect(clear_selection)
	row.add_child(close)
	card.minimum_size_changed.connect(card.reset_size)
	card.hide()
	manager.simulation_advanced.connect(update_status)
	manager.country_selected.connect(func(_id): clear_selection())
	manager.game_loaded.connect(func(_slot): clear_selection())
	manager.game_started.connect(clear_selection)

func clear_selection() -> void:
	selected = ""
	picked.clear()
	card.hide()
	battle_key = ""
	if intercept_button:
		intercept_button.text = "Intercept"
		intercept_button.disabled = true
	info.text = "Click land to inspect   /   Ctrl-click formations to select together"
	deploying = false
	queue_redraw()

func cycle() -> void:
	if view.map_mode != 0:
		return
	var state := manager.game_state
	var roster := []
	for id in state.formations:
		if state.formations[id].owner == state.selected_country_id and state.formations[id].personnel>0:
			roster.append(id)
	var next := roster.find(selected)+1
	if next >= roster.size():
		clear_selection()
		info.text = "Formation selection cleared"
		return
	select_group(roster[next])

func select_group(id: String) -> void:
	var state := manager.game_state
	selected = id
	picked = [id]
	var group: Dictionary = state.formations[selected]
	deploying = group.origin.is_empty()
	if not deploying:
		view.camera_offset = Forces.position(group,state.simulation_unix_time)
		view.zoom = maxf(view.zoom,24.0)
		view._clamp_camera_offset()
		view.queue_redraw()
	update_status()

func stop_orders() -> void:
	var stopped := 0
	for id in picked:
		if manager.cancel_movement(id):
			stopped += 1
	update_status()
	info.text = "Halted %d of %d. Airlift and battle orders are locked." % [stopped,picked.size()]

func click(screen: Vector2, right: bool, additive := false) -> bool:
	var state := manager.game_state
	if not right and not deploying:
		var hits := []
		for id in state.formations:
			var g: Dictionary = state.formations[id]
			if g.origin.is_empty() or g.personnel<=0 or g.owner != state.selected_country_id:
				continue
			var pos := Forces.position(g,state.simulation_unix_time)
			if screen.distance_to(view._map_to_screen(pos)) <= 15:
				hits.append(id)
		if not hits.is_empty():
			var id: String = hits[(hits.find(selected)+1)%hits.size()]
			if not additive:
				picked.clear()
			if id in picked:
				picked.erase(id)
			else:
				picked.append(id)
			if picked.is_empty():
				clear_selection()
				return true
			selected = picked.back()
			update_status()
			return true
		clear_selection()
		return false
	if selected.is_empty():
		return false
	var point: Vector2 = view._screen_to_map(screen)
	point.x = wrapf(point.x,-180,180)
	if right and Input.is_key_pressed(KEY_SHIFT):
		stop_orders()
		return true
	if right and not deploying:
		for id in state.formations:
			var other: Dictionary = state.formations[id]
			if other.origin.is_empty() or manager.routes.relation(state.selected_country_id,other.owner)!="hostile":
				continue
			if screen.distance_to(view._map_to_screen(Forces.position(other,state.simulation_unix_time)))<=13:
				if picked.size()>1:
					info.text = "Select one formation to pursue a hostile contact."
					return true
				info.text = "Intercept ordered at last known position" if manager.pursue(selected,id) else "No free contact or route. Check war status and 150 km detection range."
				return true
	var accepted := 0
	for id in picked:
		if manager.order_formation(id,point):
			accepted += 1
	if accepted:
		deploying = false
		update_status()
	if accepted!=picked.size():
		info.text = "%d of %d accepted. Check access, land, supply and battle commitments." % [accepted,picked.size()]
	return true

static func order_text(s: GameState, id: String) -> String:
	var g: Dictionary = s.formations[id]
	for b in s.battles.values():
		if id in b.participants:
			return "In combat"
		if b.waves.has(id):
			return "Inbound" if g.target else "Awaiting entry"
	if g.origin.is_empty():
		return "Reserve"
	return "Airlift" if g.get("lift",false) else ("Moving" if g.target else "Holding")

func update_status() -> void:
	queue_redraw()
	if selected.is_empty() or view.map_mode != 0:
		card.hide()
		return
	var s := manager.game_state
	if not s.formations.has(selected):
		clear_selection()
		return
	var g: Dictionary = s.formations[selected]
	var now := s.simulation_unix_time
	var stock := Forces.resources(g,now)
	var parent: String = g.get("hq","")
	var order := order_text(s,selected)
	var equipment := PackedStringArray()
	for item in g.equipment:
		equipment.append("%d %s" % [g.equipment[item],item.replace("_"," ").replace("rifle squad","squad kits")])
	var where: String = manager.formation_location(selected).get("name","In transit" if not g.target.is_empty() else "Home reserve")
	var moving: bool = not g.target.is_empty()
	progress.visible = moving
	if moving:
		progress.value = 100.0*(now-g.departure)/maxf(1,g.arrival-g.departure)
		where += "\nTo %s  (%.2f, %.2f)\n%d%% complete   /   %d min left" % [g.target.name,g.target.latitude,g.target.longitude,progress.value,ceili((g.arrival-now)/60.0)]
	heading.text = GameState.Command.title(s,selected)
	if picked.size()>1:
		heading.text += "  /  %d selected" % picked.size()
	summary.text = "%s   /   %s\n%s\n%d personnel   /   %s\nSupply %d%%    Readiness %d%%\n%s" % [Forces.templates[g.kind].name,order,"Under "+GameState.Command.title(s,parent) if parent!="" else "Independent",g.personnel,", ".join(equipment),stock.x/100,stock.y/100,where]
	battle_key = ""
	for key in s.battles:
		if selected in s.battles[key].participants or s.battles[key].waves.has(selected):
			battle_key = key
			break
	halt.visible = picked.any(func(id): return s.formations[id].target and not s.engaged(id) and not s.formations[id].get("lift",false))
	if intercept_button:
		intercept_button.text = "Enter field" if battle_key!="" else "Intercept"
		intercept_button.disabled = picked.size()!=1
		intercept_button.tooltip_text = "Select one formation"
		if picked.size()==1:
			if battle_key!="":
				intercept_button.tooltip_text = "Open the assigned battle"
			elif deploying or g.get("lift",false) or g.personnel<=0:
				intercept_button.disabled = true
				intercept_button.tooltip_text = "Requires a staffed formation on land"
			else:
				var target := manager.nearest_wartime_target(g)
				intercept_button.disabled = target==""
				intercept_button.tooltip_text = "No free wartime target within 150 km" if target=="" else "Pursue "+GameState.Command.title(s,target)
	card.show()
	card.reset_size()
	info.text = "Click home land to deploy" if deploying else "Right-click to move selected units   /   Ctrl-click to add   /   Shift-right-click to halt"
	if battle_key!="":
		info.text = "Enter field for tactical command   /   Select another group and open Battles to reinforce"

func _draw() -> void:
	if view.map_mode != 0 or not manager.game_active:
		return
	if view.zoom >= (18.0 if view.overlay in ["Control","Provinces"] else 64.0):
		var extent: Vector2 = view.size/view.zoom
		var bounds := Rect2(view.camera_offset-extent*0.5,extent)
		var scale_xy := Vector2(view.zoom,-view.zoom)
		for part in manager.world_simulation.visible_subdivisions(bounds):
			var offset: Vector2 = size*0.5+(Vector2(part[2],0)-view.camera_offset)*scale_xy
			draw_set_transform(offset,0,scale_xy)
			var highlight: bool = part[0] == view.location.get("territory_id","")
			var holder: String = manager.game_state.occupations.get(part[0],manager.game_state.territorial_control.get(part[0],{}).get("controller_country_id",""))
			var occupied: bool = manager.game_state.occupations.has(part[0])
			for ring in part[1]:
				if view.overlay=="Control" and holder!="":
					draw_polyline(ring,Color("ff8557") if occupied else Color("69eacd"),3.0/view.zoom)
				draw_polyline(ring,Color("#ffdd88") if highlight else Color("#f2eee69c"),-1)
		draw_set_transform(Vector2.ZERO)
	var state := manager.game_state
	_draw_context(state)
	for id in state.formations:
		var g: Dictionary = state.formations[id]
		if g.origin.is_empty() or g.personnel<=0:
			continue
		var pos := Forces.position(g,state.simulation_unix_time)
		var center: Vector2 = view._map_to_screen(pos)
		if id in picked:
			draw_circle(center,17,Color("ffcd72"),false,2,true)
		if state.engaged(id):
			var wave := order_text(state,id)!="In combat"
			draw_circle(center,21,Color("76dce7") if wave else Color("ff7750"),false,2,true)
			draw_string(ThemeDB.fallback_font,center+Vector2(16,5),"+" if wave else "!",HORIZONTAL_ALIGNMENT_LEFT,-1,18,Color.WHITE)
		if view.overlay=="Supply":
			var stock := Forces.resources(g,state.simulation_unix_time)
			draw_rect(Rect2(center+Vector2(-17,13),Vector2(34,5)),Color.BLACK)
			draw_rect(Rect2(center+Vector2(-17,13),Vector2(34*stock.x/10000.0,5)),Color("85e7bc") if stock.x>3000 else Color.ORANGE_RED)
		var tint := Color("#ffcc60") if id in picked else (Color("77e5cb") if g.owner==state.selected_country_id else Color("ff8775") if manager.routes.relation(state.selected_country_id,g.owner)=="hostile" else Color.WHITE)
		if not g.target.is_empty() and id in picked:
			var previous := center
			for step in g.route:
				if g.departure+step[2]<=state.simulation_unix_time:
					continue
				var point: Vector2 = view._map_to_screen(Vector2(step[0],step[1]))
				if absf(point.x-previous.x)<180*view.zoom:
					draw_line(previous,point,tint,2,true)
				previous = point
			draw_circle(previous,5,tint,false,2,true)
		if not g.target.is_empty():
			draw_colored_polygon(PackedVector2Array([center+Vector2(14,-5),center+Vector2(21,0),center+Vector2(14,5)]),tint)
		draw_rect(Rect2(center-Vector2(12,9),Vector2(24,18)),Color("#122234"))
		draw_rect(Rect2(center-Vector2(12,9),Vector2(24,18)),tint,false,2)
		draw_string(ThemeDB.fallback_font,center+Vector2(-5,5),g.kind.left(1).to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,14,tint)
		if view.zoom>=18 or id in picked:
			draw_string(ThemeDB.fallback_font,center+Vector2(-14,-22),g.owner.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,13,tint)

func _draw_context(state: GameState) -> void:
	if view.overlay=="Roads" and view.zoom>=64:
		_draw_roads()
	if view.overlay=="Economy":
		var totals := {}
		for plant in state.economic_state[state.selected_country_id].industries.values():
			if plant.has("region_id"):
				totals[plant.region_id] = totals.get(plant.region_id,0)+1
		for id in totals:
			if view.parsed_subdivision_geometries.has(id):
				var ids: Array[String] = [id]
				var p: Vector2 = view._map_to_screen(view._get_subdivision_bounds(ids).get_center())
				draw_circle(p,13,Color("173e4e"))
				draw_string(ThemeDB.fallback_font,p+Vector2(-5,5),str(totals[id]))
	for battle in state.battles.values():
		var p: Vector2 = view._map_to_screen(Forces.xy(battle.site))
		draw_circle(p,24,Color("ff8053"),false,2)

var road_tiles := {}

func _draw_roads() -> void:
	var a: Vector2 = view._screen_to_map(Vector2.ZERO)
	var step: float = view.zoom*6.0
	for x in range(floori(a.x/6),floori(a.x/6)+ceili(size.x/step)+1):
		for y in range(floori(a.y/6)-ceili(size.y/step),floori(a.y/6)+1):
			var key := Vector2i(wrapi(x,-30,30),y)
			if not road_tiles.has(key):
				var img := Image.create(120,120,false,Image.FORMAT_RGBA8)
				var cell := (key+Vector2i(30,15))*120
				var routes = manager.routes
				var tile_id := str((key.y+15)*60+key.x+30)
				routes.sample(cell)
				var raw: PackedByteArray = routes.cache.get(tile_id,PackedByteArray())
				if raw.is_empty():
					continue
				for i in 14400:
					var bits := raw.decode_u16(i*2)
					if bits & routes.ROAD:
						img.set_pixel(i%120,119-i/120,Color("ffc96fbf"))
					elif bits & routes.RIVER:
						img.set_pixel(i%120,119-i/120,Color("52bdffaa"))
				if road_tiles.size()>=48:
					road_tiles.erase(road_tiles.keys()[0])
				road_tiles[key] = ImageTexture.create_from_image(img)
			draw_texture_rect(road_tiles[key],Rect2(view._map_to_screen(Vector2(x*6,y*6+6)),Vector2.ONE*step),false)
