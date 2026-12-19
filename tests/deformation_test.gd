extends SceneTree
const B = preload("res://src/tactical/ballistics.gd")
func _initialize():
	run.call_deferred()

func run():
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	root.add_child(f)
	f.set_physics_process(false)
	var t = f.terrain_services
	var p := Vector3(20,0,23)
	for i in range(15,60):
		p.x = i
		if t.route_weight(p,false)>1 and not f.obstacles.any(func(o):return o.position.distance_to(p)<o.radius+6):
			break
	var base: float = t.surface_height(p)
	var start := Vector3(p.x-5,base+.21,p.z)
	var shot := {"team":0,"type":"ball","seed":.5,"accuracy":1.,"damage":10.,"power":3.,"seat":-1,"breach":0}
	var free = f.ballistics.trace(f,start,Vector3.RIGHT*515.,5.,shot,[])
	assert(free.surface=="")
	f.damage.crater(f,p)
	var blocked = f.ballistics.trace(f,start,Vector3.RIGHT*515.,5.,shot,[])
	print("Rim contact ",blocked.surface," ",blocked.end)
	assert(blocked.surface=="soil" and blocked.unit==0)
	assert(t.relief.blocked(start,Vector3(p.x,t.elevation_at(p)+.46,p.z)))
	assert(not t.relief.blocked(start+Vector3.UP*1.5,Vector3(p.x,t.elevation_at(p)+1.72,p.z)))
	var u = f.units[0]
	u.position = p-Vector3.RIGHT*4.
	u.position.y = t.elevation_at(u.position)+.08
	u.possessed = true
	u.move_goal = p+Vector3.RIGHT*4.
	var low := base
	for i in 360:
		u.tick(1./60,[],f.navigation.grids.infantry,f.obstacles,f.battlefield_half,f)
		low = minf(low,u.position.y)
	print("Crossing ",low," exit ",u.position)
	assert(low<base-.72 and u.position.x>p.x+2. and u.position.y>base-.45)
	var floor_y: float = t.elevation_at(p)
	assert(base-floor_y>.7)
	var found := false
	for cell in t.relief.samples.values():
		for normal in cell[1]:
			assert(normal.is_finite() and normal.y>0)
			found = found or normal.y<.8
	assert(found)
	await physics_frame
	await physics_frame
	var ray := PhysicsRayQueryParameters3D.create(p+Vector3.UP*20,p-Vector3.UP*20,1)
	var hit = f.get_world_3d().direct_space_state.intersect_ray(ray)
	print("Ground ",base," bowl ",floor_y," physics ",hit.get("position")," patches ",t.relief.samples.size())
	assert(not hit.is_empty() and absf(hit.position.y-floor_y)<.02)
	f.damage.crater(f,p+Vector3.RIGHT*.36)
	assert(t.elevation_at(p)<floor_y)
	for i in 3:
		f.damage.crater(f,p)
	assert(t.elevation_at(p)>=base-2.251)
	assert(f.navigation.grids.vehicle.is_point_solid(f.navigation.to_cell(p)))
	var marks = JSON.parse_string(JSON.stringify(f.damage.snapshot(f)))
	assert(f.damage.valid(marks))
	print("Impact cost us ",t.relief.elapsed_us," max ",t.relief.worst_us)
	var last: float = t.elevation_at(p)
	f.free()
	f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	root.add_child(f)
	f.damage.restore(f,marks,true)
	assert(absf(f.terrain_height_at(p)-last)<.001)
	f.free()
	print("Deformation tests passed.")
	quit()
