extends SceneTree

const DEMO := preload("res://scenes/tactical/rts_demo.tscn")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)

func run() -> void:
	var previous: Array = []
	for size in ["small", "small", "medium", "large", "huge"]:
		var battle = DEMO.instantiate()
		battle.map_size = size
		var start := Time.get_ticks_usec()
		root.add_child(battle)
		var startup := Time.get_ticks_usec() - start
		battle.set_physics_process(false)
		check(battle.units.size() > 0 and battle.objectives.objectives.size() >= 3, "empty scene")
		if size == "small":
			if not previous.is_empty():
				check(previous == battle.procedural_objectives, "seed changed objectives")
			previous = battle.procedural_objectives.duplicate()
		var nav = battle.navigation
		var samples := []
		for i in 3:
			start = Time.get_ticks_usec()
			nav.rebuild(battle.obstacles)
			samples.append(Time.get_ticks_usec() - start)
		samples.sort()
		print("BENCH size=%s units=%d startup_us=%d grid_median_us=%d" % [size, battle.units.size(), startup, samples[1]])
		for unit in battle.units:
			var spec: Dictionary = battle.catalog.units[unit.kind]
			check(unit.hp == spec.max_health and unit.weapon_damage == spec.weapon.damage, "definition mismatch")
		battle.paused = true
		battle.reinforcement_cooldown = 5.0
		battle._process(1.0)
		battle._physics_process(1.0)
		check(battle.time_elapsed == 0 and battle.reinforcement_cooldown == 5, "paused timer advanced")
		battle.reinforcement_cooldown = 0
		var wave: Dictionary = battle.catalog.wave
		battle.objectives.command_points[0] = wave.cost
		var before: int = battle.units.size()
		battle._reinforce()
		check(battle.units.size() == before, "paused reinforcement")
		battle.paused = false
		battle._reinforce()
		battle._reinforce()
		check(battle.units.size() == before + wave.infantry + wave.vehicles, "wrong wave size")
		check(battle.objectives.command_points[0] == 0 and battle.reinforcement_cooldown == wave.cooldown, "wrong wave cost")
		for unit in battle.units:
			check(absf(unit.position.z) <= battle.battlefield_half, "off-map spawn")
			unit.alive = false
		battle._physics_process(0.016)
		check(battle.ended and battle.winner_team == -1, "simultaneous elimination")
		check_navigation(nav, battle.catalog.units)
		if size == "medium":
			check_assets(battle.catalog.registry)
			battle.ended = false
			battle._on_objective_victory(0)
			battle._physics_process(0.016)
			check(battle.winner_team == 0, "objective result overwritten")
		var found := false
		for i in battle.obstacles.size():
			var building: Dictionary = battle.obstacles[i]
			if not building.has("garrison"):
				continue
			found = true
			var slots = building.garrison
			check(slots.reserve(10,0,0) and not slots.reserve(10,0,0),"duplicate booking")
			check(not slots.reserve(11,1,0) and slots.release(10),"release")
			for n in slots.capacity:
				check(slots.reserve(n,0,0),"slot")
			check(not slots.reserve(slots.capacity,0,0),"over capacity")
			battle.damage_structure(i,25)
			check(slots.integrity==75 and not building.destroyed,"partial")
			check(battle.damage_structure(i,75).size()==slots.capacity and building.destroyed,"collapse")
			check(not battle.terrain_services.cover_features.has(building.cover) and not slots.reserve(0,0,0),"stale cover or occupancy")
			break
		check(found,"building contract")
		battle.free()
	print("Tactical failures: ", failures)
	quit(1 if failures else 0)

func check_assets(registry: AssetRegistry) -> void:
	var visual := Node3D.new()
	var asset := registry.record("rifle_squad")
	for socket in asset.required_sockets:
		var anchor := Marker3D.new()
		anchor.name = socket
		visual.add_child(anchor)
		anchor.owner = visual
	var packed := PackedScene.new()
	check(packed.pack(visual) == OK and registry.valid_sockets(packed, asset), "valid sockets rejected")
	visual.free()
	var physics_root := CharacterBody3D.new()
	check(packed.pack(physics_root) == OK and not registry.valid_sockets(packed, {"required_sockets": []}), "physics root accepted")
	physics_root.free()

func check_navigation(nav, definitions: Dictionary) -> void:
	var blockers := [{"position": Vector3(-1, 0, 3), "radius": 7.0},
		{"position": Vector3(48, 0, -47), "radius": 5.0},
		{"position": Vector3(-20, 0, 0), "radius": 8.0, "destroyed": true}]
	nav.setup(blockers, 48.0, definitions)
	for kind in definitions:
		var grid: AStarGrid2D = nav.grids[kind]
		for x in nav.grid_size:
			for y in nav.grid_size:
				var cell := Vector2i(x, y)
				var expected := false
				for item in blockers:
					if not item.get("destroyed", false):
						expected = expected or nav.to_world(cell).distance_to(item.position) < item.radius + definitions[kind].navigation_clearance
				check(grid.is_point_solid(cell) == expected, "grid mismatch")
		var path: Array = nav.route(Vector3(-30, 0, 0), Vector3(30, 0, 0), kind)
		check(not path.is_empty(), "missing route")
		for point in path:
			check(not grid.is_point_solid(nav.to_cell(point)), "blocked route")
