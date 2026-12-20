extends RefCounted
## Original MERIDIAN command-console palette and compact interface glyphs.
const INK := Color("171a16f2")
const EDGE := Color("535549")
const ACCENT := Color("c2cf9b")
const TEXT := Color("edf0e4")
const MUTED := Color("b8bda9")
const SHAPES := {
	"stop":"<rect x='5' y='5' width='14' height='14' rx='1'/>",
	"move":"<path d='M4 18 18 4m-8 0h8v8M5 13v6h6'/>",
	"stance":"<path d='M12 3 20 6v6c0 4-4 7-8 9-4-2-8-5-8-9V6z'/><path d='m8 12 3 3 5-6'/>",
	"inside":"<path d='m3 10 9-6 9 6M6 9v11h12V9m-6 11v-7m-3 3 3-3 3 3'/>",
	"outside":"<path d='M4 5h10v4m0 7v3H4zm5 7h12m-4-4 4 4-4 4'/>",
	"cover":"<path d='M4 19v-6h16v6M7 13V9h10v4'/><circle cx='12' cy='6' r='2'/>",
	"select":"<path d='M9 4H4v5m11-5h5v5m0 6v5h-5M4 15v5h5'/><circle cx='12' cy='12' r='3'/>",
	"person":"<circle cx='12' cy='6' r='3'/><path d='M6 21v-5a6 6 0 0 1 12 0v5m-15 0h18'/>",
	"squad":"<circle cx='12' cy='6' r='3'/><path d='M7 21v-6a5 5 0 0 1 10 0v6M4 10a2 2 0 1 1 0-4m16 4a2 2 0 1 0 0-4M2 20v-5c0-2 2-3 3-3m17 8v-5c0-2-2-3-3-3'/>",
	"vehicle":"<rect x='3' y='6' width='18' height='12' rx='2'/><rect x='8' y='9' width='8' height='6' rx='1'/><path d='M6 6v12m12-12v12'/>",
	"view":"<path d='M8 4H4v4m12-4h4v4m0 8v4h-4M4 16v4h4'/><circle cx='12' cy='12' r='4'/>",
	"box":"<rect x='3' y='6' width='18' height='13' rx='2'/><path d='M3 10h18m-13-4v13m8-13v13'/>",
	"pause":"<path d='M9 5v14m6-14v14'/>",
	"play":"<path d='M8 5v14l12-7z'/>",
	"split":"<path d='M12 4v6m0 0-6 5v5m6-10 6 5v5M3 17l3 3 3-3m6 0 3 3 3-3'/>",
	"join":"<path d='M6 5v4l6 5m6-9v4l-6 5m0 0v6m-3-3 3 3 3-3'/>",
	"pose":"<circle cx='15' cy='5' r='2'/><path d='m7 12 4-4 4 3h4m-8-1-3 6 5 4m-5-4-5 5'/>",
	"slots":"<path d='M4 5h16v14H4zM9 5v14m6-14v14M4 12h16'/>",
	"reload":"<path d='M19 10a7 7 0 1 0 0 6m0-11v5h-5'/>",
	"walk":"<circle cx='13' cy='5' r='2'/><path d='m9 21 3-7 3 2 2 5m-5-7 1-5 4 3h3M13 9l-4 1-4 4'/>",
	"gap":"<path d='M3 12h7m4 0h7M6 9l-3 3 3 3m12-6 3 3-3 3'/>",
	"formation_auto":"<path d='m12 5 7 7-7 7-7-7z'/>",
	"formation_column":"<path d='M8 4h1m6 0h1M8 12h1m6 0h1m-8 8h1m6 0h1'/>",
	"formation_line":"<path d='M4 11v2m5-2v2m6-2v2m5-2v2'/>",
	"load":"<rect x='3' y='4' width='18' height='16' rx='2'/><path d='M6 12h11m-4-4 4 4-4 4'/>",
	"unload":"<rect x='3' y='4' width='18' height='16' rx='2'/><path d='M17 12H6m4-4-4 4 4 4'/>",
	"supply":"<rect x='3' y='6' width='18' height='14' rx='2'/><path d='M9 6V4h6v2m-3 4v6m-3-3h6'/>",
	"repair":"<path d='M14 5l-3 3 4 4 3-3 2 2-3 4-4 1-5 5-3-3 5-5 1-4 3-4z'/>",
	"hatch":"<path d='M5 13h14v7H5zM6 13l6-7 6 7m-6-6V3'/>",
	"flag":"<path d='M5 21V4h13l-3 5 3 5H5'/>",
	"target":"<circle cx='12' cy='12' r='7'/><path d='M12 2v6m0 8v6M2 12h6m8 0h6'/>"
}
static var icons: Dictionary = {}

static func icon(key: String) -> Texture2D:
	if not icons.has(key):
		var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='18' height='18' viewBox='0 0 24 24'><g fill='none' stroke='#dce5bd' stroke-width='1.65' stroke-linecap='round' stroke-linejoin='round'>%s</g></svg>" % SHAPES.get(key,SHAPES.select)
		var art := Image.new()
		if art.load_svg_from_string(svg)==OK:
			icons[key] = ImageTexture.create_from_image(art)
	return icons.get(key)

static func panel(tint := INK) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tint
	style.set_corner_radius_all(3)
	style.set_border_width_all(1)
	style.border_width_top = 2
	style.border_color = EDGE
	style.set_content_margin_all(8.)
	return style

static func button(b: Button, glyph := "", compact := false) -> void:
	for state in ["normal","hover","pressed","disabled"]:
		var style := panel({
			"normal":Color("252a22b8") if compact else Color("292d25"),"hover":Color("434e35ef"),
			"pressed":Color("4f603dec"),"disabled":Color("262a2060") if compact else Color("21251f")
		}[state])
		style.set_content_margin_all(5.)
		style.border_width_top = 1
		style.border_color = Color("9ca87b") if state in ["hover","pressed"] else EDGE
		b.add_theme_stylebox_override(state,style)
	b.add_theme_color_override("font_color",TEXT)
	b.add_theme_color_override("font_hover_color",Color.WHITE)
	b.add_theme_color_override("font_pressed_color",Color.WHITE)
	b.add_theme_color_override("font_disabled_color",Color("a2a59474"))
	b.add_theme_constant_override("h_separation",5)
	b.add_theme_constant_override("icon_max_width",17)
	b.add_theme_color_override("icon_disabled_color",Color(.82,.87,.75,.36))
	if not glyph.is_empty():
		b.icon = icon(glyph)
