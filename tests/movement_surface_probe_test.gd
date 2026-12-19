extends SceneTree
## Verify the fast vehicle water check exactly matches full pace queries.
const Services = preload("res://src/tactical/generation/terrain_services.gd")
const District = preload("res://src/tactical/generation/district.gd")
var failed := false

func _initialize() -> void:
	run.call_deferred()

func compare(terrain: Services, p: Vector3, expected: bool) -> void:
	if terrain.blocks_movement(p)!=expected or (terrain.movement_multiplier(p,"vehicle")<=0.)!=expected:
		printerr("Movement feasibility mismatch at ",p," expected ",expected)
		failed = true

func run() -> void:
	var fallback := Services.new()
	root.add_child(fallback)
	fallback.configure(78,100.,8.)
	fallback.register_water(Vector3.ZERO,Vector2(36,20),.25)
	fallback.register_bridge(Vector3.ZERO,Vector2(10,6),.25)
	fallback.register_road(Vector3(0,0,7),Vector2(30,5),0.)
	compare(fallback,Vector3.ZERO,false)
	compare(fallback,Vector3(0,0,7),true)
	compare(fallback,Vector3(55,0,23),false)
	var painted := District.new()
	painted.extent = 16.
	painted.scale = 1.
	painted.raster = Image.create_empty(32,32,false,Image.FORMAT_RGBA8)
	painted.raster.fill(Color(0,0,0,.55))
	painted.raster.set_pixel(16,16,Color(0,0,0,1.))
	painted.raster.set_pixel(17,16,Color(1.,1.,0,1.))
	fallback.plan = painted
	compare(fallback,Vector3.ZERO,true)
	compare(fallback,Vector3.RIGHT,false)
	compare(fallback,Vector3.LEFT,false)
	fallback.free()
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	f.map_size = "sector"
	root.add_child(f)
	var terrain: Services = f.terrain_services
	var wet := 0
	var dry := 0
	for x in range(-960,961,15):
		for z in range(-960,961,15):
			var p := Vector3(x,0,z)
			var blocked := terrain.movement_multiplier(p,"vehicle")<=0.
			compare(terrain,p,blocked)
			wet += int(blocked)
			dry += int(not blocked)
	f.free()
	print("Vehicle movement surface equivalence: ",wet," blocked, ",dry," passable.")
	quit(int(failed))
