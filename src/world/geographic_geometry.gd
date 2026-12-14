class_name GeographicGeometry
extends RefCounted


static func parse_geometry(geometry: Dictionary) -> Dictionary:
	if geometry.is_empty():
		return {}
	var geometry_type: Variant = geometry.get("type")
	var coordinates: Variant = geometry.get("coordinates")
	if geometry_type == "Polygon":
		var polygon: Dictionary = _parse_polygon(coordinates)
		if polygon.is_empty():
			return {}
		return {"polygons": [polygon]}
	if geometry_type == "MultiPolygon":
		if coordinates is not Array:
			return {}
		var polygons: Array = []
		for polygon_coordinates in coordinates:
			var parsed_polygon: Dictionary = _parse_polygon(polygon_coordinates)
			if parsed_polygon.is_empty():
				return {}
			polygons.append(parsed_polygon)
		if polygons.is_empty():
			return {}
		return {"polygons": polygons}
	return {}


static func is_valid_geometry(geometry: Dictionary) -> bool:
	return not parse_geometry(geometry).is_empty()


static func is_point_in_geometry(
	point: Vector2,
	parsed_geometry: Dictionary
) -> bool:
	var polygons: Variant = parsed_geometry.get("polygons")
	if polygons is not Array:
		return false
	for polygon in polygons:
		if not polygon is Dictionary:
			continue
		var exterior: Variant = polygon.get("exterior")
		if exterior is not PackedVector2Array:
			continue
		if not Geometry2D.is_point_in_polygon(point, exterior):
			continue

		var inside_hole: bool = false
		var holes: Variant = polygon.get("holes")
		if holes is Array:
			for hole in holes:
				if hole is PackedVector2Array and Geometry2D.is_point_in_polygon(
					point,
					hole
				):
					inside_hole = true
					break
		if not inside_hole:
			return true
	return false


static func find_region_at_point(
	point: Vector2,
	parsed_regions: Dictionary
) -> String:
	for region_id in parsed_regions.keys():
		if is_point_in_geometry(point, parsed_regions[region_id]):
			return String(region_id)
	return ""


static func has_shared_boundary(
	first_geometry: Dictionary,
	second_geometry: Dictionary
) -> bool:
	var first_parsed: Dictionary = parse_geometry(first_geometry)
	var second_parsed: Dictionary = parse_geometry(second_geometry)
	if first_parsed.is_empty() or second_parsed.is_empty():
		return false

	for first_polygon in first_parsed["polygons"]:
		var first_exterior: PackedVector2Array = first_polygon["exterior"]
		for second_polygon in second_parsed["polygons"]:
			var second_exterior: PackedVector2Array = second_polygon["exterior"]
			if _rings_share_segment(first_exterior, second_exterior):
				return true
	return false


static func _parse_polygon(coordinates: Variant) -> Dictionary:
	if coordinates is not Array or coordinates.is_empty():
		return {}
	var exterior: PackedVector2Array = _parse_ring(coordinates[0])
	if exterior.is_empty():
		return {}
	var holes: Array = []
	for index in range(1, coordinates.size()):
		var hole: PackedVector2Array = _parse_ring(coordinates[index])
		if hole.is_empty():
			return {}
		holes.append(hole)
	return {
		"exterior": exterior,
		"holes": holes,
	}


static func _parse_ring(coordinates: Variant) -> PackedVector2Array:
	if coordinates is not Array or coordinates.size() < 4:
		return PackedVector2Array()
	var ring: PackedVector2Array = PackedVector2Array()
	for coordinate in coordinates:
		if coordinate is not Array or coordinate.size() < 2:
			return PackedVector2Array()
		var longitude: Variant = coordinate[0]
		var latitude: Variant = coordinate[1]
		if longitude is not float and longitude is not int:
			return PackedVector2Array()
		if latitude is not float and latitude is not int:
			return PackedVector2Array()
		var projected: Vector2 = GeographicProjection.project(
			float(longitude),
			float(latitude)
		)
		if projected == Vector2.INF:
			return PackedVector2Array()
		if ring.is_empty() or ring[-1] != projected:
			ring.append(projected)
	if ring[0] != ring[-1]:
		return PackedVector2Array()
	return ring


static func _rings_share_segment(
	first_ring: PackedVector2Array,
	second_ring: PackedVector2Array
) -> bool:
	for first_index in range(first_ring.size() - 1):
		var first_start: Vector2 = first_ring[first_index]
		var first_end: Vector2 = first_ring[first_index + 1]
		for second_index in range(second_ring.size() - 1):
			var second_start: Vector2 = second_ring[second_index]
			var second_end: Vector2 = second_ring[second_index + 1]
			if (
				first_start == second_start
				and first_end == second_end
			) or (
				first_start == second_end
				and first_end == second_start
			):
				return true
	return false
