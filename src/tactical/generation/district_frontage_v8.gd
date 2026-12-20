extends RefCounted
## V8 lot orientation and verge paint. Never changes parcel ownership or dimensions.
const MAX_REACH := 35.
const ROLE_WIDTH := {"garden walk":.88,"commons walk":1.32,"service apron":1.91,"town walk":1.16}

static func choose(d, center: Vector2, original: float, depth: float, recipe: String) -> Dictionary:
	var prior := Vector2(sin(original),cos(original))
	var doors := []
	var utility := recipe in ["barn","works"]
	for street in d.bins.get(Vector2i((center/64.).floor()),[]):
		if street.kind=="water":
			continue
		var target: Vector2=Geometry2D.get_closest_point_to_segment(center,street.a,street.b)
		var distance:=center.distance_to(target)
		if distance<depth*.5+float(street.w)*.5+1.5 or distance>=MAX_REACH:
			continue
		var face:=center.direction_to(target)
		# Rotating a footprint by a right angle would consume the room for
		# a neighbor. A half-turn is fine: it simply changes the front side.
		if absf(face.dot(prior))<.82:
			continue
		var street_axis: Vector2=street.a.direction_to(street.b)
		if absf(street_axis.dot(face))>.26:
			continue
		var preference := 0.
		if utility and street.kind in ["service","track"]:
			preference=2.4
		elif not utility and street.kind=="residential":
			preference=2.
		doors.append({"distance":distance,"score":distance-preference,"street":street,
			"target":target,"face":face})
	if doors.is_empty():
		return {}
	doors.sort_custom(func(a,b):return a.score<b.score)
	var best: Dictionary=doors[0]
	var target: Vector2=best.target
	var role := "service apron" if utility else ("town walk" if recipe=="apartments" else "garden walk")
	if not utility and d.settlement_greens.any(func(g):return target.distance_to(g[0])<float(g[1])+15.):
		role="commons walk"
	var facing: Vector2=best.face
	var verge: Vector2=target-facing*(float(best.street.w)*.5+.35)
	var doorstep:=center+facing*(depth*.5+.20)
	return {"center":center,"target":target,"doorstep":doorstep,"verge":verge,
		"angle":atan2(facing.x,facing.y),"role":role,"width":ROLE_WIDTH[role],
		"street_kind":best.street.kind,"street_a":best.street.a,"street_b":best.street.b,
		"painted":false}

static func paint(d) -> void:
	for record: Dictionary in d.frontages:
		var start: Vector2=record.doorstep
		var finish: Vector2=record.verge
		var r: float=record.width
		var blocked: bool=d.accepted.any(func(lot): return lot[0]!=record.center and \
			Geometry2D.get_closest_point_to_segment(lot[0],start,finish).distance_to(lot[0])<float(lot[1])+r)
		if blocked or d.settlement_greens.any(func(g): return \
				Geometry2D.get_closest_point_to_segment(g[0],start,finish).distance_to(g[0])<float(g[1])+r):
			continue
		var steps:=maxi(1,ceili(start.distance_to(finish)*d.scale))
		for j in steps+1:
			var middle:=start.lerp(finish,float(j)/steps)
			var radius := r
			if record.role=="service apron":
				# Useful clear space immediately outside a works/barn face;
				# taper it as the connection joins the street.
				radius*=lerpf(1.20,.62,float(j)/steps)
			var low: Vector2i=d.pixel(middle-Vector2.ONE*radius)
			var high: Vector2i=d.pixel(middle+Vector2.ONE*radius)
			for y in range(low.y,high.y+1):
				for x in range(low.x,high.x+1):
					var at: Vector2=(Vector2(x,y)+Vector2.ONE*.5)/d.scale-Vector2.ONE*d.extent
					var strength:=1.-smoothstep(radius*.46,radius,at.distance_to(middle))
					if strength<.05:
						continue
					var color: Color=d.raster.get_pixel(x,y)
					if color.r>0. or (absf(color.a-.55)>.014 and absf(color.a-.67)>.014):
						continue
					color.b=maxf(color.b,strength)
					d.raster.set_pixel(x,y,color)
					record.painted=true