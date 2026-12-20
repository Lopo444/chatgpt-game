extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ARM := preload("res://src/tactical/arm_view.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var dry := "--stride-walkthrough-dry-run" in args
	if "--stride-walkthrough" not in args or dry!=(DisplayServer.get_name()=="headless") or not ARM.available():
		printerr("First-person review requires its local detailed assets and explicit launcher.")
		quit(2)
		return
	var field = FIELD.instantiate()
	field.map_size="small"
	field.map_seed=81210
	field.map_biome="temperate"
	field.strategic_region_metadata=""
	root.add_child(field)
	current_scene=field
	var unit: TacticalUnit
	for candidate: TacticalUnit in field.units:
		if candidate.team==0 and candidate.kind=="infantry" and candidate.deployed() and candidate.shelter<0:
			unit=candidate
			break
	if not unit or not unit.presentation or not unit.presentation.motion:
		printerr("The detailed operator is unavailable. This launcher will not substitute the simple model.")
		quit(2)
		return
	field.hud.select_all(unit)
	field.orders.toggle()
	if not (field.orders.view is ARM):
		printerr("Detailed arms did not bind at the actual first-person entry point.")
		quit(2)
		return
	field.feedback="First-person movement review: try walking, strafing, and stopping. V returns to RTS."
	print("First-person stride review ready: detailed operator and detailed hands. Pilot=",is_instance_valid(field.orders.view.stride))
	if dry:
		field.orders.leave()
		field.queue_free()
		await process_frame
		quit(0)