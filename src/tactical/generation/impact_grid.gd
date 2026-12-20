extends RefCounted
## Sparse refinement of the generator's original NW-SE grid. The two triangles
## of each base cell are replaced, never overlaid. Mesh and physics share faces.
const TILE := 12
# Radius, excavation, rim, edge noise. Game tuning, in field units.
const PROFILES := {
	"soil":[2.55,1.13,.34,.105], "mud":[2.35,1.26,.22,.13],
	"sand":[3.06,.85,.23,.085], "asphalt":[2.05,.69,.22,.16],
	"concrete":[1.55,.35,.12,.18], "rock":[1.26,.21,.085,.19]
}
# Encode actual exposed colour rather than interpolating material IDs across seams.
const TONES := {"soil":Color(.32,.235,.155),"mud":Color(.17,.12,.084),
	"sand":Color(.58,.44,.27),"asphalt":Color(.19,.185,.18),
	"concrete":Color(.34,.32,.29),"rock":Color(.28,.259,.225)}
var body_node: StaticBody3D
var terrain
var parts := {}
var samples := {}
var sources := {}
var n: int
var stride: int
var pitch: float
var divisions: int
var half: float
var original: Array
var _initial_topologies := {}
var startup_mesh_usec := 0
var elapsed_us := 0
var worst_us := 0
var revision := 0

func build(t, body: StaticBody3D, visual: MeshInstance3D, arrays: Array) -> void:
	body_node = body
	terrain = t
	original = arrays
	n = t.surface_resolution
	half = t.half_extent
	pitch = 2.*half/n
	divisions = clampi(ceili(pitch/.24),8,96)
	stride = divisions+1
	var started := Time.get_ticks_usec()
	var pristine := samples.is_empty()
	_initial_topologies.clear()
	for z in range(0,n,TILE):
		for x in range(0,n,TILE):
			var at := Vector2i(x,z)
			var instance := visual if at==Vector2i.ZERO else MeshInstance3D.new()
			if instance!=visual:
				instance.material_override = visual.material_override
				body.add_child(instance)
			var collider := CollisionShape3D.new()
			if at==Vector2i.ZERO:
				collider.name = "TerrainCollision"
			body.add_child(collider)
			parts[at] = [instance,collider]
			rebuild(at,pristine)
	_initial_topologies.clear()
	startup_mesh_usec = Time.get_ticks_usec()-started

func cell(p: Vector3) -> Vector2i:
	# Match V2 triangle selection exactly, including floating-point ties at
	# cell edges. Preserve the historical rounding for old impact records.
	if terrain.region:
		return Vector2i(((Vector2(p.x,p.z)/half+Vector2.ONE)*(.5*n)).clampf(0.,float(n))).mini(n-1)
	return Vector2i(((Vector2(p.x,p.z)+Vector2.ONE*half)/pitch).floor()).clampi(0,n-1)

func elevation(p: Vector3, key: Vector2i) -> float:
	var points: PackedVector3Array = samples[key][0]
	var g := (((Vector2(p.x,p.z)+Vector2.ONE*half)/pitch-Vector2(key))*divisions).clampf(0,divisions)
	var corner := Vector2i(g).mini(divisions-1)
	var f := g-Vector2(corner)
	var i := corner.y*stride+corner.x
	if f.x+f.y<=1.:
		return points[i].y*(1.-f.x-f.y)+points[i+1].y*f.x+points[i+stride].y*f.y
	return points[i+stride+1].y*(f.x+f.y-1.)+points[i+1].y*(1.-f.y)+points[i+stride].y*(1.-f.x)

func apply(rows: Array) -> void:
	var start := Time.get_ticks_usec()
	var dirty := {}
	var tiles := {}
	for row in rows:
		var center := Vector3(row.p[0],0,row.p[2])
		var reach: Vector3 = Vector3.ONE*float(PROFILES[row.material][0])*row.scale*1.76
		var lo := cell(center-reach)
		var hi := cell(center+reach)
		for y in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key := Vector2i(x,y)
				if not sources.has(key):
					sources[key] = []
				sources[key].append(row)
				dirty[key] = true
				tiles[(key/TILE)*TILE] = true
	for key in dirty:
		refine(key)
	for key in tiles:
		rebuild(key)
	revision += 1
	var cost := Time.get_ticks_usec()-start
	elapsed_us += cost
	worst_us = maxi(worst_us,cost)

