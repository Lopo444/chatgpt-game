extends RefCounted
## Local first-person foley. No event, RNG, or data enters the simulation.
const RATE := 22050
const GRASS := 0
const DIRT := 1
const HARD := 2
const Crop = preload("res://src/tactical/generation/crop_fields.gd")
var emitter: AudioStreamPlayer
var clips: Array[AudioStreamWAV] = []
var last := Vector3.INF
var traveled := 0.
var step_index := 0
var last_surface := -1

static func surface(services, p: Vector3, inside: bool) -> int:
	if inside or services.rain_surface(p) == services.RainSurface.HARD:
		return HARD
	if not services.plan:
		return GRASS
	var mark: Color = services.plan.sample(p)
	return DIRT if mark.r > .23 or Crop.crop_at(mark.a)>=0 else GRASS

func stop() -> void:
	last = Vector3.INF
	traveled = 0.
	if is_instance_valid(emitter):
		emitter.stop()

func advance(field, actor) -> void:
	if not field.direct.captured or not field.orders.first_person or actor.kind!="infantry" or not actor.deployed():
		if last.is_finite():
			stop()
		return
	var p: Vector3 = actor.position
	var movement := Vector2(p.x-last.x,p.z-last.z).length() if last.is_finite() else 0.
	last = p
	if movement > 2.:
		traveled = 0.
		return
	if movement < .002:
		return
	traveled += movement
	var spacing := 1.48 if actor.sprinting else (.60 if actor.kit.posture > 0 else .91)
	if traveled < spacing:
		return
	traveled -= spacing
	if not is_instance_valid(emitter):
		emitter = AudioStreamPlayer.new()
		emitter.name = "FirstPersonFootsteps"
		field.add_child(emitter)
		for type in 3:
			for variant in 2:
				clips.append(make_clip(type,variant))
	last_surface = surface(field.terrain_services,p,actor.shelter>=0)
	emitter.stream = clips[last_surface*2+step_index%2]
	emitter.volume_db = -18. if actor.kit.posture > 0 else (-11. if actor.sprinting else -14.)
	emitter.play()
	step_index += 1

static func make_clip(type: int, variant: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5489+97*type+19*variant
	var audio := AudioStreamWAV.new()
	audio.format = AudioStreamWAV.FORMAT_16_BITS
	audio.mix_rate = RATE
	var bytes := PackedByteArray()
	bytes.resize(int(RATE*.155)*2)
	var low := 0.
	var previous := 0.
	for i in bytes.size()/2:
		var t := float(i)/RATE
		var raw := rng.randf_range(-1.,1.)
		low = lerpf(low,raw,[.23,.35,.63][type])
		var edge := raw-previous
		previous = raw
		var heel := sin(TAU*[73.,92.,128.][type]*t)*exp(-t*[76.,85.,150.][type])
		var scuff := exp(-pow((t-(.034+variant*.006))/.022,2.))
		var value: float = heel*[.26,.42,.32][type]+low*scuff*[.36,.29,.14][type]
		if type == GRASS:
			value += edge*.12*scuff
		elif type == HARD:
			value += edge*.35*exp(-t*160.) + low*.24*exp(-pow((t-.068)/.008,2.))
		value *= minf(1.,t*950.)*clampf((.155-t)*65.,0.,1.)
		bytes.encode_s16(i*2,roundi(clampf(value,-1.,1.)*30000.))
	audio.data = bytes
	return audio
