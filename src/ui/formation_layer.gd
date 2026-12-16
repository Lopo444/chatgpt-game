extends Control

const Forces = preload("res://src/military/formations.gd")
var view: Control
var manager: GameManager
var info: Label
var selected := ""
var deploying := false

func setup(map: Control, game: GameManager, label: Label) -> void:
	view = map
	manager = game
	info = label
	mouse_filter = MOUSE_FILTER_IGNORE
	view.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	manager.simulation_advanced.connect(update_status)
	manager.country_selected.connect(func(_id): clear_selection())
	manager.game_loaded.connect(func(_slot): clear_selection())
	manager.game_started.connect(clear_selection)

func clear_selection() -> void:
	selected = ""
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
	var group: Dictionary = state.formations[selected]
	deploying = group.origin.is_empty()
	if not deploying:
		view.camera_offset = Forces.position(group,state.simulation_unix_time)
		view.zoom = maxf(view.zoom,24.0)
		view._clamp_camera_offset()
		view.queue_redraw()
	update_status()

func click(screen: Vector2, right: bool) -> bool:
	var state := manager.game_state
	if not right and not deploying:
		for id in state.formations:
			var g: Dictionary = state.formations[id]
			if g.origin.is_empty() or g.personnel<=0 or g.owner != state.selected_country_id:
				continue
			var pos := Forces.position(g,state.simulation_unix_time)
			if screen.distance_to(view._map_to_screen(pos)) <= 13:
				selected = id
				update_status()
				return true
		clear_selection()
		return false
	if selected.is_empty():
		return false
	var point: Vector2 = view._screen_to_map(screen)
	point.x = wrapf(point.x,-180,180)
	if right and Input.is_key_pressed(KEY_SHIFT):
		if manager.cancel_movement(selected):
			update_status()
		else:
			info.text = "Cannot halt at this location."
		return true
	if not manager.order_formation(selected,point):
		info.text = "Order declined. Check land access, range and supply. Shift-right-click to halt."
		return true
	deploying = false
	update_status()
	return true

func update_status() -> void:
	queue_redraw()
	if selected.is_empty() or view.map_mode != 0:
		return
	var state := manager.game_state
	var g: Dictionary = state.formations[selected]
	var status := "Click home territory to deploy"
	if not g.target.is_empty():
		status = "To %s | %d min remaining" % [g.target.name, ceili((g.arrival-state.simulation_unix_time)/60.0)]
	elif not deploying:
		status = "%s | Right-click friendly land to move" % g.origin.name
	if state.engaged(selected):
		status = "Engaged | Rejoin battle for tactical control"
	var stock := Forces.resources(g,state.simulation_unix_time)
	status += " | Supply %d%% | Ready %d%%" % [stock.x/100,stock.y/100]
	var equipment := PackedStringArray()
	for item in g.equipment:
		equipment.append("%d %s" % [g.equipment[item],item.replace("_"," ")])
	info.text = "%s | %d personnel | %s | %s" % [Forces.templates[g.kind].name+" "+selected.get_slice("_",3),g.personnel,", ".join(equipment),status]

func _draw() -> void:
	if view.map_mode != 0 or not manager.game_active:
		return
	if view.zoom >= 64.0:
		var extent: Vector2 = view.size/view.zoom
		var bounds := Rect2(view.camera_offset-extent*0.5,extent)
		var scale_xy := Vector2(view.zoom,-view.zoom)
		for part in manager.world_simulation.visible_subdivisions(bounds):
			var offset: Vector2 = size*0.5+(Vector2(part[2],0)-view.camera_offset)*scale_xy
			draw_set_transform(offset,0,scale_xy)
			var highlight: bool = part[0] == view.location.get("territory_id","")
			for ring in part[1]:
				draw_polyline(ring,Color("#ffdd88") if highlight else Color("#20304664"),-1)
		draw_set_transform(Vector2.ZERO)
	var state := manager.game_state
	for id in state.formations:
		var g: Dictionary = state.formations[id]
		if g.origin.is_empty() or g.personnel<=0:
			continue
		var pos := Forces.position(g,state.simulation_unix_time)
		var center: Vector2 = view._map_to_screen(pos)
		if state.engaged(id):
			draw_circle(center,20,Color("#ff7750"),false,3,true)
		var tint := Color("#ffcc60") if id == selected else Color.WHITE
		if not g.target.is_empty():
			var previous := center
			for step in g.route:
				if g.departure+step[2]<=state.simulation_unix_time:
					continue
				var point: Vector2 = view._map_to_screen(Vector2(step[0],step[1]))
				if absf(point.x-previous.x)<180*view.zoom:
					draw_line(previous,point,tint,2,true)
				previous = point
			draw_circle(previous,5,tint,false,2,true)
		draw_rect(Rect2(center-Vector2(12,9),Vector2(24,18)),Color("#122234"))
		draw_rect(Rect2(center-Vector2(12,9),Vector2(24,18)),tint,false,2)
		draw_string(ThemeDB.fallback_font,center+Vector2(-5,5),g.kind.left(1).to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,14,tint)
		draw_string(ThemeDB.fallback_font,center+Vector2(-14,-14),g.owner.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,13,tint)
