extends SceneTree
## Check the canonical generator, not a manually dressed scene.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const CROPS := preload("res://src/tactical/generation/crop_fields.gd")
var failures := 0
var render := false

func _initialize() -> void:
	run.call_deferred()

func check(condition: bool, message: String) -> void:
	if not condition:
		printerr(message)
		failures += 1

func run() -> void:
	render = DisplayServer.get_name() != "headless"
	if render:
		root.borderless = true
		root.size = Vector2i(1920,1080)
	for row in [["temperate",81210],["forest",81213],["desert",81215],["snow",81212]]:
		var field = FIELD.instantiate()
		field.map_size = "large"
		field.map_biome = row[0]
		field.map_seed = row[1]
		field.strategic_region_metadata = ""
		root.add_child(field)
		field.set_process(false)
		field.set_physics_process(false)
		var rocks: Array = field.battlefield_generator.obstacles.filter(
			func(entry: Dictionary) -> bool: return entry.kind == "rock")
		check(not rocks.is_empty(),"No procedural fieldstone in " + row[0])
		if not rocks.is_empty():
			verify(field,rocks)
			if render and row[0] == "temperate":
				await capture(field,rocks)
		print("Fieldstone ",row[0],": ",rocks.size()," generated instances")
		field.free()
		await process_frame
	print("Fieldstone failures: ",failures)
	quit(int(failures > 0))

func verify(field, rocks: Array) -> void:
	var body: StaticBody3D = rocks[0].node
	var shared: Mesh = (body.get_child(0) as MeshInstance3D).mesh
	check(shared != null and shared.get_surface_count() == 1,"Fieldstone has one shared surface")
	if shared == null:
		return
	var material := shared.surface_get_material(0) as StandardMaterial3D
	check(material != null and material.albedo_texture != null and
		material.normal_enabled and material.normal_texture != null,"Both PBR maps imported")
	var arrays := shared.surface_get_arrays(0)
	check((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() == 1914,"Exact 638-triangle fieldstone budget")
	check(not (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).is_empty(),"Normal map tangents present")
	var aabb := shared.get_aabb()
	check(aabb.position.distance_to(Vector3(-.5356003,-.6871723,-.4999590)) < .0004 and
		aabb.end.distance_to(Vector3(.5922225,.6163698,.5267565)) < .0004,
		"Rock retains a buried foot and compatible height")
	for entry in rocks:
		var node: StaticBody3D = entry.node
		var view := node.get_child(0) as MeshInstance3D
		var collider := node.get_child(1) as CollisionShape3D
		var box := collider.shape as BoxShape3D
		check(view.mesh == shared and node.get_child_count() == 2,"No per-rock asset hierarchy")
		check(box != null and is_equal_approx(entry.radius,box.size.x*.65),"Existing collision footprint and radius")
		check(is_equal_approx(view.global_position.y,field.terrain_services.surface_height(entry.position)),
			"Visual anchor follows the generated surface")
		var registered: bool = field.terrain_services.cover_features.any(
			func(cover: Dictionary) -> bool:
				return cover.position == entry.position and is_equal_approx(cover.damage_factor,.78) and (
					is_equal_approx(cover.influence,box.size.x+2.5)))
		check(registered,"Existing cover feature remains registered")

func capture(field, rocks: Array) -> void:
	field.hud.hide()
	# Choose a mid-field stone with clearance from other obstacle centers.
	var index := 0
	var best := -INF
	for i in rocks.size():
		var p: Vector3 = rocks[i].position
		var gap := 18.
		for other in field.battlefield_generator.obstacles:
			if other.get("node") == rocks[i].node:
				continue
			gap = minf(gap,p.distance_to(other.position)-other.radius)
		var score := gap-p.length()*.013-absf(rocks[i].radius-1.18)*9.
		var plan = field.battlefield_generator.district
		for offset in [Vector3.ZERO,Vector3(2,0,1.5),Vector3(4,0,3)]:
			if CROPS.crop_at(plan.sample(p+offset).a) >= 0:
				score -= 12.
		if score > best:
			index = i
			best = score
	var stone: StaticBody3D = rocks[index].node
	var base: Vector3 = (stone.get_child(0) as Node3D).global_position
	var eye := base + Vector3(3.95,0,2.95)
	eye.y = field.terrain_services.surface_height(eye)+1.68
	field.camera.global_position = eye
	field.camera.look_at(base+Vector3.UP*.61)
	await screenshot("fieldstone_eye")
	field.camera.global_position = base+Vector3(23,32,25)
	field.camera.look_at(base)
	await screenshot("fieldstone_rts")

func screenshot(label: String) -> void:
	for i in 36:
		await RenderingServer.frame_post_draw
	var path := OS.get_environment("MERIDIAN_CAPTURES")
	if not path.is_empty():
		check(root.get_texture().get_image().save_png(path.path_join(label+".png")) == OK,
			"Could not save screenshot " + label)
