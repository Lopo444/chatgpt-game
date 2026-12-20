extends Node3D
## Original synthesized transients. No recordings or gameplay RNG.
const RATE := 24000
const CAP := 14
static var samples := {}
var voices: Array[AudioStreamPlayer3D] = []
var rng := RandomNumberGenerator.new()

func _ready() -> void:
    if not samples.is_empty():
        return
    rng.seed = 6897
    for key in ["service_rifle","sidearm","indoor","muted","wood","soil","concrete","metal","seat","release","brass"]:
        samples[key] = synth(key)
    if "--shared-pose-cues" in OS.get_cmdline_user_args():
        samples["cloth"] = synth("cloth")
    rng.randomize()

func synth(key: String) -> AudioStreamWAV:
    var gun := key in ["service_rifle","sidearm","indoor","muted"]
    var heavy := key=="service_rifle"
    var wave := AudioStreamWAV.new()
    wave.mix_rate = RATE
    wave.format = AudioStreamWAV.FORMAT_16_BITS
    var bytes := PackedByteArray()
    var frames := int(RATE*(.76 if gun else .25))
    bytes.resize(frames*2)
    var bass := 0.
    var mid := 0.
    var phase := 0.
    var pitch: float = {"brass":3440,"seat":775,"release":1280,"metal":2100,"wood":360,"soil":178}.get(key,570)
    for i in frames:
        var t := float(i)/RATE
        var noise := rng.randf_range(-1.,1.)
        bass += .073*(noise-bass)
        mid += .36*(noise-mid)
        var body := 0.
        if key=="cloth":
            var envelope := smoothstep(0.,.025,t)*(1.-smoothstep(.035,.18,t))
            body = (bass*.63 + mid*.17 + noise*.032)*envelope
        elif gun:
            phase += TAU*((74. if heavy else 113.)+167.*exp(-t*85.))/RATE
            body = (.62*sin(phase)+1.41*bass)*exp(-t*(26. if heavy else 38.))
            body += (.73*noise+mid)*exp(-t*89.)*(.18 if key=="muted" else 1.)
            if t>.048:
                body += (.35*noise+.33*sin(t*6400.))*exp(-154.*(t-.048))
            var tail := t-(.018 if key=="indoor" else .086)
            if tail>0:
                body += (bass*1.37+.24*mid)*exp(-tail*(6. if key=="indoor" else 9.))
            if t>.156:
                body += .52*bass*exp(-(t-.156)*11.)
        else:
            var ring := key in ["metal","brass"]
            var strike := .47*sin(TAU*pitch*t)+.24*sin(TAU*pitch*1.83*t)
            body = strike*exp(-t*(23. if ring else 84.)) + (.45*noise+mid)*exp(-t*59.)
            if key in ["release","seat","brass"] and t>.063:
                body += (mid+strike)*exp(-(t-.063)*75.)
            if key in ["wood","soil"]:
                body = (.32*body+2.*bass)*exp(-t*18.)
        bytes.encode_s16(i*2,roundi(21400*tanh(body)*minf(1.,(frames-i)/140.)))
    wave.data = bytes
    return wave

func play_at(key: String, at: Vector3) -> void:
    if not samples.has(key):
        return
    var gun := key in ["service_rifle","sidearm","indoor","muted"]
    var radius := 170. if gun else 38.
    var camera := get_viewport().get_camera_3d()
    if not camera or camera.global_position.distance_squared_to(at)>radius*radius:
        return
    var voice: AudioStreamPlayer3D
    for player in voices:
        if not player.playing:
            voice = player
            break
    if not voice:
        if voices.size()>=CAP:
            var far := camera.global_position.distance_squared_to(at)
            for player in voices:
                var d := camera.global_position.distance_squared_to(player.global_position)
                if d>far:
                    far = d
                    voice = player
            if not voice:
                return
            voice.stop()
        else:
            voice = AudioStreamPlayer3D.new()
            voices.append(voice)
            add_child(voice)
    voice.stream = samples[key]
    voice.unit_size = 9. if gun else 3.
    voice.max_distance = radius
    voice.max_db = -30. if key=="cloth" else (-16. if gun and key!="muted" else -22.)
    voice.volume_db = voice.max_db
    voice.pitch_scale = rng.randf_range(.94,1.052)
    voice.global_position = at
    voice.play()
