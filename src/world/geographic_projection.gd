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

# WGS84 lon/lat inputs. Spherical great-circle distance, independent of map zoom.
static func distance_km(a: Vector2, b: Vector2) -> float:
	if not is_valid_coordinate(a.x, a.y) or not is_valid_coordinate(b.x, b.y):
		return INF
	var lat1 := deg_to_rad(a.y)
	var lat2 := deg_to_rad(b.y)
	var dl := deg_to_rad(normalize_longitude(b.x-a.x))
	var h := pow(sin((lat2-lat1)*0.5), 2) + cos(lat1)*cos(lat2)*pow(sin(dl*0.5), 2)
	return 12742.0176 * asin(sqrt(clampf(h, 0.0, 1.0)))
