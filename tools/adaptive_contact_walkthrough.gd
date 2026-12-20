extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const TERRAIN := preload("res://tests/terrain_fixture.gd")
const ADAPTIVE := preload("res://src/tactical/adaptive_foot_contact.gd")
const DT := 1./60.
var field
var walker: TacticalUnit
var center := Vector3.ZERO
var tick_index := 0
var overhead := false
var dry := false

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	dry="--contact-walkthrough-dry" in args
	if "--contact-walkthrough" not in args or dry!=(DisplayServer.get_name()=="headless"):
		printerr("Use the isolated contact review launcher.")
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
		if unit.team==0 and unit.kind=="infantry" and unit.presentation and unit.presentation.motion and unit.deployed():
			walker=unit
			break
	if not walker:
		printerr("Local detailed movement rig is required. No fallback is used.")
		quit(2)
		return
	center=TERRAIN.soil_lane(field)
	field.damage.crater(field,center)
	resume_route()
	var layer := CanvasLayer.new()
	field.add_child(layer)
	var caption := Label.new()
	caption.position=Vector2(24.,24.)
	caption.add_theme_color_override("font_shadow_color",Color.BLACK)
	caption.text=("ADAPTIVE CONTACT" if ADAPTIVE.FLAG in args else "STOCK CONTACT")+"   |   Tab: change view   •   R: replay   •   Esc: close"
	layer.add_child(caption)
	if not dry:
		root.window_input.connect(_input)
	physics_frame.connect(step)

func resume_route() -> void:
	tick_index=0
	walker.position=center-Vector3.RIGHT*4.
	walker.position.y=field.terrain_height_at(walker.position)+.08
	walker.velocity=Vector3.ZERO
	walker.move_goal=center+Vector3.RIGHT*4.
	walker.possessed=true
	walker.presentation.motion.feet.release()
	camera_pose()

func step() -> void:
	if tick_index>=360:
		return
	tick_index+=1
	walker.tick(DT,[],field.navigation.grids.infantry,field.obstacles,field.battlefield_half,field)
	walker.presentation.advance(walker.velocity,DT)
	if dry and tick_index==360:
		var recorded: int = walker.presentation.motion.feet.samples
		var passed: bool = recorded>40 and walker.position.x>center.x+2.
		if passed:
			print("Contact walkthrough verified: detailed rig crossed real terrain; foot samples=",recorded)
		else:
			printerr("Contact walkthrough did not cross using the detailed rig.")
		field.queue_free()
		quit(0 if passed else 2)

func camera_pose() -> void:
	field.camera.global_position=center+(Vector3(3.5,13.,8.5) if overhead else Vector3(-.6,2.9,6.7))
	field.camera.look_at(center+Vector3.UP*.44)
	field.camera.make_current()

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_ESCAPE: quit(0)
		KEY_R: resume_route()
		KEY_TAB:
			overhead=not overhead
			camera_pose()