extends SceneTree
const F := preload("res://scenes/tactical/rts_demo.tscn")
var errors := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		errors+=1
		printerr(message)

func run() -> void:
	var f=F.instantiate()
	f.map_size="small"
	f.map_seed=81214
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	var nav=f.navigation
	var grid: AStarGrid2D=nav.grids.vehicle
	var test := Vector2i(-1,-1)
	for y in range(3,nav.grid_size-3):
		for x in range(3,nav.grid_size-3):
			var c := Vector2i(x,y)
			if not grid.is_point_solid(c) and not grid.is_point_solid(c+Vector2i.RIGHT):
				test=c
				break
		if test.x>=0:
			break
	check(test.x>=0,"No actual clearest vehicle cell available.")
	if test.x<0:
		quit(1)
		return
	var spot: Vector3=nav.to_world(test)
	var first := {"position":spot,"radius":1.0,"destroyed":false}
	var second := {"position":spot+Vector3(1.,0.,0.),"radius":1.0,"destroyed":false}
	var supplied: Array=f.obstacles.duplicate()
	supplied.append(first)
	supplied.append(second)
	var initial_revision: int=nav.revision
	nav.refresh_blocker(first,supplied)
	check(grid.is_point_solid(test) and nav.revision==initial_revision+1,"Structure didn't add exactly one blocking revision.")
	nav.refresh_blocker(first,supplied)
	check(nav.revision==initial_revision+1,"No-op refresh incorrectly changed the topology revision.")
	nav.pits[test]=true
	nav.refresh_impact(spot,1.)
	check(not nav.pits.has(test) and grid.is_point_solid(test),"Clearing the terrain layer reopened a live obstacle.")
	nav.pits[test]=true
	first.destroyed=true
	second.destroyed=true
	nav.refresh_blocker(first,supplied)
	check(grid.is_point_solid(test),"Clearing the obstacle layer reopened a retained terrain blocker.")
	nav.refresh_impact(spot,1.)
	check(not grid.is_point_solid(test),"Cell didn't reopen after both independent blockers cleared.")
	first.destroyed=false
	second.destroyed=false
	nav.refresh_blocker(first,supplied)
	first.destroyed=true
	nav.refresh_blocker(first,supplied)
	check(grid.is_point_solid(test),"Removing one source accidentally reopened overlapping obstacle.")
	second.destroyed=true
	nav.refresh_blocker(second,supplied)
	check(not grid.is_point_solid(test),"Overlapping obstacle removal left a stale cell.")
	var sample := AStarGrid2D.new()
	sample.region=grid.region
	sample.update()
	sample.fill_solid_region(grid.region)
	var blocked := Vector2i(12,12)
	sample.set_point_solid(blocked+Vector2i(-4,-4),false)
	sample.set_point_solid(blocked+Vector2i(4,0),false)
	sample.set_point_solid(blocked+Vector2i(-1,4),false)
	check(nav.nearest_open(sample,blocked)==blocked+Vector2i(4,0),"Snap chose a scan-order corner instead of the closest valid cell.")
	sample.set_point_solid(blocked+Vector2i(4,0),true)
	sample.set_point_solid(blocked+Vector2i(5,0),false)
	check(nav.nearest_open(sample,blocked)==blocked+Vector2i(-1,4),"Snap incorrectly skipped a closer diagonal candidate.")
	sample.fill_solid_region(grid.region)
	sample.set_point_solid(Vector2i(0,3),false)
	check(nav.nearest_open(sample,Vector2i.ZERO)==Vector2i(0,3),"Border snapping lost an in-bounds cell.")
	sample.fill_solid_region(grid.region)
	check(nav.nearest_open(sample,blocked)==Vector2i(-1,-1),"Entirely blocked region invented an endpoint.")
	f.free()
	print("Core navigation topology failures=",errors)
	quit(int(errors!=0))
