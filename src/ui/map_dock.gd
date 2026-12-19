extends PanelContainer
const UI = preload("res://src/ui/command_style.gd")
const LAYERS := {
	"Hybrid":"Relief and borders. Gold rings mark campaign capitals.",
	"Political":"Country colors with the selection in gold.",
	"Terrain":"NASA Blue Marble imagery, February 2004.",
	"Provinces":"Administrative borders at 14 px/degree. Gold marks selection.",
	"Control":"Cyan control and orange occupation at 14 px/degree.",
	"Roads":"Gold roads and blue rivers at 64 px/degree.",
	"Economy":"Plant counts by reporting region. Select a marker for details.",
	"Resources":"Hourly regional output. Fe indicates iron ore.",
	"Supply":"Formation supply. Green indicates available stock and red marks shortages."
}
signal selected(index: int)
signal world
var buttons: Array[Button] = []
var current: Button
var toggle: Button
var modes: HBoxContainer

func build() -> void:
	theme_type_variation = "CommandCard"
	set_anchors_preset(PRESET_BOTTOM_LEFT)
	grow_vertical = GROW_DIRECTION_BEGIN
	var row := UI.row(self,UI.GAP)
	current = UI.nav(row,"Hybrid","",flip)
	modes = UI.row(row,UI.GAP)
	for key in LAYERS:
		var b := UI.nav(modes,key,key+"   /   "+LAYERS[key],selected.emit.bind(buttons.size()))
		b.toggle_mode = true
		buttons.append(b)
	toggle = UI.nav(row,"Collapse","Collapse layers",flip)
	row.add_child(VSeparator.new())
	UI.nav(row,"World","World   /   Reset zoom and center",world.emit)
	activate(0)
	minimum_size_changed.connect(reset_size)
	reset_size()
	position = Vector2(UI.PAD,get_parent_control().size.y-size.y-UI.PAD)

func activate(index: int) -> void:
	var key: String = LAYERS.keys()[index]
	current.text = key
	current.icon = UI.icon(key)
	current.add_theme_color_override("font_color",UI.MINT)
	current.tooltip_text = LAYERS[key]+"\nToggle layer choices   /   Tab cycles layers"
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i==index)

func flip() -> void:
	modes.visible = not modes.visible
	toggle.icon = UI.icon("Collapse" if modes.visible else "Expand")
	toggle.tooltip_text = "Collapse layers" if modes.visible else "Expand layers"
	reset_size()
