class_name StrategicMapView
extends Control

signal earth_inspected(label: String, coordinates: Vector2)
var atlas := preload("res://src/world/earth_atlas.gd").new()
var location := {}
var operations = null
var overlay := "Hybrid"
var labels

func _get_tooltip(at: Vector2) -> String:
	if labels==null or map_mode!=MapMode.GLOBAL or dragging:
		return ""
	var item: Dictionary = labels.pick(at)
	if item:
		return item.tip
	var pos := _screen_to_map(at)
	pos.x = wrapf(pos.x,-180,180)
	var code := atlas.code_at(pos.x,pos.y)
	if code<=0:
		return ""
	var country: Dictionary = atlas.countries[code]
	var region := world_simulation.subdivision_at(pos) if zoom>=12 else {}
	return str(country.name)+("   /   "+str(region.name) if region.get("adm0")==country.id else "")+"\n%.2f° lat    %.2f° lon" % [pos.y,pos.x]

func focus_point(pos: Vector2, scale: float) -> void:
	zoom = clampf(scale,zoom_min,zoom_max)
	camera_offset = pos
	_clamp_camera_offset()
	queue_redraw()


func set_overlay(value: String) -> void:
	overlay = value
	atlas.material.set_shader_parameter("tint",{"Terrain":0.0,"Political":0.81,"Control":0.5}.get(value,0.22))
	queue_redraw()

signal territory_selected(territory_id: String)
signal region_selected(region_id: String)
signal subdivision_selected(region_id: String)

enum MapMode {
	GLOBAL,
	REGIONAL,
	SUBDIVISION,
}

var world_simulation: WorldSimulation = null
var game_state: GameState = null
var map_mode: MapMode = MapMode.REGIONAL
var camera_offset: Vector2 = Vector2(420, 210)
var zoom: float = 1.0
var zoom_min: float = 0.5
var zoom_max: float = 2.5
var camera_bounds: Rect2 = Rect2(0, 0, 900, 450)
var parsed_subdivision_geometries: Dictionary = {}
var background_color: Color = Color(0.06, 0.08, 0.11)
var dragging: bool = false
var drag_start: Vector2 = Vector2.ZERO
var drag_origin: Vector2 = Vector2.ZERO
var selected_territory_id: String = ""
var selected_region_id: String = ""
var selected_subdivision_id: String = ""


func _ready() -> void:
	resized.connect(_fit_earth)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _fit_earth() -> void:
	if map_mode != MapMode.GLOBAL:
		return
	var fitted := zoom <= zoom_min
	zoom_min = maxf(1.0, size.x / 360.0)
	zoom = zoom_min if fitted else maxf(zoom_min, zoom)
	_clamp_camera_offset()
	queue_redraw()


func configure(
	simulation: WorldSimulation,
	state: GameState
) -> void:
	world_simulation = simulation
	game_state = state
	location.clear()
	selected_region_id = ""
	atlas.material.set_shader_parameter("selected", 0)
	atlas.refresh(simulation, state)
	set_map_mode(MapMode.GLOBAL)
	_prepare_subdivision_geometry_cache()
	if not labels:
		labels = preload("res://src/ui/geo_labels.gd").new()
		labels.setup(self)
		mouse_exited.connect(func():
			labels.hover = ""
			labels.queue_redraw())
	queue_redraw()


func set_game_state(state: GameState) -> void:
	game_state = state
	refresh()


func refresh() -> void:
	atlas.refresh(world_simulation, game_state)
	queue_redraw()


func set_map_mode(mode: MapMode) -> void:
	if operations != null and mode != MapMode.GLOBAL:
		operations.clear_selection()
	map_mode = mode
	material = atlas.material if mode == MapMode.GLOBAL else null
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if map_mode == MapMode.GLOBAL:
		camera_offset = Vector2.ZERO
		camera_bounds = Rect2(-180, -90, 360, 180)
		zoom_min = maxf(1.0, size.x / 360.0)
		zoom_max = 256.0
		zoom = zoom_min
	else:
		if map_mode == MapMode.REGIONAL:
			camera_offset = Vector2(420, 210)
			camera_bounds = Rect2(0, 0, 900, 450)
			zoom_min = 0.5
			zoom_max = 2.5
			zoom = 1.0
		else:
			zoom_min = 1.0
			zoom_max = 1000.0
			_fit_subdivision_view()
	_clamp_camera_offset()
	queue_redraw()