# Coarse march outside damaged cells. Inside them step at half the refined
# spacing and bisect the first crossing, even for a grazing shot across a rim.
func crossing(a: Vector3,b: Vector3) -> Vector3:
	var span := a.distance_to(b)
	var step := minf(pitch*.45,2.)
	var along := 0.
	var previous := a
	while along<span:
		var fine := samples.has(cell(previous))
		var next := minf(span,along+step)
		var p := a.lerp(b,next/span)
		if fine or samples.has(cell(p)):
			next = minf(span,along+pitch/(2.*divisions))
			p = a.lerp(b,next/span)
		if p.y<=terrain.elevation_at(p)+.001:
			for i in 6:
				var mid := previous.lerp(p,.5)
				if mid.y<terrain.elevation_at(mid):
					p = mid
				else:
					previous = mid
			return p
		previous = p
		along = next
	return Vector3.INF

func blocked(a: Vector3,b: Vector3) -> bool:
	if samples.is_empty():
		return false
	return crossing(a,b).is_finite()

func grade(p: Vector3,forward: Vector3, width: float) -> float:
	var dir := Vector3(forward.x,0,forward.z).normalized()
	var side := dir.cross(Vector3.UP)*width
	var worst := 0.
	for track in [p-side,p,p+side]:
		var h: float = terrain.elevation_at(track)
		var front: float = terrain.elevation_at(track+dir*1.2)
		var back: float = terrain.elevation_at(track-dir*1.2)
		worst = maxf(worst,maxf(absf(front-h),absf(h-back))/1.2)
		worst = maxf(worst,absf(front+back-2.*h)*.39)
	return worst

func refine(key: Vector2i) -> void:
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var normals := PackedVector3Array()
	var count := stride*stride
	points.resize(count)
	colors.resize(count)
	colors.fill(Color.BLACK)
	normals.resize(count)
	var step := pitch/divisions
	for j in stride:
		for i in stride:
			var pos := Vector2(key*divisions+Vector2i(i,j))*step-Vector2.ONE*half
			var point := Vector3(pos.x,0,pos.y)
			point.y = terrain.base_surface(point)
			points[j*stride+i] = point
	for row in sources[key]:
		var profile: Array = PROFILES[row.material]
		var center := Vector2(row.p[0],row.p[2])
		var angle: float = row.angle
		var axis := Vector2.from_angle(angle)
		var r: float = profile[0]*row.scale
		var phase: float = row.phase
		var tone: Color = TONES[row.material]
		var local := (center+Vector2.ONE*half-Vector2(key)*pitch)/step
		var ext := Vector2.ONE*(r*1.76/step+1.)
		var lo := Vector2i((local-ext).floor()).clampi(0,divisions)
		var hi := Vector2i((local+ext).ceil()).clampi(0,divisions)
		for j in range(lo.y,hi.y+1):
			for i in range(lo.x,hi.x+1):
				var k := j*stride+i
				var p := points[k]
				var v := Vector2(p.x,p.z)-center
				var q := Vector2(v.dot(axis)*.88,v.dot(axis.orthogonal())*1.09)/r
				var a := q.angle()
				var d := q.length()*(1.+float(profile[3])*(.56*sin(a*5.+phase)+.31*cos(a*9.-phase)+.13*sin(a*17.)))
				if d>=1.3:
					continue
				var bowl := 1.-smoothstep(.13,.91,d)
				var lip := smoothstep(.64,.92,d)*(1.-smoothstep(.92,1.3,d))
				var grain := sin(p.x*12.+phase)*cos(p.z*9.)
				var change: float = (lip*profile[2]*(1.+grain*.29)-bowl*profile[1])*row.scale
				p.y += change
				points[k] = p
				var weight := 1.-smoothstep(.91,1.3,d)
				if weight>1.-colors[k].a:
					var shade := tone*weight*(.86+lip*.24+grain*.08)
					shade.a = 1.-weight
					colors[k] = shade
	for k in count:
		if colors[k].a<1.:
			var base: float = terrain.base_surface(points[k])
			points[k].y = clampf(points[k].y,base-2.25,base+.68)
	for j in stride:
		for i in stride:
			var k := j*stride+i
			var dx := points[k+int(i<divisions)]-points[k-int(i>0)]
			var dz := points[k+stride*int(j<divisions)]-points[k-stride*int(j>0)]
			normals[k] = dz.cross(dx).normalized()
	samples[key] = [points,normals,colors]

