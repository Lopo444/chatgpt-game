extends RefCounted
## Bounded squad memory. Records evidence from already-dispatched game
## routes; allocation itself never plans a path.
const LIMIT := 4
const WAIT := 24.
const REOPEN_WAIT := 4.
const SUBSTITUTE_HOLD := 16.
const HARD_FAILURES := [&"disconnected",&"goal_blocked",&"identical_route",&"nearby_wait"]
var blocked: Dictionary = {}
var sticky: Dictionary = {}

func expire(live: Dictionary, now: float, revision: int) -> void:
	for key in blocked.keys():
		if not live.has(key):
			blocked.erase(key)
			continue
		var entries: Dictionary = blocked[key]
		for point in entries.keys():
			var row: Dictionary = entries[point]
			if int(row.revision)!=revision:
				# A real geometry revision may have repaired the route.
				# Keep a short grace period rather than changing twice in one pass.
				row.revision=revision
				row.until=minf(float(row.until),now+REOPEN_WAIT)
			if float(row.until)<=now:
				entries.erase(point)
		if entries.is_empty():
			blocked.erase(key)
	for key in sticky.keys():
		if not live.has(key) or float(sticky[key].until)<=now:
			sticky.erase(key)

func observe(key: Vector2i, point: int, state: Dictionary, now: float, revision: int) -> bool:
	if point<0 or int(state.get("objective",-1))!=point or int(state.get("objective_failures",0))<2:
		return false
	if StringName(state.get("reason","")) not in HARD_FAILURES or int(state.get("revision",-1))!=revision:
		return false
	var entries: Dictionary = blocked.get(key,{})
	if entries.has(point):
		return true
	if entries.size()>=LIMIT:
		# Prefer retaining the most recently confirmed exclusions. Ties
		# choose the lowest point index, independent of insertion order.
		var oldest := -1
		var deadline := INF
		for old: int in entries:
			var until: float = entries[old].until
			if until<deadline or (until==deadline and old<oldest):
				oldest=old
				deadline=until
		entries.erase(oldest)
	entries[point]={"until":now+WAIT,"revision":revision}
	blocked[key]=entries
	if sticky.has(key) and int(sticky[key].point)==point:
		sticky.erase(key)
	return true

func rejected(key: Vector2i, point: int) -> bool:
	return blocked.has(key) and (blocked[key] as Dictionary).has(point)

func held(key: Vector2i) -> int:
	return int(sticky[key].point) if sticky.has(key) else -1

func lock_substitute(key: Vector2i, point: int, now: float) -> void:
	sticky[key]={"point":point,"until":now+SUBSTITUTE_HOLD}

func reset() -> void:
	blocked.clear()
	sticky.clear()

func snapshot_for(key: Vector2i, now: float) -> Array:
	var entries: Dictionary = blocked.get(key,{})
	var points := entries.keys()
	points.sort()
	var rows: Array = []
	for point: int in points:
		var remaining := float(entries[point].until)-now
		if remaining>0.:
			rows.append([point,clampf(remaining,0.,WAIT)])
	var hold: Array = []
	if sticky.has(key):
		var remaining := float(sticky[key].until)-now
		if remaining>0.:
			hold=[int(sticky[key].point),clampf(remaining,0.,SUBSTITUTE_HOLD)]
	return [rows,hold]

func restore_for(key: Vector2i, rows: Variant, hold: Variant, point_count: int, now: float, revision: int) -> void:
	if rows is Array:
		var entries: Dictionary = {}
		for i in mini(rows.size(),LIMIT):
			var row: Variant = rows[i]
			if row is Array and row.size()==2 and valid_point(row[0],point_count) and _seconds(row[1],WAIT):
				entries[int(row[0])]={"until":now+float(row[1]),"revision":revision}
		if not entries.is_empty():
			blocked[key]=entries
	if hold is Array and hold.size()==2 and valid_point(hold[0],point_count) and _seconds(hold[1],SUBSTITUTE_HOLD) and not rejected(key,int(hold[0])):
		sticky[key]={"point":int(hold[0]),"until":now+float(hold[1])}

static func valid_point(value: Variant, count: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) 		and float(value)>=0. and float(value)<count and floorf(float(value))==float(value)

func _seconds(value: Variant, cap: float) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>0. and float(value)<=cap
