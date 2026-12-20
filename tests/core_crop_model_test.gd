extends SceneTree
const CROPS := preload("res://src/tactical/generation/crop_fields.gd")
var failed := 0

class Palette extends RefCounted:
	var wind := Vector2.RIGHT
	var preset := "balanced"
	var breeze := .5
	func weather_parameters(material: ShaderMaterial) -> void:
		material.set_shader_parameter("wet",0.)

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failed+=1
		printerr(label)

func run() -> void:
	var stock := "--core-crop-mesh-stock" in OS.get_cmdline_user_args()
	var palette := Palette.new()
	for crop in range(3):
		for phase in [CROPS.Stage.YOUNG,CROPS.Stage.MATURE]:
			for close in [true,false]:
				var mesh := CROPS.build(palette,crop,phase,close)
				check(mesh!=null and mesh.get_surface_count()==1,"Crop remains one mesh surface.")
				var a := mesh.surface_get_arrays(0)
				var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				check(not v.is_empty() and normals.size()==v.size(),"Every crop vertex has a normal.")
				var weak := 0
				for n in normals:
					check(n.is_finite() and n.length_squared()>.96 and n.length_squared()<1.04,"Invalid normal on crop face.")
				for i in range(0,v.size(),3):
					if (v[i+1]-v[i]).cross(v[i+2]-v[i]).length_squared()<1e-12:
						weak+=1
				var limit := 230 if close else 55
				check(v.size()/3<=limit,"Exceeded plant budget.")
				check(mesh.get_aabb().size.y<2.6 and mesh.get_aabb().size.y>.2,"Crop extents no longer match field scale.")
				print("CROP_CORE ",crop," ",phase," ",close," tris=",v.size()/3," weak=",weak," fingerprint=",hash([v,normals]))
		check(CROPS.build(palette,crop,CROPS.Stage.DORMANT)==null and CROPS.build(palette,crop,CROPS.Stage.CUT)==null,
			"Close art cannot resurrect winter or harvested crops.")
	print("Core crop mesh verification: stock=",stock," failures=",failed)
	quit(int(failed!=0))