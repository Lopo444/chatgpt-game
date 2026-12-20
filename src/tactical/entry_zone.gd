extends RefCounted
## Allocate a whole formation before spending a wave or appending roster IDs.
const FOOT := 4.
const ARMOR := 16.
const MIXED := 8.

static func separated(point: Vector3, other: Vector3, kind: String, peer: String, minimum: float) -> bool:
	var gap := MIXED if kind!=peer else (ARMOR if kind=="vehicle" else FOOT)
	return Vector2(point.x-other.x,point.z-other.z).length_squared()>=pow(maxf(minimum,gap),2)

static func clear(field, point: Vector3, kind: String) -> bool:
	var vehicle := kind=="vehicle"
	var radius := 4.6 if vehicle else .8
	if maxf(absf(point.x),absf(point.z))+radius>field.battlefield_half:
		return false
	for obstacle in field.neighborhood.local_obstacles(point):
		if not obstacle.get("destroyed",false):
			var d: Vector3 = point-obstacle.position
			if d.x*d.x+d.z*d.z<pow(radius+obstacle.radius,2):
				return false
	var key: Vector2i = field.neighborhood.key(point)
	var trees: Dictionary = field.battlefield_generator.trunks
	for x in range(key.x-1,key.x+2):
		for z in range(key.y-1,key.y+2):
			for tree in trees.get(Vector2i(x,z),[]):
				if Vector2(point.x-tree.x,point.z-tree.z).length_squared()<pow(radius+.45,2):
					return false
	var height: float = field.terrain_height_at(point)
	for axis in [Vector3.RIGHT,Vector3.LEFT,Vector3.FORWARD,Vector3.BACK]:
		var edge: Vector3 = point+axis*radius
		if absf(field.terrain_height_at(edge)-height)>radius*(.4 if vehicle else .65) or field.terrain_movement_multiplier(edge,kind)<=0:
			return false
	return field.terrain_movement_multiplier(point,kind)>0

static func positions(field, counters: Array, lane: int, team := 0, initial := false, native_clearance := false) -> Array:
	if lane not in [-1,0,1] or field.units.size()+counters.size()>field.unit_limit:
		return []
	var nav = field.navigation
	var base: Vector3 = field.blue_spawn if team==0 else field.red_spawn
	var sign_z := 1 if team==0 else -1
	var slots := []
	var probes: Dictionary = {}
	if native_clearance:
		for kind in ["infantry","vehicle"]:
			var capsule := CapsuleShape3D.new()
			capsule.radius = .55 if kind=="infantry" else 1.4
			capsule.height = 2.2 if kind=="infantry" else 2.8
			var query := PhysicsShapeQueryParameters3D.new()
			query.shape = capsule
			query.collision_mask = 1
			query.margin = .025
			probes[kind] = query
	var large: bool = field.battlefield_half>=1000
	var inside: float = field.battlefield_half-250. if large else field.battlefield_half*.38
	var outside: float = field.battlefield_half-(24. if large else 4.)
	var sector: bool = not initial and not field.campaign.is_empty()
	var width := 4 if sector else mini(32,floori((field.battlefield_half-2.)/nav.cell_size))
	var counts := {"infantry":0,"vehicle":0}
	for c in counters:
		counts[c.kind] += 1
	var indices := {"infantry":0,"vehicle":0}
	for counter in counters:
		var kind: String = counter.kind
		var grid: AStarGrid2D = nav.grids[kind]
		var anchor: Vector2i = nav.nearest_open(grid,nav.to_cell(base))
		if anchor.x<0:
			return []
		var index: int = indices[kind]
		indices[kind] += 1
		var vehicle := kind=="vehicle"
		var stride := maxi(1,ceili((ARMOR if vehicle else (7. if sector else FOOT))/nav.cell_size))
		var frontage := 8 if vehicle else (18 if large and initial and counts[kind]>36 else 6)
		var columns := mini(counts[kind],mini(frontage,1+2*width/stride))
		var row := index/columns
		var col := index%columns
		var desired_x := roundi((col-(columns-1)*.5)*stride)+(row%2 if not vehicle else 0)
		var depth := row*(stride+1)+(-1 if vehicle and not sector else 2)
		if large and initial and counters.size()>24:
			depth += 12 # Reserve the rear lanes for arriving formations.
		var center := Vector2i(clampi(desired_x,-width,width),depth)
		var placed := false
		# Widen around each staggered line slot, retaining the chosen sector.
		for radius in range(0,12 if sector else 36):
			for y in range(maxi(-2,center.y-radius),mini(32,center.y+radius)+1):
				for x in range(maxi(-width,center.x-radius),mini(width,center.x+radius)+1):
					if maxi(absi(x-center.x),absi(y-center.y))!=radius or (sector and (y<0 or (large and y>=10))):
						continue
					var cell := anchor+Vector2i(lane*9+x,-sign_z*y)
					if not grid.region.has_point(cell) or grid.is_point_solid(cell):
						continue
					var point: Vector3 = nav.to_world(cell)
					if point.z*sign_z<inside or ((sector or large) and maxf(absf(point.x),absf(point.z))>outside):
						continue
					var available := true
					for u in field.units:
						if u.deployed() and not separated(point,u.position,kind,u.kind,(90. if large else 28.) if u.team!=team else (7. if sector else 0.)):
							available = false
							break
					if not available:
						continue
					for j in slots.size():
						if not separated(point,slots[j],kind,counters[j].kind,7. if sector else 0.):
							available = false
							break
					if available and clear(field,point,kind) and (not native_clearance or _native_clear(field,point,kind,probes[kind])) and not grid.get_id_path(anchor,cell).is_empty():
						slots.append(point)
						placed = true
						break
				if placed:
					break
			if placed:
				break
		if not placed:
			return []
	return slots

static func _native_clear(field, point: Vector3, kind: String, probe: PhysicsShapeQueryParameters3D) -> bool:
	point.y = field.terrain_height_at(point)+(1.2 if kind=="infantry" else 1.5)
	probe.transform = Transform3D(Basis.IDENTITY,point)
	return field.get_world_3d().direct_space_state.intersect_shape(probe,1).is_empty()