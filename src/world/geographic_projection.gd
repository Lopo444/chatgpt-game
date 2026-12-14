class_name GeographicProjection
extends RefCounted

const MIN_LONGITUDE: float = -180.0
const MAX_LONGITUDE: float = 180.0
const MIN_LATITUDE: float = -90.0
const MAX_LATITUDE: float = 90.0


static func is_valid_coordinate(longitude: float, latitude: float) -> bool:
	return (
		is_finite(longitude)
		and is_finite(latitude)
		and longitude >= MIN_LONGITUDE
		and longitude <= MAX_LONGITUDE
		and latitude >= MIN_LATITUDE
		and latitude <= MAX_LATITUDE
	)


static func normalize_longitude(longitude: float) -> float:
	if longitude == MIN_LONGITUDE or longitude == MAX_LONGITUDE:
		return longitude
	if longitude < MIN_LONGITUDE or longitude > MAX_LONGITUDE:
		return wrapf(longitude, MIN_LONGITUDE, MAX_LONGITUDE)
	return longitude


static func project(longitude: float, latitude: float) -> Vector2:
	if not is_valid_coordinate(longitude, latitude):
		push_error("Invalid geographic coordinate.")
		return Vector2.INF
	return Vector2(normalize_longitude(longitude), latitude)


static func unproject(map_position: Vector2) -> Vector2:
	if not is_valid_coordinate(map_position.x, map_position.y):
		push_error("Invalid projected map coordinate.")
		return Vector2.INF
	return Vector2(normalize_longitude(map_position.x), map_position.y)
