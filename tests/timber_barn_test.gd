extends SceneTree
## Authoring contract and generated-lot verification for the barn.
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const DAMAGE := preload("res://src/tactical/structure_damage.gd")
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
		check(not houses.is_empty() and other>0, "Timber barn and other kits coexist in "+row[0])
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
					"Damage never transfers to another barn")
		print("Timber barn ",row[0],": ",houses.size()," authored, ",other," other structures")
		field.free()
		await process_frame
	print("Timber barn failures: ",failures)
	quit(int(failures>0))

func visual(body: Node3D) -> MeshInstance3D:
	for part in body.get_children():
		if part is MeshInstance3D and part.visible and part.has_meta("authored_barn") and not part.has_meta("implement_shed"):
			return part
	return null

func verify(field, houses: Array[Dictionary]) -> void:
	var new_mesh := visual(houses[0].node).mesh
	var bounds := new_mesh.get_aabb()
	check(new_mesh.get_surface_count()==1 and bounds.position.is_equal_approx(Vector3(-4.297143,-.47,-4.33)) and
		bounds.end.is_equal_approx(Vector3(4.297143,6.36,4.33)),
		"One surface, stock signed roof/step envelope")
	var mip_paint := visual(houses[0].node).material_override as ShaderMaterial
	for slot in ["wood_color","wood_data","iron_color","iron_data","brick_color","brick_data"]:
		var tex := mip_paint.get_shader_parameter(slot) as Texture2D
		check(tex != null and tex.get_image().has_mipmaps(),"Far-view mipmaps present for "+slot)
	var arrays := new_mesh.surface_get_arrays(0)
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var tags := {}
	for c in colors:
		tags[roundi(c.a*100.)] = true
	check(tags.has(100) and tags.has(50) and tags.has(29) and tags.has(12),
		"Imported wood, iron, brick, and trim masks")
	check((arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size()==7698 and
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
		check(paint!=null and paint.get_shader_parameter("wood_color")!=null and paint.get_shader_parameter("iron_data")!=null,
			"Uses both weather-aware barn materials")
		var performance := "--quality=performance" in OS.get_cmdline_user_args()
		check(paint.get_shader_parameter("use_normals") != performance, "Performance skips the packed maps")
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
	field.camera.global_position = eye
	field.camera.look_at(focus)
	await screenshot("timber_barn_eye")
	field.camera.global_position = body.to_global(Vector3(25.*signf(offset.x),29.,29.*signf(offset.z)))
	field.camera.look_at(focus)
	await screenshot("timber_barn_rts")

func screenshot(label: String) -> void:
	for i in 30:
		await RenderingServer.frame_post_draw
	var path := OS.get_environment("MERIDIAN_CAPTURES")
	if not path.is_empty():
		check(root.get_texture().get_image().save_png(path.path_join(label+".png"))==OK,
			"Screenshot saved: "+label)
