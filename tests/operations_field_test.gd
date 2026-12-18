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
	# A grazing wall hit reflects once and retains only a fraction of the energy.
	var grazing := {"team":0,"type":"ball","seed":.4,"accuracy":1.,"power":5.,"damage":8.,"seat":-1,"breach":2}
	var wall := {"position":Vector3(1.95,19,-3),"radius":2.,"kind":"metal"}
	var glancing = f.ballistics.trace(f,Vector3(0,20,0),Vector3.FORWARD*515,9.,grazing,[wall])
	assert(glancing.result=="ricochet" and glancing.power<2.)
	f.ballistics.impact(f,glancing)
	assert(f.ballistics.pending.size()==1 and f.ballistics.pending[0].spent)
	assert(B.vec(f.ballistics.pending[0].end).x<0 and B.valid(f.ballistics.pending,f.units.size()))
	f.ballistics.advance(f,1.)
	assert(f.ballistics.pending.is_empty() and a.kit.rounds()[0]==ammo-1)
	f.neighborhood.rebuild([a,b])
	f.intel.contacts = [{},{}]
	assert(not f.intel.observed(0,b))
	f.intel.hear(f,b)
	var noise = f.intel.contacts[0][str(b.tactical_id)]
	assert(noise.state=="suspected" and B.vec(noise.p)!=b.position)
	assert(f.intel.detect(f,a,b,[]) and f.intel.observed(0,b))
	f.intel.smoke.append({"p":[0,20,-9],"until":10,"radius":5})
	assert(not f.intel.detect(f,a,b,[]))
	f.intel.decay(3.)
	assert(not f.intel.observed(0,b))
	a.tracked = b
	f.tactics.coordinate(f)
	assert(not f.tactics.plans[Vector2i(0,a.kit.squad)].threat)
	f.intel.decay(25.)
	assert(f.intel.contacts[0].is_empty())
	f.hud.select_all(a)
	f.tactics.set_mode(f,2)
	assert(a.autonomy==2)
	a.intent = Vector3(5,0,5)
	assert(f.tactics.assigned(f,a).distance_to(a.intent)<=22.01)
	f.intel.detect(f,a,b,[])
	f.tactics.update_risk(f)
	assert(f.tactics.risks[0].size()>0 and f.tactics.risks[1].is_empty())
	var nav = f.navigation
	var cell = nav.nearest_open(nav.grids.infantry,nav.to_cell(Vector3.ZERO))
	var old = nav.grids.infantry.get_point_weight_scale(cell)
	nav.route(a.position,b.position,"infantry",0,1,{cell:8.})
	assert(nav.grids.infantry.get_point_weight_scale(cell)==old)
	f.orders.toggle()
	assert(a.possessed and a.path.is_empty() and not a.intent.is_finite())
	f.orders.leave()
	var patient = f.units[2]
	patient.position = a.position+Vector3.RIGHT*2
	var count: int = f.units.size()
	f.triage.wound(f,patient,patient.hp*.88,Vector3.ZERO,"leg",false)
	assert(patient.alive and not patient.deployed() and patient.medical.state=="down")
	assert(f.triage.stabilize(a,patient) and not f.triage.stabilize(a,patient))
	assert(a.medical.dressings==0 and patient.medical.bleed==0)
	f._spawn_unit(0,"vehicle",patient.position+Vector3.RIGHT*3,"dragoon")
	var truck = f.units.back()
	truck.position.y = patient.position.y
	assert(f.triage.evacuate(f,patient,truck) and f.units.size()==count+1)
	assert(patient.carrier==truck.tactical_id and not f.triage.evacuate(f,patient,truck))
	var state = f.snapshot_field()
	assert(state.units[2].medical.state=="evacuated" and state.units[0].medical.dressings==0)
	truck.position = Vector3(0,1,36)
	b.position = Vector3(0,1,-10)
	f.neighborhood.rebuild(f.units)
	f.intel.contacts = [{},{}]
	var stock: int = truck.kit.rounds()[0]
	f.paused = false
	assert(not f.ballistics.mission(f,truck,b.position,false))
	f.intel.contacts[0][str(b.tactical_id)] = {"p":B.pack(b.position),"state":"observed","source":"visual","confidence":1.,"kind":"infantry","time":0}
	assert(f.ballistics.mission(f,truck,b.position,false))
	assert(truck.kit.rounds()[0]==stock-1 and not f.ballistics.mission(f,truck,b.position,false))
	assert(B.valid(JSON.parse_string(JSON.stringify(f.ballistics.pending)),f.units.size()))
	f.ballistics.advance(f,6.)
	assert(not f.intel.smoke.is_empty() and not f.damage.craters.is_empty())
	var mark := Vector3(6,0,8)
	var road = nav.to_cell(mark)
	f.damage.crater(f,mark)
	assert(nav.grids.vehicle.get_point_weight_scale(road)>=3.)
	var marks = JSON.parse_string(JSON.stringify(f.damage.snapshot(f)))
	assert(f.damage.valid(marks) and marks.holes.size()==2)
	f.damage.restore(f,marks,true)
	assert(f.damage.craters.size()==2)
	var wreck_cell = nav.nearest_open(nav.grids.vehicle,nav.to_cell(Vector3(11,0,20)))
	var hull_point = nav.to_world(wreck_cell)
	f.damage.wreck(f,{"p":B.pack(hull_point),"item":"dragoon","yaw":0.,"team":0})
	assert(nav.grids.vehicle.is_point_solid(wreck_cell))
	var archive = JSON.parse_string(JSON.stringify(f.damage.snapshot(f)))
	assert(f.damage.valid(archive) and archive.hulls.size()==1)
	f.damage.restore(f,archive,true)
	assert(f.damage.hulls.size()==1 and f.neighborhood.local_obstacles(hull_point).has(f.obstacles.back()))
	f.objectives.campaign = true
	f.objectives.tickets = [0.,0.]
	f.objectives.tick(10800.,f.units)
	assert(not f.ended)
	for u in f.units:
		if u.team==1:
			for pool in u.kit.pools.values():
				pool.fill(0)
	f.time_elapsed = 16
	for i in 3:
		f.operation.assess(f,1)
	assert(f.operation.retreat[1] and not f.operation.retreat[0])
	assert(f.operation.path_out(f,b).size()>0)
	f.operation.request(f,0)
	f.operation.cancel(f)
	assert(not f.operation.retreat[0])
	f.free()
	print("Operations field tests passed.")
	quit()
