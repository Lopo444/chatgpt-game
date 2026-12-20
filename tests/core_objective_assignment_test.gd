extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		errors+=1
		printerr(reason)

func run() -> void:
	root.size = Vector2i(1280,720)
	for seed: int in [81214,81213]:
		var f = FIELD.instantiate()
		f.map_seed = seed
		f.map_size = "local"
		f.strategic_region_metadata = ""
		root.add_child(f)
		f.set_process(false)
		f.set_physics_process(false)
		await physics_frame
		var squads := {}
		for u: TacticalUnit in f.units:
			u.set_physics_process(false)
			if u.team==1 and u.kind=="infantry" and not u.kit.detached:
				if not squads.has(u.kit.squad):
					squads[u.kit.squad] = []
				squads[u.kit.squad].append(u)
		check(squads.size()>=3,"Expected at least three ordinary AI squads")
		var before := {}
		for key in squads:
			var lead: TacticalUnit = squads[key][0]
			var point: Vector3 = f.tactics.objective(f,lead,f.red_spawn)
			var idx: int = f.objectives.objectives.find_custom(func(o): return o.position==point)
			before[idx] = int(before.get(idx,0))+1
		f.tactics.coordinate(f)
		var original: Dictionary = f.tactics.objective_claims.duplicate()
		var after := {}
		for key: Vector2i in original:
			if key.x==1:
				after[original[key]] = int(after.get(original[key],0))+1
		print("OBJECTIVE_LOADDIST seed=",seed," squads=",squads.size()," stock=",before," balanced=",after)
		check(after.size()>=2 and after.size()>before.size(),"Allocation did not spread initial generated squads")
		for i in 10:
			f.tactics.coordinate(f)
		check(f.tactics.objective_claims==original,"Repeated unchanged snapshots churned assignments")
		# Snapshot using game API; JSON turns integer fields into numbers.
		var snap: Dictionary = JSON.parse_string(JSON.stringify(f.snapshot_field()))
		var restored = FIELD.instantiate()
		restored.map_seed = seed
		restored.map_size = "local"
		restored.strategic_region_metadata = ""
		root.add_child(restored)
		restored.set_process(false)
		restored.set_physics_process(false)
		restored.restore_field(snap)
		restored.tactics.coordinate(restored)
		check(restored.tactics.objective_claims==original,"Normal save round trip changed automatic claims")
		snap.erase("objective_claims")
		restored.restore_field(snap)
		check(restored.tactics.objective_claims.is_empty(),"Old save inherited unrelated automatic claims")
		restored.tactics.coordinate(restored)
		check(restored.tactics.objective_claims==original,"Old save did not rebuild deterministically")
		restored.queue_free()
		await process_frame
		var roster: Array = f.units.duplicate()
		f.units.reverse()
		f.tactics.coordinate(f)
		check(f.tactics.objective_claims==original,"Permuting roster traversal changed automatic claims")
		f.units.assign(roster)
		# Exercise existing route submission/physics instead of interpreting
		# a successful allocation as movement.
		var movers: Array[TacticalUnit] = []
		for i in 4:
			f.tactics.advance(f)
		for k in squads:
			for u: TacticalUnit in squads[k]:
				if not u.path.is_empty():
					movers.append(u)
		check(movers.size()>=squads.size(),"Most planned squads must produce actual paths")
		var pos: Dictionary = {}
		for u in movers:
			pos[u] = u.position
			u.set_physics_process(true)
		f.paused = false
		for i in 45:
			await physics_frame
			f._step_field(1./60.)
		var moved := 0
		for u in movers:
			moved+=int(u.position.distance_to(pos[u])>0.3)
		check(moved>=squads.size(),"Native game movement did not follow objective orders")
		var claimed_key := Vector2i(1,squads.keys()[0])
		var actor: TacticalUnit = squads[claimed_key.y][0]
		var old_point: int = original[claimed_key]
		f.objectives.objectives[old_point].owner=1
		for u in squads[claimed_key.y]:
			u.position = f.red_spawn
		f.tactics.coordinate(f)
		check(f.tactics.objective_claims.get(claimed_key,-1)!=old_point,"Captured objective retained an automatic Advance claim")
		var command := actor.position+Vector3(8.,0.,3.)
		actor.intent = command
		actor.possessed = true
		for u in squads[claimed_key.y]:
			if u!=actor:
				u.intent = command
		f.tactics.coordinate(f)
		check(not f.tactics.objective_claims.has(claimed_key),"An entirely controlled squad retained an automatic claim")
		for i in 4:
			f.tactics.advance(f)
		check(actor.intent==command,"Automatic dispatch overrode possessed actor")
		var blue: Array = f.units.filter(func(u): return u.team==0 and u.kind=="infantry")
		var commander: TacticalUnit = blue[0]
		var follow_key := Vector2i(0,commander.kit.squad)
		for u in blue:
			if u.kit.squad==commander.kit.squad:
				u.autonomy = 2
		f.tactics.coordinate(f)
		check(f.tactics.objective_claims.has(follow_key),"Autonomous blue squad should get a claim")
		f.orders.actor = commander
		f.orders.follow = true
		f.tactics.coordinate(f)
		check(not f.tactics.objective_claims.has(follow_key),"Following the player must suspend the squad's own claim")
		f.orders.actor = null
		print("OBJECTIVE_LIVE seed=",seed," native_movement=",moved,"/",movers.size())
		f.queue_free()
		await process_frame
	print("CORE_OBJECTIVE_ASSIGNMENT errors=",errors)
	quit(int(errors>0))