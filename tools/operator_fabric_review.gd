extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const FINISH := preload("res://src/tactical/operator_fabric_finish.gd")
var field
var anchor: TacticalUnit
var overview := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var dry := "--operator-fabric-review-dry" in args
	if "--operator-fabric-review" not in args or dry!=(DisplayServer.get_name()=="headless"):
		printerr("Use the isolated operator fabric review launcher.")
		quit(2)
		return
	field=FIELD.instantiate()
	field.map_seed=81210
	field.map_size="small"
	field.strategic_region_metadata=""
	root.add_child(field)
	current_scene=field
	field.set_process(false)
	field.set_physics_process(false)
	field.hud.hide()
	for unit: TacticalUnit in field.units:
		if unit.team==0 and unit.deployed() and unit.presentation and unit.presentation.motion:
			anchor=unit
			break
	if not anchor or (FINISH.FLAG in args and FINISH.cache.size()!=2):
		printerr("Exact detailed operator and required surfaces are unavailable; no simplified substitution.")
		quit(2)
		return
	place_camera()
	print("Operator fabric review ready: detailed textures, close and overhead, pilot=",FINISH.FLAG in args)
	if dry:
		field.queue_free()
		await process_frame
		quit(0)
		return
	var layer := CanvasLayer.new()
	field.add_child(layer)
	var captions := Label.new()
	captions.position=Vector2(24.,24.)
	captions.add_theme_color_override("font_shadow_color",Color.BLACK)
	captions.text=("PILOT" if FINISH.FLAG in args else "STOCK")+"   |   Tab: switch distance   •   Esc: close"
	layer.add_child(captions)
	root.window_input.connect(_input)

func _input(event: InputEvent) -> void:
	if not is_instance_valid(anchor) or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode==KEY_ESCAPE:
		quit(0)
	elif event.keycode==KEY_TAB:
		overview=not overview
		place_camera()

func place_camera() -> void:
	var point := anchor.global_position
	var position := point+Vector3(3.8,2.05,-4.3)
	if overview:
		position=point+Vector3(8.,17.,-11.)
	field.camera.global_position=position
	field.camera.look_at(point+Vector3.UP*1.05)
	field.camera.make_current()