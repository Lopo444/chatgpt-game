extends RefCounted
## Independent seeded landforms. The old diagnostic and v6 retain separate profiles.
const FLAG := "--terrain-relief-formations"
const REVIEW_META := &"terrain_relief_isolated_review"
const LEGACY_REVIEW_META := &"terrain_relief_legacy_compare"
var axis := Vector2.RIGHT
var wavelength := 100.
var amplitude := 1.
var phase := 0.
var mode := 0
var warp := FastNoiseLite.new()
var relief_version := 5
var bounds := 0.
var feather := 0.

func _init(seed_id: int, extent: float, height: float, version := 5, climate := "") -> void:
	bounds=extent
	relief_version=version
	var rng := RandomNumberGenerator.new()
	rng.seed=seed_id+790513
	axis=axis.rotated(rng.randf_range(0.,TAU))
	wavelength=clampf(bounds*.29,52.,235.)*rng.randf_range(.83,1.16)
	amplitude=clampf(height*.18,.12,minf(2.2,bounds*.013))
	phase=rng.randf_range(-PI,PI)
	mode=rng.randi_range(0,2)
	warp.seed=seed_id+89541
	warp.frequency=1./wavelength
	warp.fractal_octaves=2
	if version>=6:
		# Broader asymmetric current: do not reshape urban parcels or actual
		# dataset terrain. Keep the raised bands regional in style.
		var scale: float = {"mixed":1.28,"forest":1.16,"bavaria":1.20,"ukraine":.72,
			"desert":.88,"snow":.89}.get(climate,1.)
		amplitude=minf(amplitude*scale,minf(2.4,bounds*.017))
		feather=clampf(bounds*.11,13.,62.)
		if climate=="desert":
			mode=2
		if climate=="ukraine":
			wavelength*=1.26

func delta(p: Vector2, edge: float) -> float:
	if edge<=5.:
		return 0.
	var flank := Vector2(-axis.y,axis.x)
	var warp_sample := warp.get_noise_2dv(p)
	var across := p.dot(axis)+warp_sample*wavelength*.16
	var along := p.dot(flank)
	var band := sin((across/wavelength)*TAU+phase)
	var broken := .66+.34*cos(along/wavelength*PI+phase)
	var form: float
	match mode:
		0: form=band*broken
		1: form=.42-1.42*pow(absf(band),3.)*broken
		_: form=pow(maxf(0.,band),2.)*broken-.32
	var strength := smoothstep(5.,18.,edge)
	if relief_version>=6:
		# Backdrop is the old broad contour. Fade before the playable edge
		# so meshes meet it instead of creating a raised seam.
		var edge_distance := bounds-maxf(absf(p.x),absf(p.y))
		strength*=smoothstep(1.,feather,edge_distance)
		form=lerpf(form,warp_sample,.18)
	return amplitude*form*strength