extends RefCounted
## Isolated scenario relief, never used by ordinary campaign generation.
const FLAG := "--terrain-relief-formations"
const REVIEW_META := &"terrain_relief_isolated_review"
var axis := Vector2.RIGHT
var wavelength := 100.
var amplitude := 1.
var phase := 0.
var mode := 0
var warp := FastNoiseLite.new()

func _init(seed_id: int, bounds: float, height: float) -> void:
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
	return amplitude*form*smoothstep(5.,18.,edge)