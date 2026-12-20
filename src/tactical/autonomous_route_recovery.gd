extends RefCounted
## Game-only AI route retries. Does not operate on player-issued routes.
const SEARCH_BUDGET := 8
const FRESH_SEARCH_BUDGET := 12
const LOOKAHEAD := 3
const SquadPolicy := preload("res://src/tactical/squad_objective_recovery.gd")
const DELAYS := [2.,4.,8.]
var remaining := SEARCH_BUDGET
var fresh_remaining := -1
var fresh_deferred := 0
var queries := 0
var retry_queries := 0
var reasons := {}

func begin_slice(busy := false) -> void:
	remaining = SEARCH_BUDGET
	fresh_remaining = FRESH_SEARCH_BUDGET if busy else -1

func eligible(_field, unit: TacticalUnit, follow: bool) -> bool:
	return not follow and not unit.possessed and unit.shelter<0 and not unit.intent.is_finite() and (unit.team==1 or unit.autonomy==2) and unit.task not in ["Aid","Hold"]

func pending(field, unit: TacticalUnit, current_objective := -2) -> bool:
	var state := unit.auto_route
	var nav = field.navigation
	var now: float = field.time_elapsed
	if state.reason not in ["active","nearby"]:
		if now>=state.next or (now>=state.min_next and _revision(nav)!=state.revision):
			dispatch(field,unit,state.goal,state.attack,true)
		return true
	if unit.path_index>=unit.path.size():
		if state.reason=="nearby":
			_park(field,unit,state.goal,state.attack,int(state.failures),"nearby_wait",int(state.get("objective",-1)),_objective_failures(state,nav))
			return true
		unit.auto_route.clear()
		return false
	var index := unit.path_index
	var grid: AStarGrid2D = nav.grids[unit.kind]
	var previous: Vector2i = nav.to_cell(unit.position)
	var invalid := false
	for i in range(index,mini(unit.path.size(),index+LOOKAHEAD)):
		var cell: Vector2i = nav.to_cell(unit.path[i])
		var delta := cell-previous
		if grid.is_point_solid(cell) or (absi(delta.x)==1 and absi(delta.y)==1 and (grid.is_point_solid(Vector2i(cell.x,previous.y)) or grid.is_point_solid(Vector2i(previous.x,cell.y)))):
			invalid = true
			break
		previous = cell
	var old_objective := int(state.get("objective",-1))
	if (invalid or unit.stuck_seconds>=2.) and current_objective!=-2 and old_objective>=0 and current_objective!=old_objective:
		# Allow an existing safe path to finish. Once invalid, its obsolete
		# authority must not consume a retry or write a new stale route.
		field.release_route_reservation(unit.tactical_id)
		unit.order_move([],false)
		unit.auto_route.clear()
		_note("obsolete_objective")
		return false
	if invalid and remaining<=0:
		_park(field,unit,state.goal,state.attack,int(state.get("failures",0)),"budget_wait",int(state.get("objective",-1)),_objective_failures(state,nav))
		return true
	if invalid or unit.stuck_seconds>=2.:
		_note("changed_segment" if invalid else "stalled")
		dispatch(field,unit,state.goal,state.attack,true)
		return true
	return false

