extends RefCounted
## Low-cost derived presentation data for the exact generated heightfield.
## Red: sheltered concavity. Green: exposure. Neither changes land IDs.
const FLAG := "--terrain-landform-finish"
const GRID_LIMIT := 65

static func bake(vertices: PackedVector3Array, resolution: int, half_extent: float) -> Image:
	var stride := resolution+1
	if resolution<2 or stride>16385 or stride*stride!=vertices.size() or half_extent<=0. or not is_finite(half_extent):
		return null
	var dim := mini(GRID_LIMIT,stride)
	var metres_per_vertex := 2.*half_extent/float(resolution)
	# Six to sixteen metres where the mesh supports it. Large maps may
	# have a coarser mesh, so never blend a fictitious sub-grid altitude.
	var reach := maxi(1,roundi(clampf(half_extent*.025,6.,16.)/metres_per_vertex))
	var rgba := PackedByteArray()
	rgba.resize(dim*dim*2)
	for j in dim:
		var z := roundi(j*float(resolution)/float(dim-1))
		for i in dim:
			var x := roundi(i*float(resolution)/float(dim-1))
			var left := maxi(x-reach,0)
			var right := mini(x+reach,resolution)
			var up := maxi(z-reach,0)
			var down := mini(z+reach,resolution)
			var l := vertices[z*stride+left].y
			var r := vertices[z*stride+right].y
			var u := vertices[up*stride+x].y
			var d := vertices[down*stride+x].y
			var h := vertices[z*stride+x].y
			if not (is_finite(l) and is_finite(r) and is_finite(u) and is_finite(d) and is_finite(h)):
				return null
			# A one-sided average makes even a flat tilted plane appear
			# convex at the edge. Suppress curvature without symmetric samples.
			var skew := 0.
			if x-left==right-x and z-up==down-z:
				skew=(l+r+u+d)*.25-h
			var gradient := Vector2((r-l)/((right-left)*metres_per_vertex),(d-u)/((down-up)*metres_per_vertex)).length()
			var shelter := smoothstep(.015,.37,skew)*(1.-smoothstep(.07,.35,gradient))
			var exposed := maxf(smoothstep(.018,.42,-skew),smoothstep(.05,.34,gradient)*.62)
			var index := (j*dim+i)*2
			rgba[index]=roundi(shelter*255.)
			rgba[index+1]=roundi(exposed*255.)
	return Image.create_from_data(dim,dim,false,Image.FORMAT_RG8,rgba)