func get_map_mode() -> MapMode:
	return map_mode


func _draw() -> void:
	if labels:
		labels.queue_redraw()
	if operations != null:
		operations.queue_redraw()
	if world_simulation == null or game_state == null:
		return

	if map_mode == MapMode.GLOBAL:
		atlas.draw(self, camera_offset, zoom)
	elif map_mode == MapMode.SUBDIVISION:
		for region_id in world_simulation.get_regional_territory_ids():
			_draw_subdivision(region_id)
	else:
		var territory_ids: Array[String] = world_simulation.get_territory_ids()
		for territory_id in territory_ids:
			_draw_territory(territory_id)


func _draw_subdivision(region_id: String) -> void:
	var region: Dictionary = world_simulation.get_regional_territory_definition(
		region_id
	)
	var parsed_geometry: Dictionary = parsed_subdivision_geometries.get(
		region_id,
		{}
	)
	if region.is_empty() or parsed_geometry.is_empty():
		return

	var owner_id: String = world_simulation.get_regional_territory_owner(
		game_state,
		region_id
	)
	var controller_id: String = world_simulation.get_regional_territory_controller(
		game_state,
		region_id
	)
	var owner_color: Color = _get_country_color(owner_id)
	var controller_color: Color = _get_country_color(controller_id)

	for polygon in parsed_geometry["polygons"]:
		var exterior: PackedVector2Array = polygon["exterior"]
		var screen_exterior: PackedVector2Array = _transform_ring(exterior)
		draw_colored_polygon(screen_exterior, owner_color)
		for hole in polygon["holes"]:
			var screen_hole: PackedVector2Array = _transform_ring(hole)
			draw_colored_polygon(screen_hole, background_color)
			draw_polyline(
				screen_hole,
				controller_color,
				maxf(1.0, 1.5 * zoom)
			)
		draw_polyline(
			screen_exterior,
			controller_color,
			maxf(1.0, 1.5 * zoom)
		)

	var center: Dictionary = region["center"]
	var center_position: Vector2 = _map_to_screen(
		GeographicProjection.project(
			float(center["longitude"]),
			float(center["latitude"])
		)
	)
	if owner_id != controller_id:
		var marker_size: float = 7.0 * zoom
		draw_line(
			center_position - Vector2(marker_size, marker_size),
			center_position + Vector2(marker_size, marker_size),
			Color.WHITE,
			maxf(1.0, 2.0 * zoom)
		)
		draw_line(
			center_position + Vector2(marker_size, -marker_size),
			center_position - Vector2(marker_size, -marker_size),
			Color.WHITE,
			maxf(1.0, 2.0 * zoom)
		)

	if region_id == selected_subdivision_id:
		draw_arc(
			center_position,
			12.0 * zoom,
			0.0,
			TAU,
			24,
			Color.YELLOW,
			maxf(2.0, 3.0 * zoom)
		)


