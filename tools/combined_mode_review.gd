extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ARM := preload("res://src/tactical/arm_view.gd")

func _initialize() -> void:
	run.call_deferred()

func fail(reason: String) -> void:
	printerr("Combined mode review: ",reason)
	quit(2)

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var dry := "--mode-review-dry" in args
	if "--combined-mode-review" not in args or dry!=(DisplayServer.get_name()=="headless") or not ARM.available():
		fail("Use the isolated launcher with the local detailed arms and operators.")
		return
	var field = FIELD.instantiate()
	field.map_size="small"
	field.map_seed=81210
	field.map_biome="temperate"
	field.strategic_region_metadata=""
	root.add_child(field)
	current_scene=field
	var available: Array[TacticalUnit] = []
	for unit: TacticalUnit in field.units:
		if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0 and unit.presentation and unit.presentation.motion:
			available.append(unit)
		if available.size()==3:
			break
	if available.size()!=3:
		fail("Detailed starting squad unavailable. No fallback substitutes.")
		return
	field.hud.select_group(available)
	field.feedback="Squad selected. Right-click to review Move feedback. V switches mode."
	if not dry:
		return
	field.set_process(false)
	field.set_physics_process(false)
	var selection: Array = field.selected.duplicate()
	var kit: Dictionary = available[0].kit.snapshot()
	var camera: Transform3D = field.camera.global_transform
	field.orders.toggle()
	if field.orders.actor!=selection[0] or not field.orders.view is ARM or field.orders.view.assembly==null:
		fail("Could not enter detailed first person with the lead selected unit.")
		return
	field.orders.leave()
	if field.orders.actor or field.selected!=selection or kit!=available[0].kit.snapshot() or not camera.is_equal_approx(field.camera.global_transform):
		fail("Returning to RTS must restore the same ordered selection and camera without changing the unit's kit.")
		return
	print("Combined mode review detected 3 detailed units; restored RTS selection, camera and unit state.")
	field.queue_free()
	await process_frame
	quit(0)