func rebuild(tile: Vector2i, initial := false) -> void:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var shades := PackedColorArray()
	var ids := PackedInt32Array()
	var end := (tile+Vector2i.ONE*TILE).mini(n)
	var width := end.x-tile.x+1
	var steep_samples := 0
	if initial:
		# Initial tiles with the same dimensions share winding and neutral
		# colours. Elevation, normals and collider instances remain local.
		var size := end-tile
		if not _initial_topologies.has(size):
			var flat_indices := PackedInt32Array()
			flat_indices.resize(size.x*size.y*6)
			var i := 0
			for z in size.y:
				for x in size.x:
					var corner := z*width+x
					flat_indices[i] = corner
					flat_indices[i+1] = corner+1
					flat_indices[i+2] = corner+width
					flat_indices[i+3] = corner+1
					flat_indices[i+4] = corner+width+1
					flat_indices[i+5] = corner+width
					i += 6
			var black := PackedColorArray()
			black.resize(width*(size.y+1))
			black.fill(Color.BLACK)
			_initial_topologies[size] = [flat_indices,black]
		ids = _initial_topologies[size][0]
		shades = _initial_topologies[size][1]
		var source_vertices: PackedVector3Array = original[Mesh.ARRAY_VERTEX]
		var source_normals: PackedVector3Array = original[Mesh.ARRAY_NORMAL]
		for z in range(tile.y,end.y+1):
			var start := z*(n+1)+tile.x
			verts.append_array(source_vertices.slice(start,start+width))
			norms.append_array(source_normals.slice(start,start+width))
			if norms[-1].y < .985:
				steep_samples += 1
	else:
		for z in range(tile.y,end.y+1):
			for x in range(tile.x,end.x+1):
				var k := z*(n+1)+x
				verts.append(original[Mesh.ARRAY_VERTEX][k])
				norms.append(original[Mesh.ARRAY_NORMAL][k])
			if norms[-1].y < .985:
				steep_samples += 1
		shades.resize(verts.size())
		shades.fill(Color.BLACK)
		for z in range(tile.y,end.y):
			for x in range(tile.x,end.x):
				var key := Vector2i(x,z)
				var offset := (z-tile.y)*width+x-tile.x
				var dim := 1
				var row := width
				if samples.has(key):
					offset = verts.size()
					dim = divisions
					row = stride
					verts.append_array(samples[key][0])
					norms.append_array(samples[key][1])
					shades.append_array(samples[key][2])
				for j in dim:
					for i in dim:
						var start := offset+j*row+i
						ids.append_array(PackedInt32Array([start,start+1,start+row,start+1,start+row+1,start+row]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_INDEX] = ids
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(mesh.get_faces())
	parts[tile][0].mesh = mesh
	# The Compatibility shadow map adds visible self-shadow bands on shallow
	# terrain. Let flatter tiles receive prop shadows without casting their
	# own; sustained slopes still cast ridge shadows.
	if RenderingServer.get_current_rendering_method() == "gl_compatibility":
		var steep := steep_samples >= maxi(2,ceili(float(width*(end.y-tile.y+1))*.12))
		parts[tile][0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if steep else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parts[tile][1].shape = shape
