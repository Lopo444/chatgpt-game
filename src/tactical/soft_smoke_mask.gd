extends RefCounted
## Original presentation-only sprite. Morphology is deterministic and never
## consumes the battlefield RNG. The caller may share one texture across plumes.
const WIDTH := 96

static func image() -> Image:
	var out := Image.create(WIDTH,WIDTH,false,Image.FORMAT_RGBA8)
	var cloud := FastNoiseLite.new()
	cloud.seed = 715
	cloud.frequency = .031
	cloud.fractal_octaves = 4
	cloud.fractal_gain = .53
	for y in WIDTH:
		for x in WIDTH:
			var p := (Vector2(x,y)+Vector2(.5,.5))/WIDTH*2.0-Vector2.ONE
			var n := cloud.get_noise_2d(x,y)
			var fine := cloud.get_noise_2d(x*.68+141.,y*.68-70.)
			var drift := Vector2(p.x+.22*p.y+.08*sin(p.y*3.1),p.y)
			var r := (drift*Vector2(1.12,.91)).length()
			var boundary := clampf(.77+.21*n+.12*fine,.58,.95)
			var envelope := 1.-smoothstep(.27,boundary,r)
			var edge := 1.-smoothstep(.76,.94,p.length())
			var density := clampf(.65+n*.29+fine*.22 + p.y*.09,.33,.88)
			var luma := clampf(.80+n*.13+fine*.095,.67,.93)
			out.set_pixel(x,y,Color(luma,luma,luma,maxf(0.,envelope*edge*density)))
	return out
