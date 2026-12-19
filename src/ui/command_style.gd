extends RefCounted
## Shared campaign chrome, independent of the tactical HUD.
const INK := Color("091723")
const PALE := Color("ecf3f7")
const MUTED := Color("a4b9ca")
const MINT := Color("73e3cd")
const GOLD := Color("ffd28c")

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
	return t

static func label(parent: Control, title: String, pixels := 14, color := PALE) -> Label:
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
