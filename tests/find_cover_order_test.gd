extends SceneTree

const RANGE := 22.0
const INFANTRY_GAP := 5.0

func _initialize() -> void:
	run.call_deferred()

func fail(message: String) -> void:
	printerr(message)
	quit(1)

func run() -> void:
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	f.map_seed = 442217
	root.add_child(f)
	f.set_physics_process(false)
	var button := f.hud.commands.get_node_or_null("FindCover") as Button
	if button == null or button.icon == null:
		fail("Find Cover control not present")
		return
	var actors: Array[TacticalUnit] = []
	for peer: TacticalUnit in f.units:
		if peer.kind=="infantry" and peer.deployed() and peer.team==0 and not peer.seated:
			actors.append(peer)
			if actors.size()==2:
				break
	if actors.size()!=2:
		fail("Missing ordinary friendly infantry")
		return
	f.hud.select_group(actors)
	var a := actors[0]
	var b := actors[1]
	var before := [a.move_goal, b.move_goal, a.intent, b.intent, a.path.duplicate(), b.path.duplicate()]
	var features: Array[Dictionary] = f.terrain_services.cover_features.duplicate()
	f.terrain_services.cover_features.clear()
	button.pressed.emit()
	if before != [a.move_goal, b.move_goal, a.intent, b.intent, a.path, b.path] or not f.feedback.begins_with("Find Cover / No"):
		fail("No cover should preserve both existing orders")
		return
	f.terrain_services.cover_features.assign(features)
	var found := false
	for feature: Dictionary in features:
		var center: Vector3 = feature.position
		for n in 8:
			var from_a: Vector3 = center+Vector3.RIGHT.rotated(Vector3.UP,TAU*n/8.)*14.
			var from_b: Vector3 = center+Vector3.RIGHT.rotated(Vector3.UP,TAU*(n+2)/8.)*14.
			from_a.y = f.terrain_height_at(from_a)+.08
			from_b.y = f.terrain_height_at(from_b)+.08
			a.global_position = from_a
			b.global_position = from_b
			for unit in actors:
				unit.order_move([])
				unit.move_goal = unit.position
				unit.intent = Vector3.INF
				unit.task = "Direct"
			button.pressed.emit()
			if a.task=="Find Cover" and b.task=="Find Cover" and f.feedback=="Find Cover / 2 assigned":
				found = true
				break
		if found:
			break
	if not found:
		fail("Two units could not find independently reachable cover")
		return
	var nav = f.navigation
	var grid: AStarGrid2D = nav.grids.infantry
	for u in actors:
		var goal := u.intent
		if u.attack_move or u.path.is_empty() or not goal.is_finite() or u.path[-1]!=goal or 				grid.is_point_solid(nav.to_cell(goal)) or Vector2(u.position.x-goal.x,u.position.z-goal.z).length()>RANGE:
			fail("Cover command assigned an invalid destination")
			return
	if Vector2(a.intent.x-b.intent.x,a.intent.z-b.intent.z).length()<INFANTRY_GAP:
		fail("Two infantry were assigned the same space")
		return
	var one := a.intent
	var two := b.intent
	for unit in actors:
		unit.order_move([])
		unit.move_goal = unit.position
		unit.intent = Vector3.INF
		unit.task = "Direct"
	f.hud.select_group([b,a])
	button.pressed.emit()
	if a.intent!=one or b.intent!=two:
		fail("Selection permutation changed cover allocation")
		return
	print("Find Cover HUD: no-op, two distinct reachable spots, stable selection order.")
	f.free()
	quit(0)
