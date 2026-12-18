extends RefCounted
## North-positive cells. IDs occupy the low 13 bits, then road, river and summit.
static var relations: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/campaign_relations.json"))

var treaties := {}

static func valid_treaties(data: Dictionary) -> bool:
	var links = data.get("treaties",{})
	if not links is Dictionary:
		return false
	for pair in links:
		if not pair is String:
			return false
		var ids: PackedStringArray = pair.split("|")
		if ids.size()!=2 or ids[0]>=ids[1] or not data.countries.has(ids[0]) or not data.countries.has(ids[1]):
			return false
		if links[pair] not in ["war","peace","allied","access","trade","sanctions"]:
			return false
	return true

static func pair_key(a: String,b: String) -> String:
	return a+"|"+b if a<b else b+"|"+a

func relation(actor: String, country: String) -> String:
	if actor==country:
		return "friendly"
	var pact: String = treaties.get(pair_key(actor,country),"")
	if pact!="":
		return "hostile" if pact=="war" else pact
	for kind in ["allied","hostile"]:
		if country in relations.get(actor,{}).get(kind,[]):
			return kind
	return "neutral"

func access(actor: String, country: String) -> bool:
	return relation(actor,country) in ["friendly","allied","access"] or treaties.get(pair_key(actor,country))=="war"

const ROAD := 8192
const RIVER := 16384
const PEAK := 32768
const MAX_CELLS := 550000
var index: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/routes.json"))
var file := FileAccess.open("res://assets/world/routes.bin", FileAccess.READ)
var cache := {}
var last_cells := 0

static func cell(p: Vector2) -> Vector2i:
	return Vector2i(((p+Vector2(180,90))*20).floor())

static func center(c: Vector2i) -> Vector2:
	return (Vector2(c)+Vector2(0.5,0.5))/20-Vector2(180,90)

func sample(c: Vector2i) -> int:
	if c.y<0 or c.y>=3600:
		return 0
	var x := posmod(c.x,7200)
	var key := str(floori(c.y/120.0)*60+floori(x/120.0))
	if not index.tiles.has(key):
		return 0
	if not cache.has(key):
		var span: Array = index.tiles[key]
		file.seek(int(span[0]))
		var raw := file.get_buffer(int(span[1])).decompress(28800,FileAccess.COMPRESSION_DEFLATE)
		if raw.size()!=28800:
			push_error("Damaged routing tile")
			return 0
		if cache.size()>=64:
			cache.erase(cache.keys()[0])
		cache[key]=raw
	return cache[key].decode_u16(2*((c.y%120)*120+x%120))

static func cost(value: int) -> float:
	if value & PEAK and not value & ROAD:
		return INF
	if value & RIVER:
		return 1.1 if value & ROAD else 3.0
	return 0.8 if value & ROAD else 1.25

func allowed(value: int, owner: String, control: Dictionary) -> bool:
	var code := value & 8191
	if code==0 or not access(owner,index.owners[code]) or not is_finite(cost(value)):
		return false
	return access(owner,control.get(index.ids[code],{}).get("controller_country_id",index.owners[code]))

func plan(a: Vector2,b: Vector2,owner: String,control: Dictionary) -> Array:
	var start := cell(a)
	var end := cell(b)
	end.x = start.x+wrapi(end.x-start.x,-3600,3600)
	if not allowed(sample(start),owner,control) or not allowed(sample(end),owner,control):
		return []
	var bounds := Rect2i(start,Vector2i.ONE).expand(end)
	for margin in [10,60,180]:
		var area := bounds.grow(margin)
		if area.get_area()>MAX_CELLS:
			break
		var path := search(area,start,end,owner,control)
		if not path.is_empty():
			var result := []
			for c in path:
				var p := center(c)
				p.x = wrapf(p.x,-180,180)
				result.append([p.x,p.y,sample(c)])
			result.append([b.x,b.y,sample(end)])
			return result
	return []

func search(area: Rect2i,start: Vector2i,end: Vector2i,owner: String,control: Dictionary) -> Array[Vector2i]:
	last_cells = area.get_area()
	var grid := AStarGrid2D.new()
	grid.region = area
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.cell_size = Vector2(maxf(0.1,cos(deg_to_rad(center(area.get_center()).y))),1)
	grid.update()
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var c := Vector2i(x,y)
			var value := sample(c)
			if not allowed(value,owner,control):
				grid.set_point_solid(c)
			else:
				grid.set_point_weight_scale(c,cost(value)/0.8)
	return grid.get_id_path(start,end)
