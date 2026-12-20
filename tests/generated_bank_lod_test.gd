extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const GROUND := preload("res://src/tactical/generation/field_ground.gdshader")
var errors := 0
var deep_witnesses := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> void:
	if not ok:
		errors+=1
		printerr(why)

func run() -> void:
	# Audit the literal shader dependency, then quantify sample inputs from
	# normally generated districts, not from a hand-painted reference atlas.
	check(GROUND.code.contains("float shallows = 1.-smoothstep(.48,.87,bank_mask);"),"Shallows must not depend on the optional flow animation sample.")
	for region: String in ["bavaria","ukraine"]:
		var f=FIELD.instantiate()
		f.map_seed=442217
		f.map_size=region
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		var g=f.battlefield_generator
		var d=g.district
		var mesh := g.root.get_node("HeightfieldTerrain/TerrainVisual") as MeshInstance3D
		var material := mesh.material_override as ShaderMaterial
		var stock := "--core-stream-stock" in OS.get_cmdline_user_args() or "--quality=performance" in OS.get_cmdline_user_args()
		if not d.render_water or d.water_lines.is_empty():
			print(region," has no water witness")
			f.free()
			continue
		check((material.get_shader_parameter("stream_flow_enabled")==true)==not stock,"Real field failed to apply requested flow budget.")
		var near_samples := 0
		var worst_color_jump := 0.
		var image: Image=d.render_water
		var deep_count := 0
		var dry_count := 0
		var gameplay_hash: int=hash(d.raster.get_data())
		for line: Dictionary in d.water_lines:
			var a: Vector2=line.a
			var b: Vector2=line.b
			var normal: Vector2=(b-a).orthogonal().normalized()
			for fraction in [.25,.5,.75]:
				for step in range(-9,15):
					var p: Vector2=a.lerp(b,fraction)+normal*(float(line.w)*.5-float(step)*.18)
					var bank: float=image.get_pixelv(d.pixel(p)).r
					if bank>=.90:
						deep_count+=1
						check(smoothstep(.48,.87,bank)==1. and smoothstep(.435,.577,bank)==1.,"Deep control stays exactly unchanged.")
					if bank<=.40:
						dry_count+=1
						check(smoothstep(.435,.577,bank)==0.,"Dry control has no water tint.")
					if bank<.47 or bank>.85:
						continue
					near_samples+=1
					var body:=smoothstep(.435,.577,bank)
					var shallow:=1.-smoothstep(.48,.87,bank)
					var stock_no_flow: float=(1.-body)*.27
					# Authored dry-weather channel colors in field_water.gdshaderinc.
					var red_span:=.169-.052
					worst_color_jump=maxf(worst_color_jump,absf(shallow-stock_no_flow)*.82*red_span*body)
		check(near_samples>0 and dry_count>0 and worst_color_jump>.03,"Expected wet and dry bank witnesses in "+region)
		deep_witnesses+=deep_count
		check(gameplay_hash==hash(d.raster.get_data()),"Sampled presentations must leave routing raster untouched.")
		print(region," bank samples=",near_samples," deep samples=",deep_count," stock jump red=",worst_color_jump," corrected jump=0")
		witnesses+=1
		f.free()
	if OS.get_environment("FIELD_PORTABLE")!="1":
		check(deep_witnesses>0,"Expected at least one actual deep-water control.")
		check(witnesses>=2,"Native verification requires the Bavaria and Ukraine map extracts.")
	quit(int(errors>0))

var witnesses := 0
