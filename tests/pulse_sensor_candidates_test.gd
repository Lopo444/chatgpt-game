extends SceneTree
const Grid := preload("res://src/tactical/field_neighborhood.gd")

class Actor:
	var position := Vector3.ZERO
	var team := 0
	var active := true
	func deployed() -> bool: return active

func _initialize() -> void:
	var grid := Grid.new()
	var roster := []
	for i in 300:
		var actor := Actor.new()
		actor.position = Vector3((i%20-10)*10.+.1,0,(i/20-7)*10.+.1)
		actor.team = i%2
		roster.append(actor)
	var checks := 0
	for use_sparse in [true,false]:
		grid.use_sparse_lookup = use_sparse
		for epoch in 3:
			grid.rebuild(roster)
			var caches: Array[Dictionary] = [{},{}]
			var p := Vector3(-10.,0,-10.)
			for z in range(-9,10):
				for x in range(-9,10):
					for j in 2:
						var q := p+Vector3(x*10.+j*.1,0,z*10.)
						for side in 2:
							var expected := grid.candidates(q,65,[]).filter(func(u): return u.team==side)
							var got := grid.sensor_candidates(q,side,caches[side])
							if expected != got:
								printerr("PULSE order or membership mismatch")
								quit(1)
								return
							checks += 1
			if caches[0].size()!=Grid.SENSOR_CACHE_LIMIT or caches[1].size()!=Grid.SENSOR_CACHE_LIMIT:
				printerr("PULSE cache bound mismatch")
				quit(1)
				return
			# Snapshot stays fixed within a pass but refreshes at the next rebuild.
			var known := grid.sensor_candidates(Vector3.ZERO,0,caches[0])
			if known.is_empty():
				printerr("PULSE empty crossing witness")
				quit(1)
				return
			var witness = known.back()
			witness.position += Vector3(900.,0,0)
			if not grid.sensor_candidates(Vector3.ZERO,0,caches[0]).has(witness):
				printerr("PULSE in-pass membership changed")
				quit(1)
				return
			grid.rebuild(roster)
			if grid.sensor_candidates(Vector3.ZERO,0,{}).has(witness):
				printerr("PULSE stale membership in a new pass")
				quit(1)
				return
			witness.active = false
	print("PULSE exact ordered sensor membership passed: ",checks," queries")
	quit(0)
