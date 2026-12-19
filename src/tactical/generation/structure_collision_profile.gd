extends RefCounted
## Authored local-space collision geometry; never mutates a live lot.

const FACES := ["back", "front", "left", "right"]
const ROLES := ["wall", "floor", "ceiling", "door", "prop"]
const MAX_PER_FACE := 8
const MAX_BOXES := 96
const MIN_APERTURE := 0.05
const MIN_HEADER := 0.05
const MIN_WEB := 0.005
const MAX_EXTENT := 128.0
const DOOR_INSET := 0.001
const EPSILON := 0.00001


static func compile(
	size: Vector3, wall_thickness: float, openings: Array,
	floor_thickness := 0.24, ceiling_thickness := 0.0, extra_boxes: Array = []
) -> Dictionary:
	if not _positive(size) or not is_finite(wall_thickness) or maxf(size.x,maxf(size.y,size.z))>MAX_EXTENT:
		return {}
	if not is_finite(floor_thickness) or not is_finite(ceiling_thickness):
		return {}
	var half := size * 0.5
	var top := size.y - ceiling_thickness
	if wall_thickness <= 0.0 or wall_thickness >= minf(half.x, half.z):
		return {}
	if floor_thickness <= 0.0 or floor_thickness>MAX_EXTENT or ceiling_thickness < 0.0 or top <= 0.0:
		return {}
	if extra_boxes.size() > MAX_BOXES:
		return {}

	var cuts: Array[Dictionary] = []
	if not _read_openings(openings, half, top, wall_thickness, cuts):
		return {}
	var boxes: Array[Dictionary] = []
	boxes.append(_box("floor", "floor", Vector3(0, -floor_thickness * 0.5, 0),
		Vector3(size.x, floor_thickness, size.z)))
	if ceiling_thickness > 0.0:
		boxes.append(_box("ceiling", "ceiling", Vector3(0, top + ceiling_thickness * 0.5, 0),
			Vector3(size.x, ceiling_thickness, size.z)))

	for face: String in FACES:
		var row: Array[Dictionary] = []
		for cut: Dictionary in cuts:
			if cut.face == face:
				row.append(cut)
		if not _walls(boxes, face, half, top, wall_thickness, row):
			return {}

	for cut: Dictionary in cuts:
		if cut.kind != "door":
			continue
		var rect: Rect2 = cut.rect
		var inset := minf(DOOR_INSET, wall_thickness * 0.1)
		var door := _panel("door:" + String(cut.id), "door", cut.face, half,
			wall_thickness, rect.get_center(), rect.size - Vector2.ONE * (2.0 * inset))
		var dims: Vector3 = door["size"]
		if _along_x(cut.face):
			dims.z -= 2.0 * inset
		else:
			dims.x -= 2.0 * inset
		door["size"] = dims
		door["aperture_id"] = cut.id
		boxes.append(door)

	if boxes.size() + extra_boxes.size() > MAX_BOXES:
		return {}
	for raw: Variant in extra_boxes:
		if not raw is Dictionary or raw.get("role") != "prop":
			return {}
		var prop: Dictionary = raw
		boxes.append(prop.duplicate())
	if not _valid_boxes(boxes, size, cuts):
		return {}
	boxes.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.id < b.id)
	return {"boxes": boxes, "openings": cuts, "size": size}


static func _positive(v: Vector3) -> bool:
	return v.is_finite() and v.x > 0.0 and v.y > 0.0 and v.z > 0.0


static func _along_x(face: String) -> bool:
	return face == "front" or face == "back"


