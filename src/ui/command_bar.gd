extends PanelContainer
## Presentation only. The host owns the commands and all campaign data.
signal command(key: String)
const UI = preload("res://src/ui/command_style.gd")
var buttons := {}
var speeds := {}
var date: Label
var treasury: Label
var readiness: Label
var brand: Label
var country_id := ""
var country_name := ""
var count := 0
var line: HBoxContainer

func action(key: String, tip: String, title := "") -> Button:
	var b := UI.nav(line,key,tip,command.emit.bind(key),title)
	buttons[key] = b
	return b

func build() -> void:
	theme_type_variation = "CommandCard"
	custom_minimum_size.y = UI.BAR_HEIGHT
	line = UI.row(self,UI.GAP)
	UI.badge(line,"meridian",40)
	brand = UI.label(line,"M E R I D I A N  ",UI.SMALL)
	buttons.Country = UI.nav(line,"","National report",command.emit.bind("Country"))
	buttons.Country.add_theme_color_override("font_color",UI.MINT)
	treasury = UI.label(line,"",UI.FONT,UI.GOLD)
	readiness = UI.label(line,"",UI.SMALL,UI.MUTED)
	for item in [treasury,readiness]:
		item.mouse_filter = MOUSE_FILTER_PASS
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UI.expand(item)
	line.add_child(VSeparator.new())
	action("Economy","Economy   /   E")
	action("Forces","Forces and logistics   /   M")
	action("Diplomacy","Diplomacy   /   D")
	action("Cycle","Cycle through formations")
	action("Intercept","Intercept   /   Select one formation")
	action("Battles","Campaign battles")
	line.add_child(VSeparator.new())
	date = UI.label(line,"",UI.FONT,UI.GOLD)
	date.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.expand(date)
	action("Play","Play or pause   /   Space")
	for speed in [1,2,4,8]:
		var b := UI.nav(line,"","%dx campaign speed" % speed,command.emit.bind(str(speed)),"%dx" % speed)
		b.toggle_mode = true
		speeds[speed] = b
	line.add_child(VSeparator.new())
	action("Save","Save campaign")
	action("Settings","Settings and controls")
	action("Menu","Pause menu   /   Esc")
	resized.connect(adapt)

func set_nation(id: String, title: String, money: int, ready: int, population: int, battles: int) -> void:
	country_id = id.to_upper()
	country_name = title
	count = battles
	treasury.text = "$"+UI.number(money)
	treasury.tooltip_text = "Treasury   "+treasury.text
	readiness.text = "Ready %d%%" % ready
	readiness.tooltip_text = "Mean formation readiness   /   Population "+UI.number(population)
	buttons.Country.tooltip_text = title+"   /   National report and regions"
	buttons.Battles.tooltip_text = "Active battles   /   %d" % count
	adapt()

func adapt() -> void:
	# Breakpoints are in scaled control units, independent of map resolution.
	var w := get_parent_control().size.x
	brand.visible = w>=1350
	buttons.Country.text = country_name if w>=1350 else country_id
	for key in ["Economy","Forces","Diplomacy"]:
		buttons[key].text = key if w>=1560 else ""
	buttons.Cycle.text = "Cycle" if w>=1810 else ""
	buttons.Battles.text = ("Battles  " if w>=1560 else "")+str(count)
	buttons.Save.text = "Save" if w>=1810 else ""
	buttons.Intercept.text = ("Enter field" if buttons.Intercept.get_meta("battle",false) else "Intercept") if w>=1350 else ""
	line.add_theme_constant_override("separation",2 if w<1200 else UI.GAP)

func clock(paused: bool, speed: int) -> void:
	buttons.Play.icon = UI.icon("Play" if paused else "Pause")
	buttons.Play.tooltip_text = ("Resume" if paused else "Pause")+"   /   Space"
	for rate in speeds:
		speeds[rate].set_pressed_no_signal(rate==speed)
