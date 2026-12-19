extends Control
## Standalone style specimen. No campaign, Earth resources or saved preferences.
const UI = preload("res://src/ui/command_style.gd")
var surface := Control.new()
var bar := preload("res://src/ui/command_bar.gd").new()
var dock := preload("res://src/ui/map_dock.gd").new()
var percent := UI.DEFAULT_SCALE

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		get_window().size = Vector2i(1280,720)
	theme = UI.theme()
	var backdrop := ColorRect.new()
	backdrop.color = UI.INK
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(surface)
	surface.add_child(bar)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	bar.build()
	bar.set_nation("usa","United States",100000,100,340000000,0)
	bar.date.text = "2025-01-01 00:00"
	bar.clock(true,1)
	surface.add_child(dock)
	dock.build()
	dock.selected.connect(dock.activate)
	dock.world.connect(dock.activate.bind(0))
	var card := UI.card(surface)
	card.position = Vector2(UI.PAD,UI.BAR_HEIGHT+UI.PAD)
	var body := UI.stack(card,UI.PAD)
	UI.label(body,"COMMAND PREVIEW",UI.SMALL,UI.MINT)
	UI.label(body,"National report",22)
	var sample := UI.label(body,"Select a command to preview",UI.FONT,UI.GOLD)
	bar.command.connect(func(key): sample.text = key)
	UI.scale_menu(body,ConfigFile.new(),func(value):
		percent = value
		arrange())
	get_viewport().size_changed.connect(arrange)
	arrange()
	verify.call_deferred()

func arrange() -> void:
	UI.fit_surface(surface,self,percent)
	bar.adapt()

func verify() -> void:
	for i in 4:
		await get_tree().process_frame
	assert(bar.size.x<=surface.size.x+1 and bar.size.y==UI.BAR_HEIGHT)
	assert(dock.buttons.size()==9 and dock.position.y>bar.size.y)
	print("Command preview ready ",bar.size," ",dock.get_rect())
