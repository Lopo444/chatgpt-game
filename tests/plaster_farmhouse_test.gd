extends SceneTree
## Authoring contract and generated-lot verification for the farmhouse.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const DAMAGE := preload("res://src/tactical/structure_damage.gd")
const OLD_HOUSE := preload("res://src/tactical/generation/village_house.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, note: String) -> void:
	if not ok:
		printerr(note)
		failures += 1

func run() -> void:
	var rendered := DisplayServer.get_name() != "headless"
	if rendered:
		root.borderless = true
		root.size = Vector2i(1920,1080)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	for row in [["temperate",81214],["snow",442217]]:
		var field = FIELD.instantiate()
		field.map_size = "local"
		field.map_biome = row[0]
		field.map_seed = row[1]
		field.strategic_region_metadata = ""
		root.add_child(field)
		field.set_process(false)
		field.set_physics_process(false)
		var houses: Array[Dictionary] = []
		var other := 0
		for entry in field.battlefield_generator.obstacles:
			if entry.kind != "building":
				continue
			var shell := visual(entry.node)
			if shell:
				houses.append(entry)
			else:
				other += 1
		check(not houses.is_empty() and other>0, "Farmhouse and other kits coexist in "+row[0])
		if not houses.is_empty():
			verify(field,houses)
			if rendered and row[0]=="temperate":
				await capture(field,houses)
			var target := houses[0]
			target.garrison.damage(47)
			DAMAGE.apply(target,null)
			var material := visual(target.node).material_override as ShaderMaterial
			check(is_equal_approx(float(material.get_shader_parameter("breach")),1.),
				"Authored exterior participates in the existing fracture shader")
			if houses.size()>1:
				var neighbor := visual(houses[1].node).material_override as ShaderMaterial
				var breach = neighbor.get_shader_parameter("breach")
				check(neighbor != material and (breach == null or is_zero_approx(float(breach))),
					"Damage never transfers to another farmhouse")
		print("Farmhouse ",row[0],": ",houses.size()," authored, ",other," other structures")
		field.free()
		await process_frame
	print("Farmhouse failures: ",failures)
	quit(int(failures>0))

func visual(body: Node3D) -> MeshInstance3D:
	for part in body.get_children():
		if part is MeshInstance3D and part.visible and part.has_meta("authored_farmhouse"):
			return part
	return null

func verify(field, houses: Array[Dictionary]) -> void:
	var new_mesh := visual(houses[0].node).mesh
	var bounds := new_mesh.get_aabb()
	check(new_mesh.get_surface_count()==1 and bounds.size.x<9. and bounds.size.z<9.5,
		"One surface, within the reference roof/step footprint")
	var arrays := new_mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var tags := {}
	for c in colors:
		tags[roundi(c.a*100.)] = true
	check(tags.has(100) and tags.has(50) and tags.has(29) and tags.has(22) and tags.has(12),
		"Imported wall, roof, glass, and trim masks")
	check((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()<=16500 and
		not (arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array).is_empty() and
		not (arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).is_empty(),
		"Triangle budget and roof UV/tangent basis")
	for entry in houses:
		var body: StaticBody3D = entry.node
		var shell := visual(body)
		var colliders := body.find_children("*","CollisionShape3D",false,false)
		var box := (colliders[0] as CollisionShape3D).shape as BoxShape3D
		check(shell.mesh==new_mesh and colliders.size()==1 and
			shell.scale.is_equal_approx(box.size/Vector3(8.,6.4,8.)), "Shared mesh, unchanged collider")
		check(entry.garrison.entrances.size()>=2 and entry.garrison.openings.size()>=4 and
			entry.cover.damage_factor==.62 and field.battlefield_generator.district!=null,
			"Normal garrison and cover features still exist")
		var paint := shell.material_override as ShaderMaterial
		check(paint!=null and paint.get_shader_parameter("cottage_uv") and paint.get_shader_parameter("base0")!=null,
			"Uses the weather-aware masonry material")
		var weather = field.battlefield_generator.landscape
		check(is_equal_approx(float(paint.get_shader_parameter("wet")),weather.wet) and
			is_equal_approx(float(paint.get_shader_parameter("snow")),weather.snow),
			"Authored mesh inherits the generated wetness and snow")

func capture(field, houses: Array[Dictionary]) -> void:
	field.hud.hide()
	var index := 0
	var score := -INF
	var offset := Vector3(5.8,0.,9.8)
	var light := field.battlefield_generator.root.find_children("*","DirectionalLight3D",false,false)[0] as DirectionalLight3D
	var sun: Vector3 = light.global_basis.z
	var trunks: Array = field.battlefield_generator.trunks.values()
	for i in houses.size():
		var body: StaticBody3D = houses[i].node
		var center := Vector2(body.global_position.x,body.global_position.z)
		for side: Vector2 in [Vector2(1,1),Vector2(-1,1),Vector2(1,-1),Vector2(-1,-1)]:
			var choice := Vector3(5.8*side.x,0.,9.8*side.y)
			var trial := body.to_global(choice)
			var xy := Vector2(trial.x,trial.z)
			var gap := 15.
			for other in field.battlefield_generator.obstacles:
				if other.get("node") == body:
					continue
				var p: Vector3 = other.position
				var hit := Vector2(p.x,p.z)
				if other.kind=="forest_cluster":
					continue
				gap = minf(gap,hit.distance_to(Geometry2D.get_closest_point_to_segment(hit,xy,center))-other.radius)
			var tree_gap := 10.
			for cluster in trunks:
				for tree: Vector3 in cluster:
					var hit := Vector2(tree.x,tree.z)
					tree_gap = minf(tree_gap,hit.distance_to(Geometry2D.get_closest_point_to_segment(hit,xy,center)))
			var front := body.global_basis.z*side.y
			var candidate := minf(tree_gap,8.)*2.2 + clampf(gap,0.,6.) + front.dot(sun)*9. - trial.length()*.004
			if candidate > score:
				score = candidate
				index = i
				offset = choice
	var body: StaticBody3D = houses[index].node
	var focus := body.to_global(Vector3(0.,2.25,0.))
	var eye := body.to_global(offset)
	eye.y = field.terrain_services.surface_height(eye)+1.68
	var old: Array[MeshInstance3D] = []
	var authored: Array[MeshInstance3D] = []
	for entry in houses:
		var item := OLD_HOUSE.new().make(0,false)
		var house := visual(entry.node)
		authored.append(house)
		item.scale = house.scale
		item.material_override = field.battlefield_generator.landscape.cottage_material("farm",0)
		entry.node.add_child(item)
		item.hide()
		old.append(item)
	field.camera.global_position = eye
	field.camera.look_at(focus)
	await screenshot("farmhouse_eye")
	var frames := await sample()
	field.camera.global_position = body.to_global(Vector3(27.*signf(offset.x),31.,31.*signf(offset.z)))
	field.camera.look_at(focus)
	await screenshot("farmhouse_rts")
	frames.append_array(await sample())
	for i in houses.size():
		authored[i].hide()
		old[i].show()
	field.camera.global_position = eye
	field.camera.look_at(focus)
	await screenshot("farmhouse_before")
	var baseline := await sample()
	field.camera.global_position = body.to_global(Vector3(27.*signf(offset.x),31.,31.*signf(offset.z)))
	field.camera.look_at(focus)
	baseline.append_array(await sample())
	print("Farmhouse visuals [p95 ms eye, draws eye, p95 ms RTS, draws RTS] old=",baseline," new=",frames)
	for i in houses.size():
		old[i].free()
		authored[i].show()

func sample() -> Array:
	var times: Array[float] = []
	for i in 12:
		await RenderingServer.frame_post_draw
	var start := Time.get_ticks_usec()
	for i in 80:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		times.append((now-start)*.001)
		start = now
	times.sort()
	return [times[75],RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)]

func screenshot(label: String) -> void:
	for i in 30:
		await RenderingServer.frame_post_draw
	var path := OS.get_environment("MERIDIAN_CAPTURES")
	if not path.is_empty():
		check(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK,
			"Screenshot saved: "+label)
