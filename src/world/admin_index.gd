extends RefCounted
## Local vector point queries. No dependency on visible tiles or zoom.
var regions: Dictionary
var cells: Dictionary
var cache := {}
var file: FileAccess

func _init() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/admin.json"))
	regions = data.regions
	cells = data.cells
	file = FileAccess.open("res://assets/world/admin.bin", FileAccess.READ)

func rings(span: Array) -> Array:
	var offset := int(span[1])
	if cache.has(offset):
		return cache[offset]
	var result := []
	file.seek(offset)
	var end := offset + int(span[2])
	while file.get_position() < end:
		var count := file.get_32()
		if count < 3 or file.get_position()+count*8 > end:
			push_error("Bad subdivision span")
			return []
		var points := PackedVector2Array()
		points.resize(count)
		var raw := file.get_buffer(count*8)
		for i in count:
			points[i] = Vector2(raw.decode_float(i*8), raw.decode_float(i*8+4))
		result.append(points)
	if cache.size() >= 96:
		cache.erase(cache.keys()[0])
	cache[offset] = result
	return result

func lookup(point: Vector2) -> Dictionary:
	if not GeographicProjection.is_valid_coordinate(point.x,point.y):
		return {}
	var key := "%d,%d" % [floori(point.x/2),floori(point.y/2)]
	for span in cells.get(key, []):
		var polygon := rings(span)
		if polygon.is_empty() or not Geometry2D.is_point_in_polygon(point, polygon[0]):
			continue
		var hole := false
		for i in range(1, polygon.size()):
			if Geometry2D.is_point_in_polygon(point, polygon[i]):
				hole = true
				break
		if not hole:
			var record: Array = regions[span[0]]
			return {"territory_id":span[0], "name":record[0], "adm0":record[1],
				"region_id":"region_"+str(record[1]), "longitude":point.x, "latitude":point.y}
	return {}

# Region outlines for close zooms. Each polygon is decoded once per visible set.
func visible(bounds: Rect2) -> Array:
	var result := []
	var seen := {}
	for x in range(floori(bounds.position.x/2),floori(bounds.end.x/2)+1):
		var wrapped := wrapi(x,-90,90)
		for y in range(floori(bounds.position.y/2),floori(bounds.end.y/2)+1):
			var key := "%d,%d" % [wrapped,y]
			for span in cells.get(key,[]):
				if seen.has(span[1]):
					continue
				seen[span[1]] = true
				result.append([span[0],rings(span),2*(x-wrapped)])
	return result
