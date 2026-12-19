extends Control
## Draw in screen space, outside the ID-atlas shader. Geographic sources are
## cached once and only visible, non-overlapping labels are typeset.
const UI = preload("res://src/ui/command_style.gd")
const RAW := {"iron_mine":"Fe","coal_mine":"Coal","oil_extraction":"Oil","farm":"Food"}
const MAJOR := ["usa","can","bra","arg","rus","chn","ind","aus","zaf","mex","kaz","dza","sau","cod","egy","grl","idn"]
var view
var cities := []
var nations := []
var regions := {}
var symbols := []
var used := []
var font := ThemeDB.fallback_font
var drawn_center: Vector2
var drawn_zoom: float
var hover := ""

func setup(map) -> void:
	view = map
	mouse_filter = MOUSE_FILTER_IGNORE
	if map.operations:
		# Put names and output above boundaries but below the floating order card.
		map.operations.add_child(self)
		map.operations.move_child(self,0)
	else:
		map.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var capitals := {}
	for c in map.world_simulation.get_available_country_definitions():
		capitals[c.capital] = true
	for entry in JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/major_cities.json")).cities:
		var pos := Vector2(entry.lon,entry.lat)
		var area: Dictionary = map.world_simulation.subdivision_at(pos)
		cities.append({"pos":pos,"name":entry.name,"capital":capitals.has(entry.name),"area":area.get("territory_id",""),"id":entry.country.to_lower()})
	cities.sort_custom(func(a,b): return a.capital and not b.capital)
	var names: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/country_lookup.json")).countries
	var focus: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/world/country_focus.json"))
	for key in focus:
		if not names.has(key):
			continue
		var id: String = names[key].id.to_lower()
		if id=="-99":
			continue
		nations.append({"id":id,"name":"United States" if id=="usa" else names[key].name,"pos":Vector2(focus[key].lon,focus[key].lat)})
	for id in map.world_simulation.get_regional_territory_ids():
		var region: Dictionary = map.world_simulation.get_regional_territory_definition(id)
		var ids: Array[String] = [id]
		var bounds: Rect2 = map._get_subdivision_bounds(ids)
		var anchor := bounds.get_center()
		# A bounding-box midpoint can be outside a coastal or concave state.
		for i in 25:
			if map.world_simulation.subdivision_at(anchor).get("territory_id")==id and map.atlas.countries[map.atlas.code_at(anchor.x,anchor.y)].id==region.country_id:
				break
			anchor = bounds.position+bounds.size*Vector2((i%5+.5)/5.,(i/5+.5)/5.)
		regions[id] = {"name":region.display_name,"pos":anchor,"span":bounds.size,"id":region.country_id}

func pick(at: Vector2) -> Dictionary:
	if drawn_center!=view.camera_offset or drawn_zoom!=view.zoom:
		return {}
	for s in symbols:
		if s.rect.has_point(at):
			return s
	return {}

func fits(r: Rect2) -> bool:
	if not Rect2(Vector2.ZERO,size).encloses(r):
		return false
	for other in used:
		if r.intersects(other):
			return false
	used.append(r.grow(3.))
	return true

func lettering(at: Vector2, title: String, px: int, color: Color) -> void:
	draw_string_outline(font,at,title,0,-1,px,4,Color("06121fe6"))
	draw_string(font,at,title,0,-1,px,color)

func caption(at: Vector2, title: String, px: int, color: Color) -> void:
	var w := font.get_string_size(title,0,-1,px).x
	var r := Rect2(at-Vector2(w*.5,px*.65),Vector2(w,px*1.3))
	for shift in [0,-px*1.6,px*1.6]:
		var candidate := Rect2(r.position+Vector2(0,shift),r.size)
		if fits(candidate):
			lettering(candidate.position+Vector2(0,px),title,px,color)
			break