func dispatch(field, unit: TacticalUnit, goal: Vector3, attack: bool, retry: bool, objective_index := -1) -> void:
	var nav = field.navigation
	var state := unit.auto_route
	var grid: AStarGrid2D = nav.grids[unit.kind]
	var now: float = field.time_elapsed
	var failures: int = state.get("failures",0) if retry else 0
	var objective := int(state.get("objective",-1)) if retry else objective_index
	var objective_failures := _objective_failures(state,nav) if retry else 0
	var status := "goal_blocked"
	var destination: Vector2i = nav.to_cell(goal)
	var from: Vector2i = nav.to_cell(unit.position)
	var route: Array[Vector3] = []
	if retry and remaining<=0:
		# Keep an existing safe route on budget exhaustion. An idle actor waits
		# silently for the next eligible cohort rather than taking a stale path.
		return
	var finish := goal
	if retry and failures>=2 and grid.is_point_solid(destination):
		var best_distance := INF
		for direction in [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN,
				Vector2i(-1,-1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(1,1)]:
			var cell: Vector2i = destination+direction
			if not grid.region.has_point(cell) or grid.is_point_solid(cell):
				continue
			var distance := float((cell-from).length_squared())
			if distance<best_distance:
				finish = nav.to_world(cell)
				best_distance = distance
		if best_distance<INF:
			destination = nav.to_cell(finish)
	if not grid.is_point_solid(destination) and (destination==from or not grid.is_point_solid(from)):
		if destination==from and finish!=goal:
			_park(field,unit,goal,attack,failures,"nearby_wait",objective,objective_failures)
			return
		if destination==from:
			route.append(finish)
		else:
			if not retry and fresh_remaining==0:
				# No route/goal state was committed. A later cohort can submit it.
				fresh_deferred+=1
				return
			if not retry and fresh_remaining>0:
				fresh_remaining-=1
			if retry:
				remaining-=1
				retry_queries+=1
			queries+=1
			var risk: Dictionary = field.tactics.risks[unit.team] if unit.autonomy>0 else {}
			route = nav.route(unit.position,finish,unit.kind,0,1,risk)
		status = "disconnected"
		if not route.is_empty():
			var previous: Array[Vector3] = unit.path.slice(unit.path_index)
			# A stalled unit receiving the identical suffix still has no new progress.
			if retry and unit.stuck_seconds>=2. and route==previous:
				status = "identical_route"
			else:
				unit.order_move(nav.reserve_route(unit.tactical_id,route,unit.speed,now),attack)
				unit.auto_route = {"goal":goal,"reason":"active" if finish==goal else "nearby",
					"attack":attack,"failures":0 if finish==goal else failures}
				if objective>=0:
					unit.auto_route.objective=objective
					unit.auto_route.objective_failures=0 if finish==goal else objective_failures
					unit.auto_route.revision=_revision(nav)
				_note("nearby_goal" if finish!=goal else ("recovered" if retry else "started"))
				return
	elif grid.is_point_solid(from):
		status = "source_blocked"
	_park(field,unit,goal,attack,failures,status,objective,objective_failures)

func _park(field, unit: TacticalUnit, goal: Vector3, attack: bool, failures: int, status: String, objective := -1, objective_failures := 0) -> void:
	var now: float = field.time_elapsed
	# Hold only this dispatch's own movement. Never release another source's order.
	field.release_route_reservation(unit.tactical_id)
	unit.order_move([],false)
	unit.move_goal = unit.position
	unit.auto_route = {"goal":goal,"attack":attack,"reason":status,"failures":mini(failures+int(status!="budget_wait"),3),
		"next":now+(0. if status=="budget_wait" else DELAYS[mini(failures,2)]+float(unit.tactical_id%5)*.1),"min_next":now+1.,"revision":_revision(field.navigation)}
	if objective>=0:
		unit.auto_route.objective=objective
		unit.auto_route.objective_failures=mini(3,objective_failures+int(StringName(status) in SquadPolicy.HARD_FAILURES))
	_note(status)

func _note(reason: String) -> void:
	reasons[reason] = int(reasons.get(reason,0))+1
func _objective_failures(state: Dictionary, nav) -> int:
	return int(state.get("objective_failures",0)) if int(state.get("revision",-1))==_revision(nav) else 0

func _revision(nav) -> int:
	# Optional when verifying this change alone on an older navigation grid.
	var value: Variant = nav.get("revision")
	return int(value) if value is int else 0

func snapshot(unit: TacticalUnit, now: float) -> Array:
	var row := unit.auto_route
	if row.is_empty() or unit.possessed or unit.intent.is_finite():
		return []
	var p: Vector3 = row.goal
	var result: Array = [[p.x,p.y,p.z],row.attack,row.reason,int(row.get("failures",0)),
		maxf(0.,float(row.get("next",now))-now),maxf(0.,float(row.get("min_next",now))-now),unit.stuck_seconds]
	if row.has("objective"):
		result.append(int(row.objective))
		result.append(clampi(int(row.get("objective_failures",0)),0,3))
	return result

func restore(unit: TacticalUnit, row: Variant, now: float, nav) -> void:
	if not row is Array or row.size() not in [7,9] or not row[0] is Array or row[0].size()!=3 or not row[1] is bool:
		return
	for i in [3,4,5,6]:
		if not _finite_number(row[i]):
			return
	for value in row[0]:
		if not _finite_number(value):
			return
	if row[2] not in ["active","nearby","nearby_wait","budget_wait","disconnected","goal_blocked","source_blocked","identical_route"]:
		return
	unit.auto_route = {"goal":Vector3(row[0][0],row[0][1],row[0][2]),"attack":row[1],"reason":row[2],
		"failures":clampi(int(row[3]),0,3),"next":now+clampf(row[4],0.,8.4),
		"min_next":now+clampf(row[5],0.,1.),"revision":_revision(nav)}
	if row.size()==9 and _finite_number(row[7]) and _finite_number(row[8]) and row[7]>=0 and row[7]<2147483647 and floorf(float(row[7]))==float(row[7]):
		unit.auto_route.objective=int(row[7])
		unit.auto_route.objective_failures=clampi(int(row[8]),0,3)
	unit.stuck_seconds = clampf(row[6],0.,10.)
	if row[2] not in ["active","nearby"]:
		unit.move_goal = unit.position

func _finite_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))