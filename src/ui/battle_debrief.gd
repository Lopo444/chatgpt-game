extends PopupPanel
## Read-only view of the saved engagement summary; does not settle the battle.
const UI = preload("res://src/ui/command_style.gd")
const FirstBattle = preload("res://src/tactical/first_battle.gd")
var content: VBoxContainer

func _ready() -> void:
	title = "Battle debrief"
	add_theme_stylebox_override("panel",UI.box("0c1e2c",20,UI.EDGE))
	var inset := MarginContainer.new()
	add_child(inset)
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.offset_left = 20
	inset.offset_top = 20
	inset.offset_right = -20
	inset.offset_bottom = -20
	content = UI.stack(inset,9)

func open(result: Dictionary, display_name: Callable) -> void:
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	var is_first := FirstBattle.applies(result)
	var site := FirstBattle.TITLE if is_first else str(result.site.name)
	UI.label(content,site.to_upper()+"   /   DEBRIEF",20,UI.MINT)
	var participants: Array = result.participants
	var winner: int = int(result.winner)
	var outcome := "Draw" if winner<0 else str(display_name.call(participants[winner]))+" won"
	if result.withdrawn:
		outcome += "  /  Friendly withdrawal"
	elif result.get("red_withdrawn",false):
		outcome += "  /  Opposing withdrawal"
	UI.label(content,outcome,17)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	var rows := UI.stack(scroll,9)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index in participants.size():
		var loss: Dictionary = result.losses[index]
		var card := UI.stack(UI.panel(rows,"142b3b",10),4)
		UI.label(card,str(display_name.call(participants[index])),15,UI.MINT)
		var items: Dictionary = loss.get("equipment",{}) if loss.get("equipment",{}) is Dictionary else {}
		var parts := PackedStringArray()
		var keys := items.keys()
		keys.sort()
		for item in keys:
			parts.append("%d × %s" % [int(items[item]),str(item).replace("_"," ").replace("rifle squad","squad kit")])
		var detail := UI.label(card,"%d personnel lost   /   Equipment: %s" % [int(loss.personnel),", ".join(parts) if not parts.is_empty() else "none recorded"],14)
		detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var footer := UI.label(content,"Losses are already applied. Surviving formations and their equipment carry forward to the campaign.",14,UI.MUTED)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UI.button(content,"Return to Earth",hide)
	popup_centered(Vector2i(570,420))
