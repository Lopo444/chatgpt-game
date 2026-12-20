extends RefCounted
## Group slots are allocated in game-space and committed only after path validation.
const MAX_ROUTE_ATTEMPTS := 4
enum Formation { AUTO, COLUMN, LINE }
const FORMATION_NAMES := ["Auto", "Column", "Line"]
const OFFSETS := [
	Vector2i.ZERO,
	Vector2i(0,1),Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),
	Vector2i(-1,1),Vector2i(1,1),Vector2i(-1,-1),Vector2i(1,-1),
	Vector2i(0,2),Vector2i(-2,0),Vector2i(2,0),Vector2i(0,-2),
	Vector2i(-2,1),Vector2i(2,1),Vector2i(-1,2),Vector2i(1,2),
	Vector2i(-2,-1),Vector2i(2,-1),Vector2i(-1,-2),Vector2i(1,-2),
	Vector2i(-2,2),Vector2i(2,2),Vector2i(-2,-2),Vector2i(2,-2),
]

static func plan(field, target: Vector3) -> Dictionary:
	var nav = field.navigation
	var actors: Array[Dictionary] = []
	var selected_ids := {}
	var centroid := Vector3.ZERO
	var base_gap: float = maxf(4.4,nav.cell_size*.84)
	for unit: TacticalUnit in field.selected:
		if not is_instance_valid(unit) or not unit.deployed() or unit.team!=0 or selected_ids.has(unit.tactical_id):
			continue
		selected_ids[unit.tactical_id]=true
		var start := unit.global_position
		if unit.seated and unit.shelter>=0 and unit.shelter<field.obstacles.size():
			start=field.doorway_point(field.obstacles[unit.shelter],unit.doorway)
		start.y=0.
		if unit.kind=="vehicle":
			base_gap=maxf(base_gap,6.8)
		centroid+=start
		actors.append({"unit":unit,"start":start,"id":unit.tactical_id})
	var result := {"accepted":[],"route_attempts":0,"fallbacks":0,"lanes":0,"compressed":false}
	if actors.is_empty() or not target.is_finite():
		return result
	centroid/=actors.size()
	var forward:=target-centroid
	forward.y=0.
	forward=Vector3.FORWARD if forward.length_squared()<.04 else forward.normalized()
	var lateral:=Vector3(-forward.z,0.,forward.x)
	actors.sort_custom(func(a,b):
		var first: float=a.start.dot(forward)
		var second: float=b.start.dot(forward)
		return first>second if not is_equal_approx(first,second) else a.id<b.id)
	var natural_columns:=ceili(sqrt(float(actors.size())))
	# Requested frontage changes only the next accepted ground order.
	# The live corridor and distinct-slot checks still own the final fit.
	var mode: int = field.orders.formation_mode
	match mode:
		Formation.COLUMN: natural_columns = mini(2,actors.size())
		Formation.LINE: natural_columns = mini(8,actors.size())
	# The lead's reachable corridor controls width. A zero-width report
	# describes a traversable single-file grid path, not an open field.
	var lead: Dictionary=actors[0]
	var probe: Array[Vector3]=nav.route(lead.start,target,lead.unit.kind)
	var corridor: float=nav.corridor_width(probe,lead.unit.kind)
	var columns:=natural_columns
	var spacing: float=base_gap*clampf(float(field.orders.spacing),.65,2.0)
	if not probe.is_empty():
		columns=clampi(floori(corridor/maxf(base_gap,4.)),1,natural_columns)
		if columns<natural_columns:
			spacing=base_gap
	result.lanes=columns
	result.compressed=columns<natural_columns
	var claimed := {}
	# Respect idle allied occupants without using hidden opponents as a query.
	for ally: TacticalUnit in field.units:
		if ally.team==0 and ally.deployed() and not ally.seated and not selected_ids.has(ally.tactical_id) and ally.path_index>=ally.path.size():
			claimed[nav.to_cell(ally.global_position)]=true
	for rank_start in range(0,actors.size(),columns):
		var rank:=actors.slice(rank_start,mini(rank_start+columns,actors.size()))
		rank.sort_custom(func(a,b):
			var first: float=a.start.dot(lateral)
			var second: float=b.start.dot(lateral)
			return first<second if not is_equal_approx(first,second) else a.id<b.id)
		for lane in rank.size():
			var row: Dictionary=rank[lane]
			var unit: TacticalUnit=row.unit
			var grid: AStarGrid2D=nav.grids[unit.kind]
			var ideal:=target+lateral*((float(lane)-(rank.size()-1)*.5)*spacing)-forward*floorf(float(rank_start)/columns)*spacing
			var edge: float=field.battlefield_half-2.
			ideal.x=clampf(ideal.x,-edge,edge)
			ideal.z=clampf(ideal.z,-edge,edge)
			var cell: Vector2i=nav.to_cell(ideal)
			var tries:=0
			for offset: Vector2i in OFFSETS:
				var next:=cell+offset
				if not grid.region.has_point(next) or grid.is_point_solid(next) or claimed.has(next):
					continue
				var goal: Vector3=ideal if offset==Vector2i.ZERO else nav.to_world(next)
				if absf(goal.x)>edge or absf(goal.z)>edge:
					continue
				tries+=1
				result.route_attempts+=1
				var risk: Dictionary=field.tactics.risks[0] if unit.autonomy>0 else {}
				var path: Array[Vector3]=nav.route(row.start,goal,unit.kind,lane,rank.size(),risk)
				var valid: bool=nav.to_cell(row.start)==next if path.is_empty() else nav.to_cell(path.back())==next
				if valid:
					if path.is_empty() or not path.back().is_equal_approx(goal):
						path.append(goal)
					result.accepted.append({"unit":unit,"path":path,"goal":goal,"lane":lane})
					claimed[next]=true
					result.fallbacks+=int(offset!=Vector2i.ZERO)
					break
				if tries>=MAX_ROUTE_ATTEMPTS:
					break
	return result