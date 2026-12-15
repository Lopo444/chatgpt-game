extends Node3D
## Strategic Earth visual upgrade, Godot 4.4.1. Does not mutate GameState.
signal geographic_point_selected(latitude: float, longitude: float)
signal country_selected(country_id: String, country_name: String)

@export var globe_radius: float = 5.0
@export var initial_distance: float = 16.0
@export var minimum_distance: float = 6.5
@export var maximum_distance: float = 40.0
@export var orbit_sensitivity: float = 0.005
@export_range(-180.0, 180.0, 1.0) var longitude_offset_degrees: float = 180.0
@export var flip_longitude: bool = false

const POLITICAL := "res://assets/world/political_earth.png"
const IDS := "res://assets/world/country_ids.png"
const LOOKUP := "res://assets/world/country_lookup.json"
const FOCUS := "res://assets/world/country_focus.json"
const CITIES := "res://assets/world/major_cities.json"
const SURFACE := "res://src/world/earth_surface.gdshader"
const ATMOSPHERE := "res://src/world/earth_atmosphere.gdshader"

var _pivot: Node3D
var _camera: Camera3D
var _surface_material: ShaderMaterial
var _atmosphere: MeshInstance3D
var _city_root: Node3D
var _city_nodes: Array[Node3D] = []
var _id_image: Image
var _countries: Dictionary = {}
var _focus_points: Dictionary = {}
var _selected_index := 0
var _selected_code := ""
var _selected_name := ""
var _yaw := 0.0
var _pitch := 0.28
var _distance := 16.0
var _target_yaw := 0.0
var _target_pitch := 0.28
var _target_distance := 16.0
var _animating := false
var _dragging := false
var _moved := false
var _previous_mouse := Vector2.ZERO
var _title: Label
var _details: Label
var _search: OptionButton
var _mode: OptionButton
var _city_toggle: CheckButton
var _grid_toggle: CheckButton
var _atmosphere_toggle: CheckButton
var _city_visible := true

func _ready() -> void:
	_distance = clampf(initial_distance, minimum_distance, maximum_distance)
	_load_data()
	_build_scene()
	_build_interface()
	_update_camera()

func _read_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed != null else {}

func _load_data() -> void:
	if ResourceLoader.exists(IDS):
		var tex := load(IDS) as Texture2D
		if tex != null:
			_id_image = tex.get_image()
			if _id_image != null:
				_id_image.convert(Image.FORMAT_RGB8)
	var lookup: Variant = _read_json(LOOKUP)
	if lookup is Dictionary:
		_countries = lookup.get("countries", {})
	var focus: Variant = _read_json(FOCUS)
	if focus is Dictionary:
		_focus_points = focus
	if _id_image == null or _countries.is_empty():
		push_warning("Country data unavailable: country selection will not work.")

func _build_scene() -> void:
	_pivot = Node3D.new()
	_pivot.name = "CameraPivot"
	add_child(_pivot)
	_camera = Camera3D.new()
	_camera.name = "OrbitCamera"
	_camera.current = true
	_camera.fov = 55.0
	_camera.near = 0.05
	_camera.far = 200.0
	_pivot.add_child(_camera)

	var earth := MeshInstance3D.new()
	earth.name = "Earth"
	var sphere := SphereMesh.new()
	sphere.radius = globe_radius
	sphere.height = globe_radius * 2.0
	sphere.radial_segments = 192
	sphere.rings = 96
	earth.mesh = sphere
	_surface_material = ShaderMaterial.new()
	_surface_material.shader = load(SURFACE) as Shader
	_surface_material.set_shader_parameter("political_texture", load(POLITICAL))
	_surface_material.set_shader_parameter("country_id_texture", load(IDS))
	earth.material_override = _surface_material
	add_child(earth)

	_atmosphere = MeshInstance3D.new()
	_atmosphere.name = "Atmosphere"
	var shell := SphereMesh.new()
	shell.radius = globe_radius * 1.035
	shell.height = globe_radius * 2.07
	shell.radial_segments = 128
	shell.rings = 64
	_atmosphere.mesh = shell
	var atmosphere_mat := ShaderMaterial.new()
	atmosphere_mat.shader = load(ATMOSPHERE) as Shader
	_atmosphere.material_override = atmosphere_mat
	add_child(_atmosphere)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.rotation_degrees = Vector3(-35.0, -35.0, 0.0)
	sun.light_energy = 1.55
	add_child(sun)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.009, 0.018, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.65, 0.85)
	env.ambient_light_energy = 0.40
	world.environment = env
	add_child(world)
	_build_city_markers()

