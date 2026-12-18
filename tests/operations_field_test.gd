extends SceneTree
const B = preload("res://src/tactical/ballistics.gd")

func _initialize():
	run.call_deferred()

func run():
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	root.add_child(f)
	f.set_physics_process(false)
	var a = f.units[0]
	var b = f.units[1]
	var origin := Vector3(1,3,2)
	var p := B.at(origin,Vector3(100,0,0),.001,1)
	assert(p.x<101 and p.y<origin.y)
	assert(B.response(4,8,.8).result=="stopped")
	assert(B.response(4,8,.2).result=="ricochet")
	assert(B.response(15,5,1).remaining==10)
	a.position = Vector3(0,20,0)
	b.position = Vector3(0,20,-18)
	var hp: float = b.hp
	var ammo: int = a.kit.rounds()[0]
	a.base_accuracy = 2
	a.rng.seed = 63
	a._fire(b,f)
	assert(a.kit.rounds()[0]==ammo-1 and f.ballistics.pending.size()==1 and b.hp==hp)
	var saved = JSON.parse_string(JSON.stringify(f.snapshot_field()))
	assert(B.valid(saved.flights,f.units.size()))
	f._clean_tracers(1.)
	assert(b.hp==hp)
	f.ballistics.pending = saved.flights
	f.ballistics.advance(f,1.)
	assert(b.hp<hp and f.ballistics.pending.is_empty())
	hp = b.hp
	f.ballistics.advance(f,1.)
	assert(b.hp==hp)
	f.free()
	print("Operations field tests passed.")
	quit()
