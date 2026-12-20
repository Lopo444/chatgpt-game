extends RefCounted
## Artwork/photometric controls for the standard battle environment.
## No emitters, texture lookups, fog density, or simulation changes.
const STOCK_FLAG := "--core-lighting-stock"
const GROUND := {
	"desert": Color("d1ac83"),"snow": Color("d6e4ee"),"forest": Color("a2a789"),
	"coastal": Color("a5b6b1"),"urban": Color("afb0a9"),"temperate": Color("b8ac92"),
}

static func apply(sun: DirectionalLight3D, world: Environment, climate: String, weather: String,
		hour: float, forward: bool, high: bool) -> void:
	var daylight := smoothstep(7.,11.5,minf(hour,24.-hour))
	var cloud := weather!="clear"
	var bounce: Color = GROUND.get(climate,GROUND.temperate)
	var coat := Color("f5f2eb") if cloud else Color("fff6e5").lerp(Color("ffc193"),(1.-daylight)*.58)
	var soft_sky := Color("c0cbd2") if cloud else Color("b8cde3")
	var shade := soft_sky.lerp(bounce,.25 if cloud else .33)
	if weather=="rain":
		shade=shade.lerp(Color("a6b6c4"),.27)
	elif weather=="fog":
		shade=shade.lerp(Color("c0c7c5"),.38)
	var snow := climate=="snow" or weather=="snow"
	sun.light_color=coat
	sun.light_energy=((.46 if weather=="overcast" else .31) if cloud else lerpf(.77,1.21,daylight))*(.91 if snow else 1.)
	# Keep clouded shadow fill readable, without flattening tree trunks and kit.
	world.ambient_light_color=shade
	world.ambient_light_energy=(.77 if cloud else lerpf(.60,.66,daylight))*(.96 if snow else 1.)
	world.fog_light_color=world.fog_light_color.lerp(shade,.26 if cloud else .12)
	world.background_energy_multiplier=.74 if cloud else .94
	# Compatibility keeps its existing tone curve and inexpensive path.
	# Forward uses a highlight shoulder instead of clipping bright snow.
	if forward:
		world.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		world.tonemap_exposure=.93 if snow else 1.02
		world.tonemap_white=2.35 if snow else 2.1
		if high and world.ssao_enabled:
			world.ssao_intensity=1.22 if cloud else 1.30
			world.ssao_light_affect=.07
	else:
		world.tonemap_exposure=.77 if snow else .87