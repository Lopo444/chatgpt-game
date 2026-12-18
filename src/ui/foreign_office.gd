extends PanelContainer
var game: GameManager
var map
var country := OptionButton.new()
var report := Label.new()
var notice := Label.new()
var pending := ""
var layout := VBoxContainer.new()
signal closed

func setup(manager: GameManager, view) -> void:
	game = manager
	map = view
	position = Vector2(14,58)
	custom_minimum_size.x = 420
	add_child(layout)
	layout.add_theme_constant_override("separation",10)
	var head := HBoxContainer.new()
	layout.add_child(head)
	var title := Label.new()
	title.text = "FOREIGN AFFAIRS"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color",Color("75e7cf"))
	head.add_child(title)
	button(head,"Return to Earth",func(): closed.emit())
	layout.add_child(country)
	country.item_selected.connect(func(_i): refresh())
	layout.add_child(report)
	var grid := GridContainer.new()
	grid.columns = 2
	layout.add_child(grid)
	for pact in ["allied","access","trade","sanctions","war","peace"]:
		var names := ["Alliance","Military access","Trade agreement","Sanctions","Declare war","Peace"]
		var control := button(grid,names[grid.get_child_count()],propose.bind(pact))
		control.tooltip_text = "Replaces the current bilateral policy. Press twice to confirm."
	layout.add_child(HSeparator.new())
	button(layout,"Locate home staging area",locate.bind(true))
	button(layout,"Locate foreign staging area",locate.bind(false))
	button(layout,"Dispatch selected infantry by air",dispatch)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size = Vector2(380,70)
	notice.add_theme_color_override("font_color",Color("ffcd82"))
	layout.add_child(notice)
	hide()

func button(parent, title: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func open() -> void:
	country.clear()
	var s := game.game_state
	for id in s.countries:
		if id!=s.selected_country_id:
			country.add_item(s.countries[id].name)
			country.set_item_metadata(country.item_count-1,id)
	refresh()
	show()

func other() -> String:
	return country.get_item_metadata(country.selected)

func refresh() -> void:
	pending = ""
	var s := game.game_state
	var e: Dictionary = s.economic_state[other()]
	var pact: String = s.treaties.get(game.routes.pair_key(s.selected_country_id,other()),"No treaty")
	report.text = "%s    /    %s\nPopulation  %.1f M     Treasury  $%d\nIndustry  %d plants     Military access  %s" % [pact.to_upper(),game.routes.relation(s.selected_country_id,other()),e.population/1e6,e.treasury,e.industries.size(),"Yes" if game.routes.access(s.selected_country_id,other()) else "No"]
	notice.text = "Stage a line unit or platoon within 25 km of home HQ. Air transport requires access or declared war, fuel and $100."

func locate(home: bool) -> void:
	map.camera_offset = game.policy.hub(game.game_state.selected_country_id if home else other())
	map.zoom = 60
	map._clamp_camera_offset()
	map.queue_redraw()
	closed.emit()

func dispatch() -> void:
	var id: String = map.operations.selected
	if game.game_state.formations.get(id,{}).get("owner")==game.game_state.selected_country_id and game.policy.lift(game,id,other()):
		notice.text = "Air transport dispatched. Arrival time is shown on Earth."
		map.operations.update_status()
	else:
		notice.text = "Choose idle infantry near home HQ. Check access, funds and fuel."

func propose(pact: String) -> void:
	if pending!=pact:
		pending = pact
		notice.text = "Press again to confirm %s. This replaces the current agreement."%pact
		return
	var accepted := game.negotiate(other(),pact)
	refresh()
	notice.text = "Policy updated." if accepted else "Resolve battles and movement first. End war before signing another agreement."
