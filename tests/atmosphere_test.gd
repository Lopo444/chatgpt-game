extends SceneTree
func _initialize():
	run.call_deferred()

func run():
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	root.add_child(f)
	f.set_physics_process(false)
	var sky = f.battlefield_generator.landscape
	assert(sky.atmosphere.fog_enabled)
	if RenderingServer.get_current_rendering_method()!="forward_plus":
		assert(not sky.atmosphere.volumetric_fog_enabled)
	var a = f.units.filter(func(u):return u.team==0 and u.kind=="infantry" and f.intel.range_for(u)==42.)[0]
	var b = f.units.filter(func(u):return u.team==1 and u.kind=="infantry" and f.intel.range_for(u)==42.)[0]
	a.position = Vector3(0,20,0)
	b.position = Vector3(0,20,-31)
	sky.extinction = .00088
	sky.mist = 0.
	assert(f.intel.detect(f,a,b,[]))
	var key := str(b.tactical_id)
	var seen = f.intel.contacts[0][key].p.duplicate()
	assert(f.intel.optical(f,b,a))
	sky.extinction = .024
	b.position.z = -34.
	assert(not f.intel.optical(f,a,b) and not f.intel.optical(f,b,a))
	assert(not f.intel.detect(f,a,b,[]) and not f.intel.detect(f,b,a,[]))
	f.intel.decay(3.)
	assert(f.intel.contacts[0][key].p==seen and f.intel.contacts[0][key].state=="last known")
	f.intel.decay(25.)
	assert(not f.intel.contacts[0].has(key))
	f.free()
	print("Atmosphere tests passed.")
	quit()