static func _read_openings(
	source: Array, half: Vector3, top: float, thickness: float, cuts: Array[Dictionary]
) -> bool:
	if source.size() > FACES.size() * MAX_PER_FACE:
		return false
	var ids: Dictionary = {}
	for raw: Variant in source:
		if not raw is Dictionary:
			return false
		var d: Dictionary = raw
		if d.size() != 4 or not d.get("id") is String or not d.get("rect") is Rect2:
			return false
		if not d.get("face") is String or not d.get("kind") is String:
			return false
		var id: String = d.id
		var face: String = d.face
		var kind: String = d.kind
		var r: Rect2 = d.rect
		if id.strip_edges().is_empty() or ids.has(id) or face not in FACES:
			return false
		if kind != "door" and kind != "window":
			return false
		if not r.is_finite() or not r.end.is_finite():
			return false
		if r.size.x < MIN_APERTURE or r.size.y < MIN_APERTURE:
			return false
		# Reserve corner returns so perpendicular walls cannot obstruct a cut.
		var limit := (half.x if _along_x(face) else half.z) - thickness
		if r.position.x < -limit or r.end.x > limit or r.end.y > top:
			return false
		if kind == "door" and (r.position.y != 0.0 or top - r.end.y < MIN_HEADER):
			return false
		if kind == "window" and r.position.y <= 0.0:
			return false
		var count := 0
		for other: Dictionary in cuts:
			if other.face == face:
				count += 1
				if count >= MAX_PER_FACE or r.grow(MIN_WEB).intersects(other.rect):
					return false
		ids[id] = true
		cuts.append({"id": id, "face": face, "kind": kind, "rect": r})
	cuts.sort_custom(_cut_before)
	return true


static func _cut_before(a: Dictionary, b: Dictionary) -> bool:
	if a.face != b.face:
		return a.face < b.face
	var ra: Rect2 = a.rect
	var rb: Rect2 = b.rect
	if ra.position.x != rb.position.x:
		return ra.position.x < rb.position.x
	return ra.position.y < rb.position.y


static func _walls(
	boxes: Array[Dictionary], face: String, half: Vector3,
	top: float, thickness: float, cuts: Array[Dictionary]
) -> bool:
	# Front and back own the corners. Side panels terminate at their inner edges.
	var span := half.x if _along_x(face) else half.z - thickness
	var horizontal: Array[Rect2] = []
	for cut: Dictionary in cuts:
		horizontal.append(cut.rect)
	var panels := _sweep_panels(-span, span, 0.0, top, horizontal)
	if cuts.size() > 1:
		# Vertically stacked openings can share uninterrupted full-height jambs.
		# Use the smaller exact partition; preserve old ordering on a tie.
		var transposed: Array[Rect2] = []
		for rect: Rect2 in horizontal:
			transposed.append(Rect2(rect.position.y, rect.position.x, rect.size.y, rect.size.x))
		transposed.sort_custom(func(a: Rect2, b: Rect2) -> bool:
			return a.position.x < b.position.x or (a.position.x == b.position.x and a.position.y < b.position.y))
		var columns := _sweep_panels(0.0, top, -span, span, transposed)
		if columns.size() < panels.size():
			panels.clear()
			for rect: Rect2 in columns:
				panels.append(Rect2(rect.position.y, rect.position.x, rect.size.y, rect.size.x))
	if boxes.size() + panels.size() > MAX_BOXES:
		return false
	for i in panels.size():
		var panel: Rect2 = panels[i]
		boxes.append(_panel("wall:%s:%02d" % [face, i], "wall",
			face, half, thickness, panel.get_center(), panel.size))
	return true


# Partition a face around, not across, each opening. The caller gives cuts
# in ascending interval order. Transposing changes partition only, not coverage.
static func _sweep_panels(
	begin: float, end: float, bottom: float, top: float, cuts: Array[Rect2]
) -> Array[Rect2]:
	var levels: Array[float] = [bottom, top]
	for rect: Rect2 in cuts:
		if not levels.has(rect.position.y):
			levels.append(rect.position.y)
		if not levels.has(rect.end.y):
			levels.append(rect.end.y)
	levels.sort()

	var panels: Array[Rect2] = []
	var active: Dictionary = {}
	for y: float in levels:
		var current: Dictionary = {}
		if y < top:
			var left := begin
			for rect: Rect2 in cuts:
				if y < rect.position.y or y >= rect.end.y:
					continue
				if left < rect.position.x:
					var gap := Vector2(left, rect.position.x)
					current[gap] = active.get(gap, y)
				left = rect.end.x
			if left < end:
				var tail := Vector2(left, end)
				current[tail] = active.get(tail, y)
		for interval: Vector2 in active:
			if not current.has(interval):
				var start: float = active[interval]
				panels.append(Rect2(interval.x, start, interval.y - interval.x, y - start))
		active = current
	return panels


