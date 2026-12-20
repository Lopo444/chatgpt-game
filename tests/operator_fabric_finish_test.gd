extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const FINISH := preload("res://src/tactical/operator_fabric_finish.gd")
var failed := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed+=1
		printerr(label)

func run() -> void:
	var enabled := FINISH.FLAG in OS.get_cmdline_user_args()
	var field = FIELD.instantiate()
	field.map_seed=81210
	field.map_size="small"
	field.strategic_region_metadata=""
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	var count := 0
	var kinds := {}
	var materials := {}
	for unit: TacticalUnit in field.units:
		if not unit.presentation or not unit.presentation.motion:
			continue
		count+=1
		for mesh: MeshInstance3D in unit.presentation.find_children("*","MeshInstance3D",true,false):
			if not mesh.skin or not mesh.mesh:
				continue
			for i in mesh.mesh.get_surface_count():
				var original := mesh.mesh.surface_get_material(i) as StandardMaterial3D
				var active := mesh.get_active_material(i) as StandardMaterial3D
				if not original or original.resource_name not in FINISH.FINISH or not original.normal_enabled:
					continue
				if not active:
					check(false,"Detailed material unexpectedly absent")
					continue
				var tune: Vector3 = FINISH.FINISH[original.resource_name]
				kinds[original.resource_name]=true
				check(active.albedo_texture==original.albedo_texture and active.normal_texture==original.normal_texture
					and active.roughness_texture==original.roughness_texture and active.transparency==original.transparency,
					"Material tuning must reuse the existing maps and transparency")
				check(is_equal_approx(active.roughness,tune.x)==enabled,"Unexpected stock or pilot material: "+original.resource_name)
				if enabled:
					check(is_equal_approx(active.metallic_specular,tune.y) and is_equal_approx(active.normal_scale,tune.z),
						"Specific finish did not bind for "+original.resource_name)
				var key := original.get_instance_id()
				if materials.has(key):
					check(materials[key]==active.get_instance_id(),"Equivalent surfaces must share one override")
				else:
					materials[key]=active.get_instance_id()
	check(count>=8 and kinds.size()==2,"Proof must include detailed operators and every named finish")
	check(FINISH.cache.size()==(materials.size() if enabled else 0),"Pilot must not allocate any overrides while disabled")
	print("Operator finish verified: pilot=",enabled," detailed=",count," surfaces=",kinds.size(),
		" shared_overrides=",materials.size()," failures=",failed)
	field.free()
	await process_frame
	quit(0 if failed==0 else 1)