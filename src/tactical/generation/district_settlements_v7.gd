extends RefCounted
## Versioned plot templates over the connected regional through-road skeleton.
const TYPES := ["crossroads commons","paired hamlets","lane village","market blocks"]

static func build(d, urban: bool, anchors: Array, axis: Vector2, flank: Vector2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed=d.seed_value+49889
	var streets := RandomNumberGenerator.new()
	streets.seed=d.seed_value+52711
	var variation := 3 if urban else posmod(d.seed_value,3)
	d.settlement_style=TYPES[variation]
	var center: Vector2=anchors[0]
	var first: Vector2=anchors[1]
	var second: Vector2=anchors[2]
	var front: Vector2=anchors[3]
	var bias := -1. if rng.randi_range(0,1)==0 else 1.
	var stretch: float=clampf(d.extent*.21,22.,68.)
	var density: float=clampf(d.metadata.settlement_density,.60,1.55)
	var a: Vector2 = center
	var b: Vector2 = first
	match variation:
		1:
			a=first
			b=second
		2:
			b=front
		3:
			b=second
	var centers: Array[Vector2]=[a,b]
	if d.extent>=150. and (urban or variation==0):
		centers.append(second if not centers.has(second) else front)
	var side := flank*bias
	for index in centers.size():
		var junction := centers[index]
		var lean := side if index%2==0 else -side
		var width := 5.1 if urban else 4.3
		if d.extent>=140.:
			var branch_start: Vector2=d.hub(junction+lean*stretch+axis*stretch*.48,stretch*.17,rng)
			var branch_end: Vector2=d.hub(junction+lean*stretch*.66-axis*stretch*.62,stretch*.13,rng)
			if branch_start.distance_to(junction)>.1 and branch_end.distance_to(junction)>.1:
				d.link(junction,branch_start,width,"residential",streets)
				d.link(junction,branch_end,width,"residential",streets)
				if variation!=1 or index==0:
					d.link(branch_start,branch_end,width-.27,"residential",streets)
		var radius := (12.5 if urban else 9.5)*sqrt(density)
		for option: Vector2 in [lean*.66+axis*.32,lean*.75-axis*.30,-lean*.9+axis*.16,
				-lean*.7-axis*.81,lean*1.09+axis*.38,axis*1.03-lean*.32]:
			var common: Vector2=junction+option*stretch
			if not d.clear(common,radius+1.) or d.settlement_greens.any(
					func(other): return common.distance_to(other[0])<radius+float(other[1])+2.):
				continue
			d.settlement_greens.append([common,radius])
			paint_common(d,common,radius)
			break
		var catchment := clampf(d.extent*(.26 if variation==2 else .22),28.,108.)*sqrt(density)
		d.settlement_centers.append([junction,catchment])
	frontage(d,urban,variation,density,rng)

static func paint_common(d, center: Vector2, radius: float) -> void:
	var low: Vector2i=d.pixel(center-Vector2.ONE*radius)
	var high: Vector2i=d.pixel(center+Vector2.ONE*radius)
	var rr := radius*radius
	for y in range(low.y,high.y+1):
		for x in range(low.x,high.x+1):
			var point: Vector2=(Vector2(x,y)+Vector2.ONE*.5)/d.scale-Vector2.ONE*d.extent
			if point.distance_squared_to(center)>rr:
				continue
			var land: Color=d.raster.get_pixel(x,y)
			if land.r<.015 and land.a<.95:
				land.a=d.REGIONAL_GRASS
				d.raster.set_pixel(x,y,land)

static func frontage(d, urban: bool, variant: int, density: float, rng: RandomNumberGenerator) -> void:
	var steppe: bool=d.region.name=="ukraine"
	var spacing := (11.8 if urban else (18.5 if steppe else 14.7))/sqrt(density)
	var candidates := []
	var original_frontage: Array=d.sites
	for road in d.roads:
		var start: Vector2=road.a
		var end: Vector2=road.b
		var axis := start.direction_to(end)
		var length := start.distance_to(end)
		var count := maxi(1,floori(length/spacing))
		var margin := minf(.27,6.3/maxf(length,1.))
		for i in count:
			var f := lerpf(margin,1.-margin,(i+rng.randf_range(.30,.70))/count)
			var point := start.lerp(end,f)
			var strength := 0.
			var owner := -1
			for j in d.settlement_centers.size():
				var row: Array=d.settlement_centers[j]
				var now := 1.-smoothstep(.30,1.0,point.distance_to(row[0])/float(row[1]))
				if now>strength:
					strength=now
					owner=j
			for side in [-1.,1.]:
				var chance := lerpf(.10,.96,strength)
				if urban:
					chance=lerpf(.22,.99,strength)
				elif road.kind in ["track","service"]:
					chance*=.61
				if variant==2 and absf(axis.dot(Vector2.RIGHT))>.79:
					chance*=.82
				if rng.randf()>chance:
					continue
				var farm := rng.randf()<lerpf(.75,.17,strength) if not urban else rng.randf()<.29
				var w := rng.randf_range(8.8,12.4) if farm else rng.randf_range(6.15,8.55)
				var depth := rng.randf_range(8.0,10.8) if farm else rng.randf_range(6.0,8.5)
				var yard := rng.randf_range(5.8,9.4)+(3.4 if farm or steppe else 0.)
				var lot: Vector2=point+axis.orthogonal()*side*(road.w*.5+depth*.5+yard)
				var r := Vector2(w,depth).length()*.5
				if not d.clear(lot,r+1.):
					continue
				if d.settlement_greens.any(func(g): return lot.distance_to(g[0])<float(g[1])+r+4.5):
					continue
				var use := ("works" if farm else "apartments") if urban else ("barn" if farm else ("brick" if rng.randf()<(.63 if steppe else .38) else "farm"))
				var rank := (1.-strength)*128.+rng.randf_range(0.,19.)
				candidates.append([lot,-axis.angle()+(PI if side<0. else 0.),w,depth,farm,use,rank,owner,candidates.size()])
	# Keep existing farm frontage as an overflow. Core streets have priority,
	# but isolated smaller maps must not lose all usable roadside plots.
	for old: Array in original_frontage:
		var lot: Vector2=old[0]
		var r := Vector2(old[2],old[3]).length()*.5
		if not d.clear(lot,r+1.) or d.settlement_greens.any(
				func(g): return lot.distance_to(g[0])<float(g[1])+r+4.5):
			continue
		candidates.append([lot,old[1],old[2],old[3],old[4],old[5],150.+float(old[6]),-1,candidates.size()])
	# Deterministic order resolves equally ranked plots without selection or renderer state.
	candidates.sort_custom(func(a,b): return a[6]<b[6] if a[6]!=b[6] else a[8]<b[8])
	d.sites=candidates