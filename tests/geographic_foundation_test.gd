extends SceneTree


func _init() -> void:
	var failures: Array[String] = []

	_test_geographic_data(failures)
	_test_geometry(failures)
	_test_projection(failures)
	_test_selection(failures)
	_test_diagnostic(failures)

	if failures.is_empty():
		print("Geographic foundation tests passed.")
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


func _test_geographic_data(failures: Array[String]) -> void:
	var world_data: WorldData = WorldData.new()
	if not world_data.load_definitions("res://data"):
		failures.append("Geographic definitions did not load.")
		return

	var source: Dictionary = world_data.get_geographic_region_definitions()[
		"source"
	]
	if source["license"] != "Public Domain":
		failures.append("Geographic source license was not documented.")
	if source["resolution"] != "1:110m":
		failures.append("Geographic source resolution was incorrect.")

	var regions: Dictionary = world_data.get_geographic_region_definitions()[
		"regions"
	]
	if regions.keys().size() != 3:
		failures.append("Expected three geographic regions.")
	if not regions.has("region_usa"):
		failures.append("USA region identifier was not stable.")
	if not regions.has("region_gbr"):
		failures.append("GBR region identifier was not stable.")
	if not regions.has("region_fra"):
		failures.append("FRA region identifier was not stable.")

	var countries: Dictionary = world_data.get_country_definitions()["countries"]
	for country_id in countries.keys():
		var country: Dictionary = countries[country_id]
		var region_refs: Array = country["geographic_region_refs"]
		if region_refs.size() != 1:
			failures.append("Country did not reference exactly one region.")
		elif not regions.has(region_refs[0]):
			failures.append("Country referenced an unknown region.")
		elif regions[region_refs[0]]["country_id"] != country_id:
			failures.append("Country-to-region relationship was inconsistent.")
		elif (
			country["controlled_territory_refs"].size()
			!= regions[region_refs[0]]["territory_refs"].size()
		):
			failures.append("Country and region territory references differed.")


func _test_geometry(failures: Array[String]) -> void:
	var polygon: Dictionary = {
		"type": "Polygon",
		"coordinates": [
			[
				[0, 0],
				[10, 0],
				[10, 10],
				[0, 10],
				[0, 0],
			],
		],
	}
	var parsed_polygon: Dictionary = GeographicGeometry.parse_geometry(polygon)
	if parsed_polygon.is_empty():
		failures.append("Polygon geometry did not parse.")
	elif not GeographicGeometry.is_point_in_geometry(
		Vector2(5, 5),
		parsed_polygon
	):
		failures.append("Polygon point-in-geometry check failed.")

	var multipolygon: Dictionary = {
		"type": "MultiPolygon",
		"coordinates": [
			[
				[
					[0, 0],
					[2, 0],
					[2, 2],
					[0, 2],
					[0, 0],
				],
			],
			[
				[
					[10, 10],
					[12, 10],
					[12, 12],
					[10, 12],
					[10, 10],
				],
			],
		],
	}
	var parsed_multipolygon: Dictionary = GeographicGeometry.parse_geometry(
		multipolygon
	)
	if parsed_multipolygon.is_empty():
		failures.append("Multipolygon geometry did not parse.")
	elif not GeographicGeometry.is_point_in_geometry(
		Vector2(11, 11),
		parsed_multipolygon
	):
		failures.append("Multipolygon point-in-geometry check failed.")

	var polygon_with_hole: Dictionary = {
		"type": "Polygon",
		"coordinates": [
			[
				[0, 0],
				[10, 0],
				[10, 10],
				[0, 10],
				[0, 0],
			],
			[
				[3, 3],
				[7, 3],
				[7, 7],
				[3, 7],
				[3, 3],
			],
		],
	}
	var parsed_hole: Dictionary = GeographicGeometry.parse_geometry(
		polygon_with_hole
	)
	if GeographicGeometry.is_point_in_geometry(Vector2(5, 5), parsed_hole):
		failures.append("Polygon hole was incorrectly filled.")
	if not GeographicGeometry.is_point_in_geometry(Vector2(1, 1), parsed_hole):
		failures.append("Polygon exterior was incorrectly excluded.")

	var invalid_geometry: Dictionary = {
		"type": "Polygon",
		"coordinates": [
			[
				[0, 0],
				[10, 0],
				[10, 10],
				[0, 10],
			],
		],
	}
	if GeographicGeometry.is_valid_geometry(invalid_geometry):
		failures.append("Open polygon ring was accepted.")

	var invalid_coordinate: Dictionary = {
		"type": "Polygon",
		"coordinates": [
			[
				[181, 0],
				[10, 0],
				[10, 10],
				[181, 0],
			],
		],
	}
	if GeographicGeometry.is_valid_geometry(invalid_coordinate):
		failures.append("Invalid longitude was accepted.")

	var duplicate_point_geometry: Dictionary = {
		"type": "Polygon",
		"coordinates": [
			[
				[0, 0],
				[10, 0],
				[10, 0],
				[10, 10],
				[0, 10],
				[0, 0],
			],
		],
	}
	var parsed_duplicate: Dictionary = GeographicGeometry.parse_geometry(
		duplicate_point_geometry
	)
	if parsed_duplicate.is_empty():
		failures.append("Duplicate boundary point was rejected.")
	elif parsed_duplicate["polygons"][0]["exterior"].size() != 5:
		failures.append("Duplicate boundary point was not normalized.")