func _draw_territory(territory_id: String) -> void:
	var territory: Dictionary = world_simulation.get_territory_definition(
		territory_id
	)
	var map_position: Dictionary = territory["map_position"]
	var screen_position: Vector2 = _map_to_screen(
		Vector2(float(map_position["x"]), float(map_position["y"]))
	)
	var owner_id: String = game_state.get_territory_owner(territory_id)
	var controller_id: String = game_state.get_territory_controller(territory_id)
	var owner_color: Color = _get_country_color(owner_id)
	var controller_color: Color = _get_country_color(controller_id)
	var radius: float = 30.0 * zoom

	draw_circle(screen_position, radius, owner_color)
	draw_arc(
		screen_position,
		radius + 4.0 * zoom,
		0.0,
		TAU,
		32,
		controller_color,
		maxf(2.0, 3.0 * zoom)
	)

	if owner_id != controller_id:
		var marker_size: float = 7.0 * zoom
		draw_line(
			screen_position - Vector2(marker_size, marker_size),
			screen_position + Vector2(marker_size, marker_size),
			Color.WHITE,
			maxf(1.0, 2.0 * zoom)
		)
		draw_line(
			screen_position + Vector2(marker_size, -marker_size),
			screen_position - Vector2(marker_size, -marker_size),
			Color.WHITE,
			maxf(1.0, 2.0 * zoom)
		)

	if territory_id == selected_territory_id:
		draw_arc(
			screen_position,
			radius + 10.0 * zoom,
			0.0,
			TAU,
			32,
			Color.YELLOW,
			maxf(2.0, 3.0 * zoom)
		)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and labels and not dragging:
		var next: String = labels.pick(event.position).get("name","")
		if next!=labels.hover:
			labels.hover = next
			labels.queue_redraw()
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if map_mode == MapMode.GLOBAL and mouse_event.button_index == MOUSE_BUTTON_RIGHT and operations != null:
			if mouse_event.pressed:
				operations.click(mouse_event.position,true)
			accept_event()
			return
		if map_mode == MapMode.GLOBAL and mouse_event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			if mouse_event.pressed:
				var anchor := _screen_to_map(mouse_event.position)
				zoom = clampf(zoom * (1.25 if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.8), zoom_min, zoom_max)
				camera_offset += anchor - _screen_to_map(mouse_event.position)
				_clamp_camera_offset()
				queue_redraw()
			accept_event()
		elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = minf(zoom_max, zoom * 1.1)
			zoom = maxf(zoom_min, zoom)
			_clamp_camera_offset()
			queue_redraw()
			accept_event()
		elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = maxf(zoom_min, zoom / 1.1)
			zoom = minf(zoom_max, zoom)
			_clamp_camera_offset()
			queue_redraw()
			accept_event()
		elif mouse_event.button_index == MOUSE_BUTTON_LEFT:
			if mouse_event.pressed:
				dragging = true
				drag_start = mouse_event.position
				drag_origin = camera_offset
			else:
				if dragging and mouse_event.position.distance_to(drag_start) < 5.0:
					if map_mode == MapMode.GLOBAL:
						if operations == null or not operations.click(mouse_event.position,false,mouse_event.ctrl_pressed):
							var target: Dictionary = labels.pick(mouse_event.position) if labels else {}
							_select_region(_map_to_screen(target.pos) if target else mouse_event.position,target.get("name","") if target.get("city",false) else "")
					elif map_mode == MapMode.SUBDIVISION:
						_select_subdivision(mouse_event.position)
					else:
						_select_nearest(mouse_event.position)
				dragging = false
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		var motion_event: InputEventMouseMotion = event
		camera_offset = drag_origin - (
			(motion_event.position - drag_start) * (Vector2(1,-1) if map_mode == MapMode.GLOBAL else Vector2.ONE)
		) / zoom
		_clamp_camera_offset()
		queue_redraw()
		accept_event()


