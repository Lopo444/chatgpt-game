extends PanelContainer
## Read-only reports. Controls dispatch into the existing campaign screens.
const UI = preload("res://src/ui/command_style.gd")
var ui
var game
var view
var country := ""
var area := ""
var title := ""
var collapsed := {}
var body: VBoxContainer
var scroll: ScrollContainer
var last := ""
var types := {}

func setup(owner_ui) -> void:
	ui = owner_ui
	game = ui.game_manager
	view = ui.map_view
	ui.chrome.add_child(self)
	offset_left = 12
	offset_right = 336
	offset_top = UI.BAR_HEIGHT+UI.PAD
	offset_bottom = 600
	add_theme_stylebox_override("panel",UI.box("091a29fa",13,"476175"))
	var frame := UI.stack(self,9)
	var top := UI.row(frame)
	var report := UI.label(top,"FIELD INTELLIGENCE",12,UI.MINT)
	UI.expand(report)
	UI.button(top,"Close",hide,"Close report and keep map selection")
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	frame.add_child(scroll)
	var content := MarginContainer.new()
	content.add_theme_constant_override("margin_right",7)
	scroll.add_child(content)
	UI.expand(content)
	body = UI.stack(content)
	UI.expand(body)
	var nav := UI.row(frame)
	var econ := UI.button(nav,"Economy",ui._on_economy_pressed,"Controlled country   /   stock, construction and production")
	var army := UI.button(nav,"Forces",ui.manage_forces,"Controlled country   /   logistics and command")
	UI.expand(econ)
	UI.expand(army)
	for definition in game.get_available_industry_types():
		types[definition.id] = definition
	hide()

func open_nation() -> void:
	country = game.game_state.selected_country_id
	area = ""
	title = game.world_simulation.get_country_definition(country).name
	reveal()

func inspect(label: String) -> void:
	country = view.location.get("adm0","")
	area = view.location.get("territory_id","")
	title = view.location.get("area_name",label)
	if not country:
		hide()
		return
	reveal()

func reveal() -> void:
	show()
	scroll.scroll_vertical = 0
	last = ""
	refresh()

func fold(key: String) -> void:
	collapsed[key] = not collapsed.get(key,false)
	last = ""
	refresh()

func section(key: String, hint: String) -> bool:
	var off: bool = collapsed.get(key,false)
	var toggle := UI.button(body,("+   " if off else "−   ")+key,fold.bind(key),hint)
	toggle.alignment = HORIZONTAL_ALIGNMENT_LEFT
	toggle.add_theme_color_override("font_color",UI.MINT)
	toggle.add_theme_font_size_override("font_size",13)
	return not off

func pair(name_text: String, value: String, color := UI.PALE) -> void:
	var line := UI.row(body)
	var key := UI.label(line,name_text,14,UI.MUTED)
	UI.expand(key)
	key.clip_text = true
	key.tooltip_text = name_text
	key.mouse_filter = MOUSE_FILTER_PASS
	var v := UI.label(line,value,14,color)
	v.clip_text = true
	v.custom_minimum_size.x = 129
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.mouse_filter = MOUSE_FILTER_PASS
	v.tooltip_text = value

func note(s: String) -> void:
	var l := UI.label(body,s,13,UI.MUTED)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func locate(id: String) -> void:
	var r: Dictionary = view.labels.regions[id]
	var z := minf(view.size.x*.59/maxf(.01,r.span.x),view.size.y*.78/maxf(.01,r.span.y))
	view.focus_point(r.pos-Vector2(160.*ui.chrome.scale.x/clampf(z,18.,view.zoom_max),0),maxf(18.,z))
	view._select_region(view._map_to_screen(r.pos))

