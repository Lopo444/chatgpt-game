extends RefCounted

const MAX_WIDTH := 32768
const LIMIT := 64
const OCEAN := Color("#112b40")
const COLORS := ["67977d","bc9169","7d99b2","ae7075","9d94c1","a1b074","548d96",
	"d0ad70","789577","af897f","7098b4","bfa483","7caf9d"]
var countries: Array
var tiles: Dictionary
var file: FileAccess
var cache := {}
var micro := {}
var material := ShaderMaterial.new()
var water := ImageTexture.create_from_image(Image.create(258,258,false,Image.FORMAT_RG8))
var palette: ImageTexture

func _init() -> void:
	var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/earth.json"))
	countries = index.countries
	tiles = index.tiles
	for key in index.micro:
		micro[int(key)] = GeographicGeometry.parse_geometry(index.micro[key])
	file = FileAccess.open("res://assets/world/earth.bin", FileAccess.READ)
	material.shader = preload("res://src/world/earth.gdshader")

	material.set_shader_parameter("relief",preload("res://assets/world/blue_marble.jpg"))

func refresh(world: WorldSimulation, state: GameState) -> void:
	var image := Image.create(countries.size(), 2, false, Image.FORMAT_RGBA8)
	image.fill(OCEAN)
	var regions := world.get_geographic_region_ids()
	for i in range(1, countries.size()):
		var region := "region_" + str(countries[i].id)
		var fill := Color(COLORS[posmod(int(countries[i].color)-1, COLORS.size())])
		var edge := fill.darkened(0.48)
		if region in regions:
			var owner := world.get_region_owner(state, region)
			var controller := world.get_region_controller(state, region)
			fill = Color(world.get_country_definition(owner).get("color", fill.to_html()))
			edge = Color(world.get_country_definition(controller).get("color", fill.to_html()))
			if controller == owner:
				edge = fill.darkened(0.48)
		image.set_pixel(i, 0, fill)
		image.set_pixel(i, 1, edge)
	palette = ImageTexture.create_from_image(image)
	material.set_shader_parameter("palette", palette)

func tile(width: int, x: int, y: int) -> Dictionary:
	var key := "%d/%d/%d" % [width, posmod(x, width >> 8), y]
	if not tiles.has(key):
		return {}
	if cache.has(key):
		var hit: Dictionary = cache[key]
		cache.erase(key)
		cache[key] = hit
		return hit
	var span: Array = tiles[key]
	file.seek(int(span[0]))
	var data := file.get_buffer(int(span[1])).decompress(258*258*2, FileAccess.COMPRESSION_DEFLATE)
	if data.size() != 258*258*2:
		push_error("Invalid Earth tile " + key)
		return {}
	var image := Image.create_from_data(258, 258, false, Image.FORMAT_RG8, data)
	var entry := {"data": data, "texture": ImageTexture.create_from_image(image)}
	if cache.size() >= LIMIT:
		cache.erase(cache.keys()[0])
	cache[key] = entry
	return entry

func code_at(lon: float, lat: float) -> int:
	if not GeographicProjection.is_valid_coordinate(lon, lat):
		return -1
	for code in micro:
		if GeographicGeometry.is_point_in_geometry(Vector2(lon, lat), micro[code]):
			return code
	var x := posmod(floori((lon + 180.0) * MAX_WIDTH / 360.0), MAX_WIDTH)
	var y := clampi(floori((90.0 - lat) * MAX_WIDTH / 360.0), 0, (MAX_WIDTH >> 1)-1)
	var entry := tile(MAX_WIDTH, x >> 8, y >> 8)
	if entry.is_empty():
		return 0
	return entry.data.decode_u16(2*((y%256+1)*258+x%256+1))

func draw(view: Control, center: Vector2, scale: float) -> void:
	material.set_shader_parameter("center",Vector2(center.x,-center.y))
	material.set_shader_parameter("viewport",view.size)
	material.set_shader_parameter("scale_px",scale)
	var width := 1024
	while width < MAX_WIDTH and width < scale * 300.0:
		width *= 2
	var side := 256.0 * 360.0 * scale / width
	var origin := view.size*0.5 - Vector2(center.x+180, 90-center.y)*scale
	for y in range(maxi(0, floori(-origin.y/side)), mini(width >> 9, ceili((view.size.y-origin.y)/side))):
		for x in range(floori(-origin.x/side), ceili((view.size.x-origin.x)/side)):
			var entry := tile(width, x, y)

			var start := (origin + Vector2(x,y)*side).round()
			var end := (origin + Vector2(x+1,y+1)*side).round()
			view.draw_texture_rect_region(entry.get("texture", water), Rect2(start, end-start), Rect2(1,1,256,256))