static func _panel(
	id: String, role: String, face: String, half: Vector3,
	thickness: float, center: Vector2, dims: Vector2
) -> Dictionary:
	if _along_x(face):
		var z := (half.z - thickness * 0.5) * (1.0 if face == "front" else -1.0)
		return _box(id, role, Vector3(center.x, center.y, z), Vector3(dims.x, dims.y, thickness))
	var x := (half.x - thickness * 0.5) * (1.0 if face == "right" else -1.0)
	return _box(id, role, Vector3(x, center.y, center.x), Vector3(thickness, dims.y, dims.x))


static func _box(id: String, role: String, center: Vector3, dims: Vector3) -> Dictionary:
	return {"id": id, "role": role, "center": center, "size": dims}


static func _valid_boxes(boxes: Array, size: Vector3, cuts: Array[Dictionary]) -> bool:
	if boxes.is_empty() or boxes.size() > MAX_BOXES:
		return false
	var ids: Dictionary = {}
	var doors: Dictionary = {}
	for cut: Dictionary in cuts:
		ids[cut.id] = true
		if cut.kind == "door":
			doors[cut.id] = true
	var half := size * 0.5
	var floors := 0
	var ceilings := 0
	var walls := 0
	for raw: Variant in boxes:
		if not raw is Dictionary:
			return false
		var b: Dictionary = raw
		if not b.get("id") is String or not b.get("role") is String:
			return false
		if not b.get("center") is Vector3 or not b.get("size") is Vector3:
			return false
		var id: String = b.id
		var role: String = b.role
		var center: Vector3 = b.center
		var dims: Vector3 = b["size"]
		if id.strip_edges().is_empty() or ids.has(id) or role not in ROLES:
			return false
		if not center.is_finite() or not _positive(dims):
			return false
		if b.size() != (5 if role == "door" else 4):
			return false
		ids[id] = true
		var extent := dims * 0.5
		var tolerance := 0.0 if role == "prop" else EPSILON
		if absf(center.x) + extent.x > half.x + tolerance:
			return false
		if absf(center.z) + extent.z > half.z + tolerance:
			return false
		if role == "floor":
			floors += 1
			if absf(center.y + extent.y) > EPSILON:
				return false
		elif center.y - extent.y < -tolerance or center.y + extent.y > size.y + tolerance:
			return false
		if role == "wall":
			walls += 1
		elif role == "ceiling":
			ceilings += 1
			if absf(center.y + extent.y - size.y) > EPSILON:
				return false
		elif role == "door":
			if not b.get("aperture_id") is String or not doors.has(b.aperture_id):
				return false
			doors.erase(b.aperture_id)
	return floors == 1 and ceilings <= 1 and walls > 0 and doors.is_empty()


static func build(
	plan: Dictionary, layer := 1, mask := 1, include_doors := true
) -> StaticBody3D:
	if layer < 0 or layer > 0xFFFFFFFF or mask < 0 or mask > 0xFFFFFFFF:
		return null
	if not plan.get("size") is Vector3 or not plan.get("boxes") is Array:
		return null
	if not plan.get("openings") is Array:
		return null
	var size: Vector3 = plan["size"]
	var boxes: Array = plan.boxes
	var cuts: Array[Dictionary] = []
	if not _positive(size) or not _read_openings(plan.openings, size * 0.5, size.y, 0.0, cuts):
		return null
	if not _valid_boxes(boxes, size, cuts):
		return null

	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = mask
	for b: Dictionary in boxes:
		if b.role == "door" and not include_doors:
			continue
		var shape := BoxShape3D.new()
		shape.size = b["size"]
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position = b.center
		collider.set_meta("id", b.id)
		collider.set_meta("role", b.role)
		if b.role == "door":
			collider.set_meta("aperture_id", b.aperture_id)
		body.add_child(collider)
	return body