func _select_nearest(screen_position: Vector2) -> void:
	if world_simulation == null:
		return
	var map_position: Vector2 = _screen_to_map(screen_position)
	var nearest_id: String = ""
	var nearest_distance: float = 45.0
	for territory_id in world_simulation.get_territory_ids():
		var territory: Dictionary = world_simulation.get_territory_definition(
			territory_id
		)
		var position_data: Dictionary = territory["map_position"]
		var territory_position: Vector2 = Vector2(
			float(position_data["x"]),
			float(position_data["y"])
		)
		var distance: float = map_position.distance_to(territory_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest_id = territory_id

	if not nearest_id.is_empty():
		selected_territory_id = nearest_id
		territory_selected.emit(nearest_id)
		queue_redraw()


func _select_region(screen_position: Vector2, city := "") -> void:
	var map_position: Vector2 = _screen_to_map(screen_position)
	map_position.x = wrapf(map_position.x, -180, 180)
	var code := atlas.code_at(map_position.x, map_position.y)
	if code < 0:
		return
	var record: Dictionary = atlas.countries[code]
	atlas.material.set_shader_parameter("selected", code)
	selected_region_id = ""
	var candidate := "region_" + str(record.id)
	if candidate in world_simulation.get_geographic_region_ids():
		selected_region_id = candidate
		region_selected.emit(candidate)
	location = {"longitude": map_position.x, "latitude": map_position.y, "adm0": record.id, "region_id": selected_region_id}
	if city:
		location.city = city
	var label := str(record.name)
	var area := world_simulation.subdivision_at(map_position)
	if area.get("adm0") == record.id:
		location["territory_id"] = area.territory_id
		location["area_name"] = area.name
		label += " / " + str(area.name)
	earth_inspected.emit(label, map_position)
	queue_redraw()


func _select_subdivision(screen_position: Vector2) -> void:
	var map_position: Vector2 = _screen_to_map(screen_position)
	var region_id: String = GeographicGeometry.find_region_at_point(
		map_position,
		parsed_subdivision_geometries
	)
	if region_id.is_empty():
		return
	selected_subdivision_id = region_id
	subdivision_selected.emit(region_id)
	queue_redraw()


func _map_to_screen(map_position: Vector2) -> Vector2:
	if map_mode == MapMode.GLOBAL:
		return size*0.5 + Vector2(wrapf(map_position.x-camera_offset.x,-180,180), camera_offset.y-map_position.y)*zoom
	return map_to_screen(
		map_position,
		camera_offset,
		zoom,
		get_size()
	)


func _screen_to_map(screen_position: Vector2) -> Vector2:
	if map_mode == MapMode.GLOBAL:
		return camera_offset + (screen_position-size*0.5)*Vector2(1,-1)/zoom
	return screen_to_map(
		screen_position,
		camera_offset,
		zoom,
		get_size()
	)


static func map_to_screen(
	map_position: Vector2,
	camera_position: Vector2,
	map_zoom: float,
	viewport_size: Vector2
) -> Vector2:
	return (map_position - camera_position) * map_zoom + viewport_size / 2.0


static func screen_to_map(
	screen_position: Vector2,
	camera_position: Vector2,
	map_zoom: float,
	viewport_size: Vector2
) -> Vector2:
	return (screen_position - viewport_size / 2.0) / map_zoom + camera_position


func _prepare_subdivision_geometry_cache() -> void:
	parsed_subdivision_geometries.clear()
	if world_simulation == null:
		return
	for region_id in world_simulation.get_regional_territory_ids():
		var geometry: Dictionary = world_simulation.get_regional_territory_geometry(
			region_id
		)
		var parsed_geometry: Dictionary = GeographicGeometry.parse_geometry(
			geometry
		)
		if not parsed_geometry.is_empty():
			parsed_subdivision_geometries[region_id] = parsed_geometry


func _fit_subdivision_view() -> void:
	if world_simulation == null or game_state == null:
		return
	var region_ids: Array[String] = world_simulation.get_regional_territory_ids_by_country(
		game_state.get_selected_country_id()
	)
	if region_ids.is_empty():
		region_ids = world_simulation.get_regional_territory_ids()
	var bounds: Rect2 = _get_subdivision_bounds(region_ids)
	if bounds.size == Vector2.ZERO:
		return
	camera_offset = bounds.get_center()
	var viewport_size: Vector2 = get_size()
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return
	var fit_zoom: float = minf(
		viewport_size.x / bounds.size.x,
		viewport_size.y / bounds.size.y
	) * 0.8
	zoom = clampf(fit_zoom, zoom_min, zoom_max)
	camera_bounds = Rect2(
		bounds.position - Vector2(5.0, 5.0),
		bounds.size + Vector2(10.0, 10.0)
	)


func _get_subdivision_bounds(region_ids: Array[String]) -> Rect2:
	var min_x: float = INF
	var min_y: float = INF
	var max_x: float = -INF
	var max_y: float = -INF
	for region_id in region_ids:
		var parsed_geometry: Dictionary = parsed_subdivision_geometries.get(
			region_id,
			{}
		)
		if parsed_geometry.is_empty():
			continue
		for polygon in parsed_geometry["polygons"]:
			for point in polygon["exterior"]:
				min_x = minf(min_x, point.x)
				min_y = minf(min_y, point.y)
				max_x = maxf(max_x, point.x)
				max_y = maxf(max_y, point.y)
	if min_x == INF:
		return Rect2()
	return Rect2(
		Vector2(min_x, min_y),
		Vector2(max_x - min_x, max_y - min_y)
	)


func _transform_ring(ring: PackedVector2Array) -> PackedVector2Array:
	var result: PackedVector2Array = PackedVector2Array()
	for point in ring:
		result.append(_map_to_screen(point))
	return result


func _clamp_camera_offset() -> void:
	if map_mode == MapMode.GLOBAL:
		camera_offset.x = wrapf(camera_offset.x,-180,180)
		var limit := maxf(0,90-size.y*0.5/zoom)
		camera_offset.y = clampf(camera_offset.y,-limit,limit)
		return
	camera_offset.x = clampf(
		camera_offset.x,
		camera_bounds.position.x,
		camera_bounds.end.x
	)
	camera_offset.y = clampf(
		camera_offset.y,
		camera_bounds.position.y,
		camera_bounds.end.y
	)


func _get_country_color(country_id: String) -> Color:
	var country: Dictionary = world_simulation.get_country_definition(country_id)
	if country.is_empty():
		return Color.GRAY
	return Color(country["color"])
