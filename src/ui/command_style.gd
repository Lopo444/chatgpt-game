extends RefCounted
## Shared campaign chrome, independent of the tactical HUD.
const INK := Color("091723")
const PALE := Color("ecf3f7")
const MUTED := Color("a4b9ca")
const MINT := Color("73e3cd")
const GOLD := Color("ffd28c")

const FONT := 17
const SMALL := 14
const GAP := 4
const PAD := 12
const TARGET := 36
const BAR_HEIGHT := 50
const SCALES := [75,85,100,115,125]
const DEFAULT_SCALE := 85
const SURFACE := "0b1d2bf9"
const EDGE := "304c5e"

# Original line symbols in a common 24-unit grid. Textures are built once.
const PATHS := {
	"Economy":"M3 20H21 M5 16V11H8V16 M11 16V7H14V16 M17 16V3H20V16",
	"Forces":"M4 4H20V13L12 21L4 13Z M8 10L12 7L16 10 M8 14L12 11L16 14",
	"Diplomacy":"M3 5H11V14H3Z M13 10H21V19H13Z M8 11H16V14H8Z",
	"Cycle":"M4 10A8 8 0 0 1 18 6L20 9M20 4V9H15M20 14A8 8 0 0 1 6 18L4 15M4 20V15H9",
	"Intercept":"M5 12A7 7 0 1 0 19 12A7 7 0 1 0 5 12 M2 12H8 M16 12H22 M12 2V8 M12 16V22",
	"Battles":"M3 3L8 5L19 19M21 3L16 5L5 19M3 16L8 21M16 21L21 16",
	"Save":"M4 3H16L21 8V21H4Z M8 3V9H16V3 M8 21V14H17V21",
	"Settings":"M3 6H7M11 6H21M3 12H14M18 12H21M3 18H6M10 18H21M7 4H11V8H7Z M14 10H18V14H14Z M6 16H10V20H6Z",
	"Menu":"M4 6H20M4 12H20M4 18H20",
	"Play":"M7 4L20 12L7 20Z","Pause":"M8 5V19M16 5V19",
	"Hybrid":"M2 8L12 3L22 8L12 13Z M2 12L12 17L22 12 M2 16L12 21L22 16",
	"Political":"M5 21V4M5 5Q9 2 13 5T21 5V14Q17 17 13 14T5 14",
	"Terrain":"M2 19L10 4L15 13L18 9L22 19Z M7 10L10 12L13 10",
	"Provinces":"M3 5L9 3L15 6L21 4V19L15 21L9 18L3 20Z M9 3V18M15 6V21",
	"Control":"M12 22Q-3 4 12 3Q27 4 12 22Z M9 10L11 12L15 8",
	"Roads":"M3 21L9 3M21 21L15 3M12 4V7M12 10V13M12 17V20",
	"Resources":"M3 9L7 4H17L21 9L12 21Z M3 9H21 M12 21L9 9L12 4L15 9Z",
	"Supply":"M3 7L12 3L21 7V17L12 21L3 17Z M3 7L12 11L21 7 M12 11V21M8 5L16 9V13",
	"World":"M3 12A9 9 0 1 0 21 12A9 9 0 1 0 3 12M3 12H21M12 3Q4 12 12 21Q20 12 12 3",
	"Expand":"M8 5L15 12L8 19","Collapse":"M16 5L9 12L16 19"
}
static var icons := {}

static func icon(key: String) -> Texture2D:
	if not icons.has(key):
		var image := Image.new()
		var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24"><path d="%s" fill="none" stroke="white" stroke-width="2" stroke-linejoin="round" stroke-linecap="round"/></svg>' % PATHS[key]
		var error := image.load_svg_from_string(svg,20./24.)
		assert(error==OK)
		icons[key] = ImageTexture.create_from_image(image)
	return icons[key]

static func nav(parent: Control, key: String, tip: String, action: Callable, title := "") -> Button:
	var b := button(parent,title,action,tip)
	b.theme_type_variation = "CommandButton"
	b.custom_minimum_size = Vector2.ONE*TARGET
	if key:
		b.icon = icon(key)
	return b

static func card(parent: Control) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = "CommandCard"
	parent.add_child(p)
	return p

# Counter 720p canvas stretch through 1080p without altering map input.
static func fit_surface(surface: Control, host: Control, percent: int) -> void:
	var window := host.get_window()
	var stretch := clampf(minf(window.size.x/host.size.x,window.size.y/host.size.y),1.,1.5)
	surface.scale = Vector2.ONE*(percent*.01/stretch)
	surface.size = host.size/surface.scale

static func scale_percent(cfg: ConfigFile) -> int:
	var value := int(cfg.get_value("display","strategic_scale",DEFAULT_SCALE))
	return value if value in SCALES else DEFAULT_SCALE

static func scale_menu(parent: Control, cfg: ConfigFile, change: Callable) -> OptionButton:
	var menu := OptionButton.new()
	for value in SCALES:
		menu.add_item("Strategic UI scale    /    %d%%" % value,value)
	menu.select(SCALES.find(scale_percent(cfg)))
	menu.item_selected.connect(func(i): change.call(SCALES[i]))
	menu.visibility_changed.connect(func(): menu.select(SCALES.find(scale_percent(cfg))))
	parent.add_child(menu)
	return menu

