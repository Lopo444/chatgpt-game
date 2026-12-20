extends SceneTree
## Normal Quick Battle's real camera and presentation route, no new scenario.
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		printerr(what)
		failures += 1

func key_v() -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = KEY_V
	event.pressed = true
	return event

func run() -> void:
	var f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	f.map_size = "small"
	f.map_seed = 81214
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	await process_frame
	f.paused = false
	f._sync_effect_view()
	var fx = f.effects
	var start: Vector3 = f.blue_spawn + Vector3.UP*4.
	var finish := start + Vector3(11,4,18)
	f.camera.global_position=start+Vector3.UP*12.
	# The game API receives an authored visual endpoint, without involving
	# any weapon simulation or changing gameplay outcomes in this test.
	f.show_tracer(start,finish,0,"service_rifle",1,"soil")
	f.show_tracer(start,start+Vector3.UP*18.,0,"",1)
	f.show_tracer(start,finish,0,"service_rifle",2,"soil")
	f.show_tracer(start,start,0)
	var unseen: TacticalUnit = f.units[1]
	var was_unseen: bool = unseen.team==1 and not f.intel.observed(0,unseen)
	check(was_unseen,"Normal distant deployment supplies an unobserved enemy")
	if was_unseen:
		f.show_tracer(start,finish,1,"service_rifle",1,"soil",false,unseen)
	check(f.tracers.size()==4 and not f.tracers[2].node.visible and not f.tracers[3].node.visible,
		"Existing hidden cadence and degenerate endpoint are held without showing a line")
	var visible = f.tracers[0]
	var other = f.tracers[1]
	var hidden = f.tracers[2]
	check(visible.node.mesh==other.node.mesh and hidden.node.mesh==other.node.mesh and visible.node.mesh.get_surface_count()==1,
		"Pooled active cues share exactly one geometry surface")
	check(visible.node.global_position.is_equal_approx(start) and
		(visible.node.global_transform * Vector3.FORWARD).is_equal_approx(start+visible.delta*visible.fraction),
		"Shared unit line reaches the expected world endpoints")
	var geometry = visible.node.mesh
	var sample_frame := float(visible.life)*.31
	f._clean_tracers(sample_frame)
	var head: float = lerpf(visible.fraction,1.,.31)
	check(visible.node.mesh==geometry and visible.node.mesh.get_surface_count()==1 and
		(visible.node.global_transform * Vector3.FORWARD).is_equal_approx(start+visible.delta*head),
		"Travel advances by transforms, without rebuilding geometry")
	var cue_ids: Array = f.tracers.map(func(c): return c.node.get_instance_id())
	var previous_clock: float = visible.time
	f._process(.5)
	check(is_equal_approx(visible.time,previous_clock),"One render frame does not age simulation-time cues")
	for redraw in 12:
		f._process(.25)
	check(f.tracers.map(func(c): return c.node.get_instance_id())==cue_ids and is_equal_approx(visible.time,previous_clock),
		"Many render frames do not alter admission or simulation-time phase")
	var left: float = visible.time
	var before_pause: Transform3D = visible.node.global_transform
	print("before pause ids=",cue_ids," time=",left)
	fx.emit_piece(fx.plume,finish,Color(.6,.6,.6,.3),.8,Vector3.UP,.65)
	var world_cue_id: int = fx.live[0].node.get_instance_id()
	var world_left: float = fx.live[0].left
	fx.emit_piece(fx.plume,start,Color(.9,.6,.4,.6),.3,Vector3.ZERO,.10)
	fx.lamp = OmniLight3D.new()
	fx.add_child(fx.lamp)
	fx.lamp.light_energy = 2.
	fx.light_left = .05
	f.paused = true
	f._process(2.)
	f._step_field(.25)
	check(f.tracers.map(func(c): return c.node.get_instance_id())==cue_ids and is_equal_approx(visible.time,left) and visible.node.global_transform.is_equal_approx(before_pause),
		"Paused render and physics do not consume or add pending travel events")
	check(fx.live.size()==1 and fx.live[0].node.get_instance_id()==world_cue_id and
		is_equal_approx(fx.live[0].left,world_left) and fx.light_left==0. and fx.lamp.light_energy==0.,
		"Pause clears stale flash but preserves the same frozen world cue")
	print("after paused 2s ids=",f.tracers.map(func(c): return c.node.get_instance_id())," time=",visible.time)
	f.paused = false
	f.direct.focused=true
	var leader: TacticalUnit = f.units[0]
	f.hud.select_all(leader)
	f._unhandled_input(key_v())
	f._sync_effect_view()
	check(f.orders.actor==leader and f.orders.first_person,"Normal first-person handoff entered")
	check(f.tracers.map(func(c): return c.node.get_instance_id())==cue_ids and fx.live.size()==1 and
		fx.live[0].node.get_instance_id()==world_cue_id,
		"First-person switch keeps same admitted world cues and adds none")
	f.paused = true
	f._sync_effect_view()
	fx.light_left=.04
	fx.lamp.light_energy=1.7
	f.direct.handle(key_v())
	f._sync_effect_view()
	check(fx.lamp.light_energy==0.,"Leaving first-person while paused cannot hold a local light")
	f.paused = false
	check(not f.orders.actor and f.tracers.map(func(c): return c.node.get_instance_id())==cue_ids and
		fx.live[0].node.get_instance_id()==world_cue_id,"Return to RTS preserves the same worlds cues")
	f.camera.global_position=finish+Vector3.UP*9.
	f._step_field(.01)
	check(is_equal_approx(float(visible.time),left-.01) and fx.live.size()==1,
		"Resume advances by one step, with no paused-time catch-up")
	print("one resume step ids=",f.tracers.map(func(c): return c.node.get_instance_id())," time=",visible.time)
	f._step_field(.12)
	check(f.tracers.is_empty() and fx.live.size()>1 and fx.live.size()<=fx.SURFACE_LIMIT,
		"Pending admitted arrivals expire once through production clock and stay bounded")
	print("after genuine expiry trail count=",f.tracers.size()," world effects=",fx.live.size())
	var after: int = fx.live.size()
	f._step_field(.01)
	check(fx.live.size()==after,"Arrivals were not replayed")
	f.show_tracer(start,finish,0)
	var recycled = f.tracers[0]
	check(recycled.node.get_instance_id() in cue_ids and recycled.node.visible and
		is_equal_approx(float(recycled.time),float(recycled.life)) and recycled.node.mesh==geometry,
		"Reused slot restores visibility and full lifetime without recreating geometry")
	for n in 120:
		f.show_tracer(start,finish,0)
	check(f.tracers.size()==96 and f.tracers.all(func(c): return c.node.mesh==geometry),
		"Saturated normal presentation keeps the 96-slot cap and one shared unit mesh")
	f.ended=true
	f._sync_effect_view()
	check(fx.live.is_empty() and f.tracers.is_empty(),"Ended field clears pooled visual objects")
	print("Presentation lifecycle, shared geometry and normal handoff failures=",failures)
	f.free()
	quit(int(failures>0))
