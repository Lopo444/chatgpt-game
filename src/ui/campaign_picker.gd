extends RefCounted
## The picker reads scenario definitions even after returning from a live save.
const UI = preload("res://src/ui/command_style.gd")
var ui
var map: StrategicMapView
var search := LineEdit.new()
var details: VBoxContainer
var note: Label
var selected := ""
var entries := {}
var start: Button
var openings: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/economic_starting_conditions.json")).countries
var templates: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/formation_templates.json"))

func setup(owner_ui, panel: PanelContainer) -> void:
	ui = owner_ui
	var root: VBoxContainer = panel.get_node("Layout")
	root.get_child(0).hide()
	root.add_theme_constant_override("separation",0)
	panel.add_theme_stylebox_override("panel",UI.box("081520",0))
	var top := UI.row(UI.panel(root,"0c1e2c",13),10)
	UI.badge(top,"meridian",50)
	UI.label(top,"M E R I D I A N",19)
	UI.expand(UI.label(top,"    /    CAMPAIGN SETUP",13,UI.MUTED))
	var first := UI.button(top,"Play first battle",ui._on_first_battle_pressed,"A fresh 10-minute scenario. Your saved campaigns are untouched.")
	first.add_theme_stylebox_override("normal",UI.box("1c6058"))
	first.add_theme_stylebox_override("hover",UI.box("28796e"))
	top.add_child(ui.resume_button)
	ui.resume_button.pressed.connect(func(): ui.game_manager.load_game(ui.latest))
	UI.button(top,"Load game",ui._on_load_game_pressed)
	UI.button(top,"Settings",ui._on_settings_pressed)
	UI.button(top,"Exit",ui._on_exit_pressed)
	var split := UI.row(root,0)
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rail := UI.panel(split,"0c1c29",20)
	rail.custom_minimum_size.x = 344
	var left := UI.stack(rail,9)
	UI.label(left,"Choose a country",25)
	search.placeholder_text = "Search playable countries"
	search.clear_button_enabled = true
	search.text_changed.connect(filter)
	search.text_submitted.connect(submit)
	left.add_child(search)
	for c in ui.game_manager.get_available_countries():
		entries[c.id] = c
		var b := UI.button(left,"                "+c.name,choose.bind(c.id,true),"Preview "+c.name+" on Earth")
		b.custom_minimum_size.y = 46
		b.toggle_mode = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var flag := UI.badge(b,c.id)
		flag.position = Vector2(12,10)
		flag.size = flag.custom_minimum_size
		ui.country_buttons[c.id] = b
	details = UI.stack(UI.panel(left,"122838",14),8)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(gap)
	start = UI.button(left,"Begin campaign   ›",ui._on_new_game_pressed)
	start.custom_minimum_size.y = 47
	start.add_theme_stylebox_override("normal",UI.box("207467"))
	start.add_theme_stylebox_override("hover",UI.box("298676"))
	start.add_theme_font_size_override("font_size",18)
	var right := UI.stack(split,0)
	UI.expand(right)
	map = StrategicMapView.new()
	map.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(map)
	map.configure(ui.game_manager.world_simulation,ui.game_manager.game_state)
	map.set_overlay("Political")
	map.earth_inspected.connect(inspect)
	var bar := UI.row(UI.panel(right,"0a1a28",11))
	note = UI.label(bar,"",14,UI.MUTED)
	UI.expand(note)
	note.clip_text = true
	UI.button(bar,"World",reset)
	choose(ui.game_manager.get_selected_country_id(),false)

func reset() -> void:
	map.set_map_mode(StrategicMapView.MapMode.GLOBAL)
	note.text = "Scroll to zoom   /   Drag to pan   /   Select a campaign country"

func filter(query: String) -> void:
	var any := false
	for id in entries:
		var match_name: bool = (entries[id].name+" "+id).to_lower().contains(query.to_lower().strip_edges())
		ui.country_buttons[id].visible = match_name
		any = any or match_name
	note.text = "Press Enter to locate the first match" if any else "No playable country matches this search."
	if query.is_empty():
		note.text = "Scroll to zoom   /   Drag to pan   /   Click a country"

func submit(_query: String) -> void:
	for id in entries:
		if ui.country_buttons[id].visible:
			choose(id,true)
			search.release_focus()
			return

func inspect(label: String, _pos: Vector2) -> void:
	var id: String = map.location.adm0
	if entries.has(id):
		search.clear()
		filter("")
		choose(id,false)
	else:
		choose(selected,false)
		note.text = label+"   /   Geographic preview only"

func choose(id: String, locate: bool) -> void:
	if not entries.has(id):
		return
	selected = id
	for key in entries:
		ui.country_buttons[key].set_pressed_no_signal(key==id)
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	var c: Dictionary = entries[id]
	UI.label(details,"STARTING POSITION",11,UI.GOLD)
	UI.label(details,c.name,20)
	var people := 0
	for t in templates.values():
		if t.get("initial",true):
			people += int(t.personnel)
	for pair in [["Capital",c.capital],["Population",UI.number(c.starting_population)],["Treasury","$"+UI.number(c.starting_treasury)],["Industry",str(openings[id].starting_industries.size())+" plants"],["Field personnel",UI.number(people)],["Allied",", ".join(ui.game_manager.routes.relations[id].allied).to_upper()],["Hostile",", ".join(ui.game_manager.routes.relations[id].hostile).to_upper()]]:
		var r := UI.row(details)
		UI.expand(UI.label(r,pair[0],14,UI.MUTED))
		UI.label(r,pair[1])
	for code in map.atlas.countries.size():
		if map.atlas.countries[code].id==id:
			map.atlas.material.set_shader_parameter("selected",code)
			break
	if locate:
		for city in map.labels.cities:
			if city.capital and city.id==id:
				map.focus_point(city.pos,10. if id=="usa" else 26.)
	note.text = "Scroll to zoom   /   Drag to pan   /   Gold rings mark campaign capitals"
	map.queue_redraw()
