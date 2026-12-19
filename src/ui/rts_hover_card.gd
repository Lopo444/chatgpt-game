extends PanelContainer
## One pointer-transparent hover card per tactical viewport.
const Deck = preload("res://src/ui/rts_hud_palette.gd")
const DELAY := .28
var anchor_button: Button
var caption := Label.new()
var description := Label.new()
var elapsed := 0.

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 40
	add_theme_stylebox_override("panel",Deck.panel(Color("151912f7")))
	var text_column := VBoxContainer.new()
	text_column.add_theme_constant_override("separation",2)
	text_column.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(text_column)
	for label in [caption,description]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		text_column.add_child(label)
	caption.add_theme_font_size_override("font_size",14)
	caption.add_theme_color_override("font_color",Deck.TEXT)
	description.add_theme_font_size_override("font_size",12)
	description.add_theme_color_override("font_color",Deck.MUTED)
	hide()
	set_process(false)

func attach(button: Button, title: String, hint: String) -> void:
	set_copy(button,title,hint)
	button.mouse_entered.connect(begin.bind(button))
	button.mouse_exited.connect(end.bind(button))
	button.pressed.connect(end.bind(button))
	button.tree_exiting.connect(end.bind(button))

func set_copy(button: Button, title: String, hint: String) -> void:
	button.set_meta("hud_tip_title",title)
	button.set_meta("hud_tip_hint",hint)
	if visible and anchor_button==button:
		update_text()

func begin(button: Button) -> void:
	if not is_instance_valid(button) or not button.is_visible_in_tree():
		return
	if anchor_button==button:
		return
	anchor_button = button
	elapsed = 0.
	hide()
	set_process(true)

func end(button: Button) -> void:
	if anchor_button==button:
		dismiss()

func dismiss() -> void:
	anchor_button = null
	hide()
	set_process(false)

func _process(dt: float) -> void:
	if not is_instance_valid(anchor_button) or not anchor_button.is_visible_in_tree():
		dismiss()
		return
	elapsed += dt
	if elapsed<DELAY:
		return
	if not visible:
		update_text()
		show()
	var area := get_viewport_rect()
	var anchor := anchor_button.get_global_rect()
	var card := get_combined_minimum_size()
	size = card
	var centered := anchor.get_center().x-card.x*.5
	var above := anchor.position.y-card.y-7.
	var y := above if above>=area.position.y+6. else anchor.end.y+7.
	global_position = Vector2(
		clampf(centered,area.position.x+6.,maxf(area.position.x+6.,area.end.x-card.x-6.)),
		clampf(y,area.position.y+6.,maxf(area.position.y+6.,area.end.y-card.y-6.)))

func update_text() -> void:
	caption.text = str(anchor_button.get_meta("hud_tip_title",""))
	description.text = str(anchor_button.get_meta("hud_tip_hint",""))
	description.visible = not description.text.is_empty()
