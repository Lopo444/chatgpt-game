extends RefCounted
## Reuse bucket arrays and query scratch space. Results are valid only for the current tick.
const CELL := 10.0
var cells := {}
# Wide queries can otherwise hammer hundreds of empty 10 m cells.
const WIDE_AREA := 64
var use_sparse_lookup := true
var _active: Array[Vector2i] = []
var _ordered := false
var nearby := []
var threats := []
const SENSOR_CACHE_LIMIT := 128

func key(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x/CELL),floori(p.z/CELL))

func rebuild(units: Array) -> void:
	if use_sparse_lookup:
		for id in _active:
			cells[id].clear()
	else:
		for bucket in cells.values():
			bucket.clear()
	_active.clear()
	_ordered = false
	for u in units:
		if u.deployed():
			var id := key(u.position)
			var bucket: Array = cells.get(id, [])
			if bucket.is_empty():
				cells[id] = bucket
				_active.append(id)
			bucket.append(u)

func neighbors(p: Vector3) -> Array:
	var id := key(p)
	nearby.clear()
	for x in range(id.x-1,id.x+2):
		for y in range(id.y-1,id.y+2):
			var bucket = cells.get(Vector2i(x,y))
			if bucket:
				nearby.append_array(bucket)
	return nearby

var bridges := {}
var obstacles_by_cell := {}
var sight_lines := {}

# A one-tick margin covers motion across cell edges. Callers check exact range.
func candidates(p: Vector3, radius: float, output: Array) -> Array:
	var r := Vector3.ONE*(radius+1.0)
	var a := key(p-r)
	var b := key(p+r)
	return _candidate_cells(a,b,output)

# Valid only during one sensor pass. Cache ordered members, never sight or positions.
func sensor_candidates(p: Vector3, side: int, pass_cache: Dictionary) -> Array:
	var r := Vector3.ONE*66.0
	var a := key(p-r)
	var b := key(p+r)
	var rect := Vector4i(a.x,a.y,b.x,b.y)
	if pass_cache.has(rect):
		return pass_cache[rect]
	var matches := []
	for unit in _candidate_cells(a,b,[]):
		if unit.team==side:
			matches.append(unit)
	if pass_cache.size()<SENSOR_CACHE_LIMIT:
		pass_cache[rect] = matches
	return matches

func _candidate_cells(a: Vector2i,b: Vector2i,output: Array) -> Array:
	output.clear()
	if use_sparse_lookup and a.x<=b.x and a.y<=b.y and (b.x-a.x+1)*(b.y-a.y+1)>=WIDE_AREA:
		# Sort the occupied snapshot once, on demand. Vector2i order
		# is x first, y (world z) second, exactly like the dense scan.
		if not _ordered:
			_active.sort()
			_ordered = true
		var first := _active.bsearch(Vector2i(a.x, a.y))
		for i in range(first,_active.size()):
			var id := _active[i]
			if id.x>b.x:
				break
			if id.y>=a.y and id.y<=b.y:
				output.append_array(cells[id])
		return output
	for x in range(a.x,b.x+1):
		for z in range(a.y,b.y+1):
			var bucket = cells.get(Vector2i(x,z))
			if bucket:
				output.append_array(bucket)
	return output

func index_obstacles(obstacles: Array, decks: Array = []) -> void:
	bridges.clear()
	# Decks have collision bodies, but should never obstruct visibility or steering.
	for deck in decks:
		var extent: Vector3 = Vector3.ONE*(deck.size.length()*0.5+2.0)
		var start := key(deck.position-extent)
		var end := key(deck.position+extent)
		for x in range(start.x,end.x+1):
			for z in range(start.y,end.y+1):
				bridges[Vector2i(x,z)] = true
	obstacles_by_cell.clear()
	sight_lines.clear()
	for item in obstacles:
		index_one(item)

func index_one(item: Dictionary) -> void:
	sight_lines.clear()
	var padding: Vector3 = Vector3.ONE*(item.radius+5)
	var first := key(item.position-padding)
	var last := key(item.position+padding)
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var id := Vector2i(x,y)
			if not obstacles_by_cell.has(id):
				obstacles_by_cell[id] = []
			obstacles_by_cell[id].append(item)

func local_obstacles(p: Vector3) -> Array:
	return obstacles_by_cell.get(key(p),[])

func between(a: Vector3, b: Vector3) -> Array:
	var start := key(a)
	var end := key(b)
	var pair := Vector4i(start.x,start.y,end.x,end.y)
	if sight_lines.has(pair):
		return sight_lines[pair]
	var subset := []
	for x in range(mini(start.x,end.x),maxi(start.x,end.x)+1):
		for y in range(mini(start.y,end.y),maxi(start.y,end.y)+1):
			var bucket = obstacles_by_cell.get(Vector2i(x,y))
			if bucket:
				for item in bucket:
					if not subset.has(item):
						subset.append(item)
	if sight_lines.size()>=4096:
		sight_lines.clear()
	sight_lines[pair] = subset
	return subset