func _build_city_markers() -> void:
	_city_root = Node3D.new()
	_city_root.name = "MajorCityMarkers"
	add_child(_city_root)
	var data: Variant = _read_json(CITIES)
	if not (data is Dictionary):
		return
	var entries: Variant = data.get("cities", [])
	if not (entries is Array):
		return
	var marker_mesh := SphereMesh.new()
	marker_mesh.radius = 0.035
	marker_mesh.height = 0.07
	marker_mesh.radial_segments = 8
	marker_mesh.rings = 4
	var marker_mat := StandardMaterial3D.new()
	marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	marker_mat.albedo_color = Color(1.0, 0.80, 0.27)
	for entry in entries:
		if not (entry is Dictionary):
			continue
		var node := Node3D.new()
		node.name = str(entry.get("name", "City"))
		node.position = _geo_to_world(float(entry.get("lat", 0.0)), float(entry.get("lon", 0.0)), globe_radius * 1.008)
		_city_root.add_child(node)
		var dot := MeshInstance3D.new()
		dot.mesh = marker_mesh
		dot.material_override = marker_mat
		node.add_child(dot)
		_city_nodes.append(node)

func _build_interface() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(315, 0)
	canvas.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	_title = Label.new()
	_title.text = "STRATEGIC EARTH"
	_title.add_theme_font_size_override("font_size", 19)
	box.add_child(_title)
	_details = Label.new()
	_details.text = "Drag: orbit | Wheel: zoom | Click: select\nF: focus selected | R: reset camera"
	box.add_child(_details)
	_search = OptionButton.new()
	_search.add_item("Find a country...")
	var keys := _countries.keys()
	keys.sort_custom(func(a, b): return str(_countries[a].get("name", "")) < str(_countries[b].get("name", "")))
	for key in keys:
		var record: Variant = _countries[key]
		if record is Dictionary:
			_search.add_item(str(record.get("name", "Unknown")))
			_search.set_item_metadata(_search.item_count - 1, str(key))
	_search.item_selected.connect(_on_search_selected)
	box.add_child(_search)
	_mode = OptionButton.new()
	_mode.add_item("Political")
	_mode.add_item("Stylized terrain")
	_mode.add_item("Dark strategic")
	_mode.item_selected.connect(_on_mode_selected)
	box.add_child(_mode)
	_city_toggle = CheckButton.new()
	_city_toggle.text = "Major city markers"
	_city_toggle.button_pressed = true
	_city_toggle.toggled.connect(_on_city_toggled)
	box.add_child(_city_toggle)
	_grid_toggle = CheckButton.new()
	_grid_toggle.text = "Latitude / longitude grid"
	_grid_toggle.toggled.connect(_on_grid_toggled)
	box.add_child(_grid_toggle)
	_atmosphere_toggle = CheckButton.new()
	_atmosphere_toggle.text = "Atmosphere"
	_atmosphere_toggle.button_pressed = true
	_atmosphere_toggle.toggled.connect(_on_atmosphere_toggled)
	box.add_child(_atmosphere_toggle)
	var clear_button := Button.new()
	clear_button.text = "Clear country selection"
	clear_button.pressed.connect(_clear_selection)
	box.add_child(clear_button)
	var reset_button := Button.new()
	reset_button.text = "Reset camera"
	reset_button.pressed.connect(_reset_camera)
	box.add_child(reset_button)

func _on_mode_selected(index: int) -> void:
	_surface_material.set_shader_parameter("map_mode", index)

func _on_grid_toggled(enabled: bool) -> void:
	_surface_material.set_shader_parameter("show_grid", enabled)

func _on_city_toggled(enabled: bool) -> void:
	_city_visible = enabled
	_city_root.visible = enabled

func _on_atmosphere_toggled(enabled: bool) -> void:
	_atmosphere.visible = enabled

func _on_search_selected(index: int) -> void:
	if index <= 0:
		return
	var key := str(_search.get_item_metadata(index))
	_select_country(int(key))
	var focus: Variant = _focus_points.get(key, {})
	if focus is Dictionary and not focus.is_empty():
		_focus_geographic(float(focus.get("lat", 0.0)), float(focus.get("lon", 0.0)))

func _process(delta: float) -> void:
	if _animating:
		var weight := minf(1.0, delta * 4.5)
		_yaw = lerp_angle(_yaw, _target_yaw, weight)
		_pitch = lerpf(_pitch, _target_pitch, weight)
		_distance = lerpf(_distance, _target_distance, weight)
		_update_camera()
		if absf(wrapf(_yaw - _target_yaw, -PI, PI)) < 0.002 and absf(_pitch - _target_pitch) < 0.002 and absf(_distance - _target_distance) < 0.03:
			_animating = false
	if _city_visible and _camera != null:
		var camera_dir := _camera.global_position.normalized()
		for node in _city_nodes:
			node.visible = node.position.normalized().dot(camera_dir) > 0.16 and _distance < 24.0

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F and _selected_index != 0:
			var focus: Variant = _focus_points.get(str(_selected_index), {})
			if focus is Dictionary and not focus.is_empty():
				_focus_geographic(float(focus.get("lat", 0.0)), float(focus.get("lon", 0.0)))
		elif event.keycode == KEY_R:
			_reset_camera()
	elif event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			if mouse.pressed:
				_dragging = true
				_moved = false
				_previous_mouse = mouse.position
				_animating = false
			else:
				if _dragging and not _moved:
					_pick(mouse.position)
				_dragging = false
		elif mouse.pressed and mouse.button_index == MOUSE_BUTTON_WHEEL_UP:
			_distance = maxf(minimum_distance, _distance * 0.88)
			_animating = false
			_update_camera()
		elif mouse.pressed and mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_distance = minf(maximum_distance, _distance * 1.12)
			_animating = false
			_update_camera()
	elif event is InputEventMouseMotion and _dragging:
		var motion := event as InputEventMouseMotion
		var diff := motion.position - _previous_mouse
		_previous_mouse = motion.position
		if diff.length_squared() > 0.0:
			_moved = true
			_yaw -= diff.x * orbit_sensitivity
			_pitch = clampf(_pitch + diff.y * orbit_sensitivity, -1.48, 1.48)
			_update_camera()

