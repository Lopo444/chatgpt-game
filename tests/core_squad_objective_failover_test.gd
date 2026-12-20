extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const MEMORY := preload("res://src/tactical/squad_objective_recovery.gd")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, reason: String) -> void:
	if not ok:
		errors+=1
		printerr(reason)

func bounded_memory() -> void:
	var memory := MEMORY.new()
	var key := Vector2i(1,5)
	var proof := {"objective":0,"objective_failures":2,"reason":"disconnected","revision":7}
	check(not memory.observe(key,0,proof,10.,6),"An obsolete topology observation is not evidence.")
	proof.reason="budget_wait"
	check(not memory.observe(key,0,proof,10.,7),"A budget yield is not evidence that the objective cannot be reached.")
	proof.reason="disconnected"
	for index in 7:
		proof.objective=index
		memory.observe(key,index,proof,10.+index,7)
	check(memory.blocked[key].size()==MEMORY.LIMIT and memory.rejected(key,6),"Per-squad history must be bounded.")
	memory.lock_substitute(key,10,17.)
	var row := memory.snapshot_for(key,20.)
	var loaded := MEMORY.new()
	loaded.restore_for(key,row[0],row[1],15,100.,42)
	check(loaded.rejected(key,6) and loaded.held(key)==10,"Remaining exclusions and a substitute hold should survive codec round trip.")
	loaded.expire({key:true},101.,43)
	check(loaded.rejected(key,6),"Revision wakeup gets a short non-oscillating grace.")
	loaded.expire({key:true},105.1,43)
	check(not loaded.rejected(key,6) and loaded.held(key)==10,"A reopened route can be reconsidered without bouncing a healthy substitute.")
	loaded.expire({},106.,43)
	check(loaded.blocked.is_empty() and loaded.sticky.is_empty(),"Lost squads cannot retain stale memory.")

func run() -> void:
	bounded_memory()
	var field=FIELD.instantiate()
	field.map_seed=81214
	field.map_size="local"
	field.strategic_region_metadata=""
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	await physics_frame
	field.tactics.coordinate(field)
	var key := Vector2i(-1,-1)
	for candidate: Vector2i in field.tactics.objective_claims:
		if candidate.x==1:
			key=candidate
			break
	if key.x<0:
		printerr("Need an ordinary generated automatic squad.")
		field.free()
		quit(2)
		return
	var lead: TacticalUnit=field.tactics.plans[key].free_lead
	var original: int=field.tactics.objective_claims[key]
	var old_goal: Vector3=field.objectives.objectives[original].position
	var navigation=field.navigation
	var grid: AStarGrid2D=navigation.grids.infantry
	var destination: Vector2i=navigation.to_cell(old_goal)
	grid.set_point_solid(destination,true)
	# Drive exactly the same initial route and timer used by the normal
	# controller; no fabricated failure state or extra route reads.
	field.tactics.recovery.begin_slice()
	field.tactics.recovery.dispatch(field,lead,old_goal,true,false,original)
	check(lead.auto_route.get("objective",-1)==original and lead.auto_route.get("objective_failures",0)==1,
		"First native failure should retain its explicit objective provenance.")
	field.tactics.coordinate(field)
	check(field.tactics.objective_claims.get(key,-1)==original,"One failure must not reshuffle the allocation.")
	field.time_elapsed=lead.auto_route.next+.01
	field.tactics.recovery.begin_slice()
	field.tactics.recovery.pending(field,lead)
	check(lead.auto_route.get("objective_failures",0)==2,"Second real failure should be visible to the squad decision.")
	var before: int=field.tactics.recovery.queries
	field.tactics.coordinate(field)
	var replacement: int=field.tactics.objective_claims.get(key,-1)
	check(replacement>=0 and replacement!=original and field.tactics.squad_recovery.rejected(key,original),
		"A failed objective must be quarantined and replaced.")
	for i in 5:
		field.tactics.coordinate(field)
	check(field.tactics.objective_claims.get(key,-1)==replacement and field.tactics.recovery.queries==before,
		"Rebuilding the decision must neither oscillate nor query candidate routes.")
	# Use the regular decision slice so the stale parked retry has to be
	# retired before the substitute can be dispatched.
	field.tactics.cohort=lead.tactical_id%4
	field.tactics.advance(field)
	check(lead.auto_route.get("objective",-1)==replacement and lead.auto_route.get("reason","")=="active"
		and not lead.path.is_empty(),"The normal native squad slice must adopt a reachable substitute, not retry the old goal.")
	var snapshot: Dictionary=JSON.parse_string(JSON.stringify(field.snapshot_field()))
	var history: Array=field.tactics.objective_snapshot(field.time_elapsed)
	var nav_before: int=navigation.revision
	for i in field.obstacles.size():
		var item: Dictionary=field.obstacles[i]
		if item.has("garrison") and not item.destroyed:
			snapshot.structures.append([i,0,[]])
			break
	field.restore_field(snapshot)
	check(navigation.revision>nav_before,"Test did not reconstruct changed geometry during restore.")
	check(lead.auto_route.get("revision",-1)==navigation.revision,"Loaded route evidence used the pre-restore navigation revision.")
	field.tactics.coordinate(field)
	check(field.tactics.objective_claims.get(key,-1)==replacement
		and field.tactics.squad_recovery.rejected(key,original)
		and field.tactics.objective_snapshot(field.time_elapsed)==history,
		"Actual field serialization must restore the same substitute and remaining rejection.")
	var active_path: Array[Vector3]=lead.path.duplicate()
	var queries: int=field.tactics.recovery.queries
	check(not field.tactics.recovery.pending(field,lead,original) and lead.path==active_path,
		"A newer objective canceled a still-safe active route.")
	var changed_cell: Vector2i=navigation.to_cell(active_path.front())
	grid.set_point_solid(changed_cell,true)
	check(not field.tactics.recovery.pending(field,lead,original) and lead.path.is_empty() and field.tactics.recovery.queries==queries,
		"An obsolete and now blocked active route spent a retry on its old objective.")
	grid.set_point_solid(changed_cell,false)
	for unit: TacticalUnit in field.units:
		if unit.team==key.x and unit.kind=="infantry" and unit.kit.squad==key.y:
			unit.intent=unit.position+Vector3(6.,0.,2.)
	var authored:=lead.intent
	field.tactics.coordinate(field)
	field.tactics.advance(field)
	check(lead.intent==authored and not field.tactics.objective_claims.has(key),
		"Player-authored squad intent must suppress autonomous reachability reassignment.")
	field.free()
	await process_frame
	print("CORE_SQUAD_OBJECTIVE_FAILOVER errors=",errors)
	quit(int(errors>0))