func refresh() -> void:
	if not visible or not country:
		return
	var state: GameState = game.game_state
	var key := "%s/%s/%d" % [country,area,int(state.simulation_unix_time/3600)]
	if last==key:
		return
	last = key
	for child in body.get_children():
		body.remove_child(child)
		child.queue_free()
	var head := UI.row(body,10)
	UI.badge(head,country,52)
	var names := UI.stack(head,1)
	UI.expand(names)
	UI.label(names,"REGION   /   "+country.to_upper() if area else "NATIONAL REPORT",11,UI.GOLD)
	var heading := UI.label(names,title,21)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var live: bool = state.economic_state.has(country)
	if area:
		region_report(state,live)
	elif live:
		national_report(state)
	else:
		note("Geographic coverage only. This country has no campaign economy.")
	if live and area:
		UI.button(body,"View "+game.world_simulation.get_country_definition(country).name,open_nation)
	if not live and area:
		note("No national simulation for this territory.")

func national_report(s: GameState) -> void:
	var def: Dictionary = game.world_simulation.get_country_definition(country)
	var e: Dictionary = s.economic_state[country]
	var d: Dictionary = s.depots[country]
	pair("Capital",def.capital)
	pair("Population",UI.number(e.population))
	pair("Treasury","$"+UI.number(e.treasury),UI.GOLD)
	if section("Regional commands","Locate regions with economic records"):
		for id in def.regional_territory_refs:
			var b := UI.button(body,view.labels.regions[id].name+"   ›",locate.bind(id),"Locate and inspect this region")
			b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if section("Economy & forces","Current campaign totals"):
		pair("Employed",UI.number(e.employed_workforce))
		pair("Plants",str(e.industries.size()))
		var people := 0
		for g in s.formations.values():
			if g.owner==country:
				people += int(g.personnel)
		pair("Personnel",UI.number(people))
		pair("Trained reserves",UI.number(d.stock.personnel))
		pair("Depot orders",str(d.queue.size()))
	if section("Foreign relations","Campaign treaties and access"):
		for other in game.get_available_countries():
			if other.id!=country:
				pair(other.name,game.routes.relation(country,other.id).capitalize())
		UI.button(body,"Diplomacy",ui.open_foreign)

func region_report(s: GameState, live: bool) -> void:
	var local: bool = view.labels.regions.has(area)
	var owner: String = game.world_simulation.get_regional_territory_owner(s,area) if local else country
	var controller: String = game.world_simulation.get_regional_territory_controller(s,area) if local else country
	controller = s.occupations.get(area,controller)
	pair("Owner" if local else "Map country",owner.to_upper())
	if local or s.occupations.has(area):
		pair("Control",controller.to_upper(),UI.GOLD if controller!=owner else UI.MINT)
	var towns := PackedStringArray()
	for city in view.labels.cities:
		if city.area==area:
			towns.append(city.name)
	if towns:
		note("Cities    "+", ".join(towns))
	if local and section("Industry   /   hourly output","Actual production by reporting region in goods per hour"):
		var jobs := 0
		for e in s.economic_state.values():
			for plant in e.industries.values():
				if plant.get("region_id","")!=area:
					continue
				var outputs: Array = types[plant.type_id].outputs
				var name_text: String = game.get_economic_good_definition(outputs[0].good_id).name if outputs.size()==1 else types[plant.type_id].name
				pair(name_text,String.num(plant.get("production_rate_milli",0)/1000.,2)+" / h",UI.GOLD if plant.type_id in view.labels.RAW else UI.PALE)
				jobs += int(plant.get("allocated_workforce",0))
		pair("Allocated workers",UI.number(jobs))
	elif not local and live:
		note("No regional production records. National stocks are available in Economy.")
	if section("Local formations","Deployed groups at their current campaign coordinates"):
		var found := false
		for id in s.formations:
			var f: Dictionary = s.formations[id]
			if not f.origin or f.personnel<=0:
				continue
			var p := GameState.Forces.position(f,s.simulation_unix_time)
			if game.world_simulation.subdivision_at(p).get("territory_id")==area:
				pair(GameState.Command.title(s,id),"%s   %s" % [f.owner.to_upper(),UI.number(f.personnel)])
				found = true
		if not found:
			note("No deployed formations in this region.")