static func box(fill: String, padding := 8, line := "") -> StyleBoxFlat:
	var skin := StyleBoxFlat.new()
	skin.bg_color = Color(fill)
	skin.set_content_margin_all(padding)
	skin.set_corner_radius_all(4)
	if line:
		skin.set_border_width_all(1)
		skin.border_color = Color(line)
	return skin

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 15
	t.set_color("font_color","Label",PALE)
	t.set_stylebox("panel","PanelContainer",box("0c1c2bf9",10,"304558"))
	for type in ["Button","OptionButton"]:
		for key in ["normal","hover","pressed","hover_pressed","disabled"]:
			var bg: String = {"normal":"172c3d","hover":"284960","pressed":"185252","hover_pressed":"226366","disabled":"111f2b"}[key]
			var skin := box(bg,7,"418d89" if "pressed" in key else "")
			skin.content_margin_left = 11
			skin.content_margin_right = 11
			t.set_stylebox(key,type,skin)
		t.set_color("font_color",type,PALE)
		t.set_color("font_pressed_color",type,MINT)
		t.set_color("font_disabled_color",type,Color("8093a4"))
	t.set_stylebox("normal","LineEdit",box("07131f",9,"395269"))
	t.set_stylebox("panel","TooltipPanel",box("081622",10,"446172"))
	t.set_color("font_color","TooltipLabel",PALE)
	t.set_type_variation("CommandButton","Button")
	t.set_type_variation("CommandCard","PanelContainer")
	t.set_stylebox("panel","CommandCard",box(SURFACE,GAP,EDGE))
	t.set_font_size("font_size","CommandButton",FONT)
	t.set_constant("icon_max_width","CommandButton",20)
	t.set_constant("h_separation","CommandButton",6)
	t.set_color("icon_normal_color","CommandButton",Color("b5cfdc"))
	t.set_color("icon_hover_color","CommandButton",MINT)
	t.set_color("icon_pressed_color","CommandButton",MINT)
	t.set_color("icon_disabled_color","CommandButton",Color("607080"))
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style := t.get_stylebox(state,"Button").duplicate() as StyleBoxFlat
		style.set_content_margin_all(GAP)
		style.content_margin_left = 7
		style.content_margin_right = 7
		t.set_stylebox(state,"CommandButton",style)
	t.set_font_size("font_size","TooltipLabel",SMALL)
	return t

static func label(parent: Control, title: String, pixels := SMALL, color := PALE) -> Label:
	var l := Label.new()
	l.text = title
	l.add_theme_font_size_override("font_size",pixels)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

static func row(parent: Control, gap := 6) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation",gap)
	parent.add_child(r)
	return r

static func stack(parent: Control, gap := 7) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation",gap)
	parent.add_child(v)
	return v

static func panel(parent: Control, color := "142939", padding := 10) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel",box(color,padding))
	parent.add_child(p)
	return p

static func button(parent: Control, title: String, action: Callable, tip := "") -> Button:
	var b := Button.new()
	b.text = title
	b.tooltip_text = tip
	b.pressed.connect(action)
	b.custom_minimum_size.y = 32
	b.focus_mode = Control.FOCUS_CLICK
	parent.add_child(b)
	return b

static func expand(c: Control) -> void:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL

static func number(n: int) -> String:
	var s := str(absi(n))
	for i in range(s.length()-3,0,-3):
		s = s.insert(i,",")
	return ("-" if n<0 else "")+s

static func badge(parent: Control, id: String, width := 42) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(width,roundi(width*.6))
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.clip_contents = true
	parent.add_child(c)
	c.draw.connect(draw_badge.bind(c,id))
	return c

static func draw_badge(c: Control, id: String) -> void:
	var w := c.size.x
	var h := c.size.y
	var white := Color("f4f2ed")
	var red := Color("d04854")
	var blue := Color("203f74")
	if id=="meridian":
		var p := c.size*.5
		c.draw_arc(p,h*.43,0,TAU,48,MINT,1.4,true)
		for i in 4:
			var dir := Vector2.UP.rotated(i*PI*.5)
			c.draw_colored_polygon(PackedVector2Array([p+dir*h*.5,p+dir.orthogonal()*h*.12,p-dir.orthogonal()*h*.12]),GOLD if i==0 else MINT)
		return
	c.draw_rect(Rect2(Vector2.ZERO,c.size),white)
	match id:
		"usa":
			for i in 7:
				c.draw_rect(Rect2(0,i*2*h/13.,w,h/13.),red)
			c.draw_rect(Rect2(0,0,w*.43,h*7/13.),blue)
			for y in 9:
				for x in 6-y%2:
					c.draw_circle(Vector2((x+1.+.5*(y%2))*w*.061,(y+1)*h*.054),w*.009,white)
		"gbr":
			c.draw_rect(Rect2(Vector2.ZERO,c.size),blue)
			for color in [white,red]:
				var k := 1. if color==white else .55
				c.draw_line(Vector2.ZERO,c.size,color,h*.18*k,true)
				c.draw_line(Vector2(0,h),Vector2(w,0),color,h*.18*k,true)
				c.draw_line(Vector2(w*.5,0),Vector2(w*.5,h),color,h*.34*k)
				c.draw_line(Vector2(0,h*.5),Vector2(w,h*.5),color,h*.34*k)
		"fra":
			c.draw_rect(Rect2(0,0,w/3.,h),blue)
			c.draw_rect(Rect2(2*w/3.,0,w/3.,h),red)
		_:
			c.draw_rect(Rect2(Vector2.ZERO,c.size),INK)
			c.draw_string(ThemeDB.fallback_font,Vector2(0,h*.7),id.to_upper(),HORIZONTAL_ALIGNMENT_CENTER,w,13,MINT)
