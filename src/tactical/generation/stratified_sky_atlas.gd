extends RefCounted
## Deterministic two-band weather texture. One 128x128 RG8 atlas per field.
## Pure presentation: does not change fog extinction, precipitation or routes.
const FLAG_OFF := "--core-sky-stock"
const SIZE := 128
const PROFILES := {
	"clear": Vector4(.56,.22,.26,.55),
	"overcast": Vector4(.34,.26,.53,.43),
	"rain": Vector4(.25,.29,.61,.29),
	"fog": Vector4(.31,.38,.35,.19),
	"snow": Vector4(.28,.32,.44,.24),
}

static func profile(weather: String) -> Vector4:
	return PROFILES.get(weather,PROFILES.clear)

static func build(seed_id: int) -> Image:
	var main := FastNoiseLite.new()
	main.seed=seed_id+911791
	main.frequency=.027
	main.fractal_octaves=3
	main.fractal_gain=.48
	var detail := FastNoiseLite.new()
	detail.seed=seed_id+135079
	detail.frequency=.065
	detail.fractal_octaves=2
	var first := main.get_seamless_image(SIZE,SIZE,false,false,.20)
	var second := detail.get_seamless_image(SIZE,SIZE,false,false,.20)
	first.convert(Image.FORMAT_L8)
	second.convert(Image.FORMAT_L8)
	var a := first.get_data()
	var b := second.get_data()
	var data := PackedByteArray()
	data.resize(SIZE*SIZE*2)
	for i in SIZE*SIZE:
		data[2*i]=a[i]
		data[2*i+1]=b[i]
	var map := Image.create_from_data(SIZE,SIZE,false,Image.FORMAT_RG8,data)
	map.generate_mipmaps()
	return map