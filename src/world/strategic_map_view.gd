class_name StrategicMapView
extends Control

signal territory_selected(territory_id: String)

var world_simulation: WorldSimulation = null
var game_state: GameState = null
var camera_offset: Vector2 = Vector2(420, 210)
var zoom: float = 1.0
var dragging: bool = false
var drag_start: Vector2 = Vector2.ZERO
var drag_origin: Vector2 = Vector2.ZERO
var selected_territory_id: String = ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func configure(
	simulation: WorldSimulation,
	state: GameState
) -> void:
	world_simulation = simulation
	game_state = state
	queue_redraw()


func set_game_state(state: GameState) -> void:
	game_state = state
	queue_redraw()


func refresh() -> void:
	queue_redraw()


func _draw() -> void:
	if world_simulation == null or game_state == null:
		return

	var territory_ids: Array[String] = world_simulation.get_territory_ids()
	for territory_id in territory_ids:
		_draw_territory(territory_id)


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
	if event is InputEventMouseButton:
		var mouse_event: InputEventMouseButton = event
		if mouse_event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom = minf(2.5, zoom * 1.1)
			queue_redraw()
			accept_event()
		elif mouse_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom = maxf(0.5, zoom / 1.1)
			queue_redraw()
			accept_event()
		elif mouse_event.button_index == MOUSE_BUTTON_LEFT:
			if mouse_event.pressed:
				dragging = true
				drag_start = mouse_event.position
				drag_origin = camera_offset
			else:
				if dragging and mouse_event.position.distance_to(drag_start) < 5.0:
					_select_nearest(mouse_event.position)
				dragging = false
			accept_event()
	elif event is InputEventMouseMotion and dragging:
		var motion_event: InputEventMouseMotion = event
		camera_offset = drag_origin - (
			motion_event.position - drag_start
		) / zoom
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


func _map_to_screen(map_position: Vector2) -> Vector2:
	return (map_position - camera_offset) * zoom + get_size() / 2.0


func _screen_to_map(screen_position: Vector2) -> Vector2:
	return (screen_position - get_size() / 2.0) / zoom + camera_offset


func _get_country_color(country_id: String) -> Color:
	var country: Dictionary = world_simulation.get_country_definition(country_id)
	if country.is_empty():
		return Color.GRAY
	return Color(country["color"])
