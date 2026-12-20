extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const GROUP := preload("res://src/tactical/group_navigation.gd")
var failures := 0
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	root.size=Vector2i(1280,720)
	for seed: int in [81214,81213,81219]:
		var f=FIELD.instantiate()
		f.map_seed=seed
		f.map_biome="temperate" if seed==81214 else "forest"
		f.map_size="local"
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		await physics_frame
		var roster: Array=f.units.filter(func(u): return u.team==0 and u.kind=="infantry" and u.deployed())
		for unit: TacticalUnit in f.units:
			unit.stance=0
			unit.autonomy=0
			if unit.team==1:
				unit.exited=true
				unit.collision_layer=0
				unit.collision_mask=0
		f.hud.select_group(roster)
		f.direct.focused=true
		f.paused=false
		var nav=f.navigation
		var origin: Vector3=roster[0].position
		var winner: Vector3=Vector3.INF
		var best:=INF
		for direction: int in 16:
			var p:= origin+Vector3.RIGHT.rotated(Vector3.UP,TAU*float(direction)/16.)*55.
			p.y=f.terrain_height_at(p)
			var plan:=GROUP.plan(f,p)
			if plan.accepted.size()!=roster.size():
				continue
			var widths: Array=[]
			for row: Dictionary in plan.accepted:
				widths.append(nav.corridor_width(row.path,row.unit.kind))
			var score: float=0.
			for x: float in widths:
				score+=x
			if score<best:
				best=score
				winner=p
		if not winner.is_finite():
			printerr("CAUSEWAY no route seed=",seed)
			quit(2)
			return
		f.camera.global_position=winner+Vector3.UP*90.
		f.camera.look_at(winner,Vector3.FORWARD)
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_RIGHT
		e.pressed=true
		e.position=f.camera.unproject_position(winner)
		var targets := {}
		var marker: Vector3=f._ground_at(e.position)
		for row: Dictionary in GROUP.plan(f,marker).accepted:
			targets[row.unit.tactical_id]=row.goal
		f._unhandled_input(e)
		var accepted:=roster.filter(func(u): return u.intent.is_finite())
		print("CAUSEWAY assigned seed=",seed," count=",accepted.size(),"/",roster.size()," bottleneck score=",best," click=",winner)
		if accepted.size()!=roster.size() or targets.size()!=roster.size():
			failures+=1
		var serials := {}
		var masks := {}
		for u: TacticalUnit in accepted:
			serials[u.tactical_id]=u.movement_serial
			masks[u.tactical_id]=[u.collision_layer,u.collision_mask]
		for step in 1440:
			await physics_frame
			f._step_field(1./60.)
			if step==1439:
				var gaps: Array[float]=[]
				var outliers: Array=[]
				for u: TacticalUnit in accepted:
					if u.move_goal!=targets.get(u.tactical_id,Vector3.INF) or u.movement_serial!=serials[u.tactical_id] \
							or [u.collision_layer,u.collision_mask]!=masks[u.tactical_id]:
						printerr("CAUSEWAY changed an assigned goal, ownership, or collision mask: ",u.tactical_id)
						failures+=1
					var v:=u.position-u.move_goal
					var gap:=Vector2(v.x,v.z).length()
					gaps.append(gap)
					if gap>=u.arrival_tolerance+.25:
						outliers.append([u.tactical_id,snappedf(gap,.01),u.path_index,u.path.size(),str(u.position.snapped(Vector3.ONE*.01)),str(u.move_goal.snapped(Vector3.ONE*.01)),snappedf(u.stuck_seconds,.01)])
				print("CAUSEWAY seed=",seed," sec=",(step+1)/60," arrived=",accepted.size()-outliers.size(),"/",accepted.size()," max=",gaps.max()," outside=",JSON.stringify(outliers))
				if not outliers.is_empty():
					failures+=1
		f.free()
		await process_frame
	print("CAUSEWAY errors=",failures)
	quit(int(failures!=0))