func _update_camera() -> void:
	_pivot.rotation = Vector3(_pitch, _yaw, 0.0)
	_camera.position = Vector3(0.0, 0.0, _distance)
	_camera.look_at(Vector3.ZERO, Vector3.UP)

func _reset_camera() -> void:
	_target_yaw = 0.0
	_target_pitch = 0.28
	_target_distance = clampf(initial_distance, minimum_distance, maximum_distance)
	_animating = true

func _geo_to_world(lat: float, lon: float, radius: float) -> Vector3:
	var mapped_lon := lon - longitude_offset_degrees
	if flip_longitude:
		mapped_lon = -lon - longitude_offset_degrees
	var lat_rad := deg_to_rad(lat)
	var lon_rad := deg_to_rad(mapped_lon)
	return Vector3(sin(lon_rad) * cos(lat_rad), sin(lat_rad), cos(lon_rad) * cos(lat_rad)) * radius

func _focus_geographic(lat: float, lon: float) -> void:
	var point := _geo_to_world(lat, lon, 1.0)
	_target_yaw = atan2(point.x, point.z)
	_target_pitch = clampf(-asin(clampf(point.y, -1.0, 1.0)), -1.48, 1.48)
	_target_distance = 10.5
	_animating = true

func _pick(screen_position: Vector2) -> void:
	var origin := _camera.project_ray_origin(screen_position)
	var direction := _camera.project_ray_normal(screen_position).normalized()
	var b := 2.0 * origin.dot(direction)
	var c := origin.length_squared() - globe_radius * globe_radius
	var discriminant := b * b - 4.0 * c
	if discriminant < 0.0:
		return
	var t := (-b - sqrt(discriminant)) / 2.0
	if t < 0.0:
		return
	var hit := (origin + direction * t).normalized()
	var lat := rad_to_deg(asin(clampf(hit.y, -1.0, 1.0)))
	var lon := rad_to_deg(atan2(hit.x, hit.z))
	geographic_point_selected.emit(lat, lon)
	var index := _lookup_index(lat, lon)
	if index != 0 and _countries.has(str(index)):
		_select_country(index)
		_details.text += "\nClick: %.2f°, %.2f°" % [lat, lon]
	else:
		_clear_selection()
		_details.text = "Ocean\nClick: %.2f°, %.2f°" % [lat, lon]

func _lookup_index(lat: float, lon: float) -> int:
	if _id_image == null:
		return 0
	var mapped_lon := -lon if flip_longitude else lon
	mapped_lon = wrapf(mapped_lon + longitude_offset_degrees, -180.0, 180.0)
	var x := clampi(int((mapped_lon + 180.0) / 360.0 * _id_image.get_width()), 0, _id_image.get_width() - 1)
	var y := clampi(int((90.0 - lat) / 180.0 * _id_image.get_height()), 0, _id_image.get_height() - 1)
	var color := _id_image.get_pixel(x, y)
	return int(round(color.r * 255.0)) + (int(round(color.g * 255.0)) << 8) + (int(round(color.b * 255.0)) << 16)

func _select_country(index: int) -> void:
	var record: Variant = _countries.get(str(index), {})
	if not (record is Dictionary) or record.is_empty():
		return
	_selected_index = index
	_selected_code = str(record.get("id", ""))
	_selected_name = str(record.get("name", "Unknown"))
	_title.text = _selected_name
	_details.text = "Country ID: %s\nPress F to focus camera" % _selected_code
	var red := float(index & 255) / 255.0
	var green := float((index >> 8) & 255) / 255.0
	var blue := float((index >> 16) & 255) / 255.0
	_surface_material.set_shader_parameter("selected_id", Vector3(red, green, blue))
	_surface_material.set_shader_parameter("selection_active", true)
	country_selected.emit(_selected_code, _selected_name)

func _clear_selection() -> void:
	_selected_index = 0
	_selected_code = ""
	_selected_name = ""
	_surface_material.set_shader_parameter("selection_active", false)
	_title.text = "STRATEGIC EARTH"
	_details.text = "Drag: orbit | Wheel: zoom | Click: select\nF: focus selected | R: reset camera"
	_search.select(0)