func _test_projection(failures: Array[String]) -> void:
	var projected: Vector2 = GeographicProjection.project(10.0, 20.0)
	if projected != Vector2(10.0, 20.0):
		failures.append("Geographic projection failed.")
	var inverse: Vector2 = GeographicProjection.unproject(projected)
	if inverse != Vector2(10.0, 20.0):
		failures.append("Inverse geographic projection failed.")
	if GeographicProjection.normalize_longitude(181.0) != -179.0:
		failures.append("Positive longitude wrapping failed.")
	if GeographicProjection.normalize_longitude(-181.0) != 179.0:
		failures.append("Negative longitude wrapping failed.")
	if not GeographicProjection.is_valid_coordinate(180.0, 90.0):
		failures.append("Valid boundary coordinate was rejected.")
	if GeographicProjection.is_valid_coordinate(181.0, 0.0):
		failures.append("Invalid longitude was accepted.")
	if GeographicProjection.project(181.0, 0.0) != Vector2.INF:
		failures.append("Invalid projection did not return an invalid point.")


func _test_selection(failures: Array[String]) -> void:
	var camera_position: Vector2 = Vector2(5, 10)
	var viewport_size: Vector2 = Vector2(100, 100)
	var map_position: Vector2 = Vector2(10, 20)
	var screen_position: Vector2 = StrategicMapView.map_to_screen(
		map_position,
		camera_position,
		2.0,
		viewport_size
	)
	if screen_position != Vector2(60, 70):
		failures.append("Map-to-screen transform failed.")
	var inverse_screen: Vector2 = StrategicMapView.screen_to_map(
		screen_position,
		camera_position,
		2.0,
		viewport_size
	)
	if inverse_screen != map_position:
		failures.append("Screen-to-map transform failed.")

	var parsed_regions: Dictionary = {
		"region_a": GeographicGeometry.parse_geometry({
			"type": "Polygon",
			"coordinates": [
				[
					[0, 0],
					[10, 0],
					[10, 10],
					[0, 10],
					[0, 0],
			],
			],
		}),
	}
	var selected_region: String = GeographicGeometry.find_region_at_point(
		Vector2(5, 5),
		parsed_regions
	)
	if selected_region != "region_a":
		failures.append("Geographic region selection calculation failed.")


func _test_diagnostic(failures: Array[String]) -> void:
	var start_time: int = Time.get_ticks_usec()
	var world_data: WorldData = WorldData.new()
	if not world_data.load_definitions("res://data"):
		failures.append("Diagnostic could not load geographic definitions.")
		return
	var load_time_usec: int = Time.get_ticks_usec() - start_time

	start_time = Time.get_ticks_usec()
	var regions: Dictionary = world_data.get_geographic_region_definitions()[
		"regions"
	]
	for region_id in regions.keys():
		var parsed: Dictionary = GeographicGeometry.parse_geometry(
			regions[region_id]["geometry"]
		)
		if parsed.is_empty():
			failures.append("Diagnostic could not prepare region geometry.")
	var preparation_time_usec: int = Time.get_ticks_usec() - start_time

	print(
		"Geographic load time: %d us; map preparation time: %d us" % [
			load_time_usec,
			preparation_time_usec,
		]
	)