func production() -> void:
	var totals := {}
	for economy in view.game_state.economic_state.values():
		for plant in economy.industries.values():
			var area: String = plant.get("region_id","")
			if not regions.has(area) or (view.overlay=="Resources" and not RAW.has(plant.type_id)):
				continue
			if not totals.has(area):
				totals[area] = {}
			var key: String = RAW[plant.type_id] if view.overlay=="Resources" else "Plants"
			totals[area][key] = totals[area].get(key,0)+(plant.get("production_rate_milli",0) if view.overlay=="Resources" else 1)
	for area in totals:
		var region = regions[area]
		var p: Vector2 = view._map_to_screen(region.pos)
		var lines := PackedStringArray()
		for key in totals[area]:
			lines.append("%s  %s" % [key,str(totals[area][key]) if key=="Plants" else String.num(totals[area][key]/1000.,2)])
		var title := "   ".join(lines)
		var w := maxf(font.get_string_size(title,0,-1,13).x,font.get_string_size(region.name,0,-1,12).x)+20.
		for offset in [Vector2(9,-47),Vector2(-w-9,5),Vector2(9,6),Vector2(-w-9,-47),Vector2(9,52)]:
			var r := Rect2(p+offset,Vector2(w,42))
			if not fits(r):
				continue
			draw_line(p,r.get_center(),UI.GOLD,1.5,true)
			draw_circle(p,4,UI.GOLD)
			draw_rect(r,UI.INK)
			draw_rect(Rect2(r.position,Vector2(3,42)),UI.GOLD)
			draw_string(font,r.position+Vector2(10,16),region.name,0,-1,12,UI.MUTED)
			draw_string(font,r.position+Vector2(10,33),title,0,-1,13,UI.GOLD)
			symbols.append({"rect":r,"pos":region.pos,"name":region.name,"tip":region.name+"  /  "+title+"\nOpen region report"})
			break

func _draw() -> void:
	used.clear()
	symbols.clear()
	if view.map_mode!=0 or not view.game_state:
		return
	drawn_center = view.camera_offset
	drawn_zoom = view.zoom
	var z: float = view.zoom
	if view.operations:
		for g in view.game_state.formations.values():
			if g.origin and g.personnel>0:
				var point: Vector2 = view._map_to_screen(GameState.Forces.position(g,view.game_state.simulation_unix_time))
				used.append(Rect2(point-Vector2(18,35),Vector2(38,54)))
	var frame := Rect2(Vector2.ZERO,size)
	for city in cities:
		var dot: Vector2 = view._map_to_screen(city.pos)
		if frame.has_point(dot):
			var radius := 6 if city.capital else 3
			used.append(Rect2(dot-Vector2.ONE*radius,Vector2.ONE*radius*2))
	if view.overlay in ["Resources","Economy"]:
		production()
	for city in cities:
		var p: Vector2 = view._map_to_screen(city.pos)
		if not frame.has_point(p):
			continue
		var capital: bool = city.capital
		var active: bool = hover==city.name or view.location.get("city","")==city.name
		var color := UI.GOLD if capital else UI.PALE
		if active:
			draw_circle(p,10,UI.MINT,false,2,true)
		draw_circle(p,6 if capital else 3.8,UI.INK)
		draw_circle(p,4 if capital else 2.3,color)
		if capital:
			draw_arc(p,7,0,TAU,18,color,1.4,true)
		var px := 15 if capital or z>=42 else 13
		var tip: String = city.name+("   /   Capital" if capital else "   /   City")+"\n%.2f°, %.2f°" % [city.pos.y,city.pos.x]
		var hit := Rect2(p-Vector2(6,6),Vector2(12,12))
		if capital or active or z>=9:
			var w := font.get_string_size(city.name,0,-1,px).x
			for off in [Vector2(10,-11),Vector2(-w-10,-11),Vector2(-w*.5,11),Vector2(-w*.5,-33),Vector2(14,5),Vector2(-w-14,-25)]:
				var r := Rect2(p+off,Vector2(w,21))
				if not fits(r):
					continue
				lettering(r.position+Vector2(0,16),city.name,px,UI.MINT if active else color)
				symbols.append({"rect":r,"pos":city.pos,"name":city.name,"city":true,"tip":tip})
				break
		symbols.push_front({"rect":hit,"pos":city.pos,"name":city.name,"city":true,"tip":tip})
	if z<52:
		for c in nations:
			if z<8 and c.id not in MAJOR:
				continue
			var p: Vector2 = view._map_to_screen(c.pos)
			if frame.has_point(p):
				caption(p,c.name.to_upper(),clampi(roundi(11+z*.45),12,20),Color("edf1eadf"))
	if z>=18:
		for region in regions.values():
			caption(view._map_to_screen(region.pos),region.name.to_upper(),14,UI.GOLD)
