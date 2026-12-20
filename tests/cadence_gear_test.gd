extends SceneTree
const Gear := preload("res://src/tactical/running_gear.gd")

class Ground extends Node3D:
	func terrain_height_at(p: Vector3) -> float:
		return sin(p.x*.31)*.22+cos(p.z*.21)*.31

class Kit:
	var facing := 0.
	var vehicle := {"spec":{"half_length":2.9,"half_gauge":1.4},"travel":Vector2.ZERO,
		"active":true,"tracked":false,"cover_open":false,"wheel":-1,
		"spring":false,"steering":0.0}
	func immobilized() -> bool: return false

class Actor extends Node3D:
	var kit := Kit.new()

class View extends Node3D:
	var treads: Array = []
	var tread_rate := 1.
	var hull := MeshInstance3D.new()
	var turret: MeshInstance3D
	var gun: MeshInstance3D
	var finish: RefCounted

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var world := Ground.new()
	root.add_child(world)
	var camera := Camera3D.new()
	world.add_child(camera)
	camera.make_current()
	var actor := Actor.new()
	world.add_child(actor)
	var view := View.new()
	actor.add_child(view)
	view.add_child(view.hull)
	var g := Gear.new()
	g.original = BoxMesh.new()
	g.replacement = SphereMesh.new()
	view.hull.mesh = g.original
	for z in [-2.,-.5,2.]:
		for x in [-1.4,1.4]:
			var c := Vector3(x,.6,z)
			var wheel := MeshInstance3D.new()
			wheel.position=c
			view.hull.add_child(wheel)
			g.centers.append(c)
			g.wheels.append(wheel)
			g.radii.append(.37+.02*g.radii.size())
			g.supports.append(0.)
	var checks := 0
	var near_seen := false
	var far_seen := false
	var returned := false
	var steering_seen := {}
	var flat_seen := false
	for tick in 90:
		var state := actor.kit.vehicle
		var dt := 1./60.
		actor.position.z = tick*.08
		actor.kit.facing = tick*.013
		state.tracked=tick>=60
		state.steering=sin(tick*.1)*.42
		state.travel=Vector2(tick*.11,tick*.14)
		state.wheel=2 if tick>=13 else -1
		camera.position=Vector3(150,0,0) if tick>=35 and tick<55 else Vector3.ZERO
		var velocity := Vector3.FORWARD*3.
		g.advance(view,velocity,dt)
		if g.near != (tick<35 or tick>=55) and g.elapsed<.000001:
			printerr("CADENCE unexpected gear LOD transition")
			quit(1)
			return
		if not g.near:
			if near_seen:
				far_seen = true
			continue
		near_seen = true
		returned = returned or far_seen
		var speed := velocity.dot(-view.global_basis.z)
		for i in g.wheels.size():
			var c: Vector3 = g.centers[i]
			var flat: bool = state.wheel==i
			var roll := 0. if flat else -float(state.travel[0 if c.x<0 else 1])/float(g.radii[i])
			var steer := 0. if state.tracked or c.z>0 or absf(speed)<.01 else float(state.steering)*(.64 if c.z> -1. else 1.)
			if not is_zero_approx(steer):
				steering_seen[0 if c.z> -1. else 1]=true
			flat_seen = flat_seen or flat
			var expected := Basis(Vector3.UP,steer)*Basis(Vector3.RIGHT,roll)
			if flat:
				expected = Basis(Vector3.FORWARD,.115)*expected
			if var_to_bytes(g.wheels[i].basis)!=var_to_bytes(expected):
				printerr("CADENCE gear parity mismatch ",tick," ",i)
				quit(1)
				return
			if g.elapsed==0.:
				var ground := world.terrain_height_at(actor.position+view.global_basis*Vector3(c.x,0,c.z))-world.terrain_height_at(actor.position)
				var offset := ground+c.z*sin(g.slope.x)-c.x*sin(g.slope.y)
				var limit := .037 if state.tracked else .112
				if var_to_bytes(g.supports[i])!=var_to_bytes(clampf(offset,-limit,limit)):
					printerr("CADENCE suspension parity mismatch")
					quit(1)
					return
			checks += 1
	if checks<300 or not returned or steering_seen.size()!=2 or not flat_seen:
		printerr("CADENCE wheel fixture missing enough witnesses")
		quit(1)
		return
	print("CADENCE wheel parity ",checks)
	world.free()
	quit(0)
