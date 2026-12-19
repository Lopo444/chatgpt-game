extends RefCounted
## Each booking holds capacity during travel. The unit tracks arrival.
var capacity := 0
var entrances: Array[Vector3] = []
var openings: Array[Vector3] = []
var occupants := {}
var blocked := -1
var integrity := 100

func _init(body: Node3D, size: Vector3, slots: int) -> void:
	capacity = slots
	for pair in [["Entrances",entrances],["Openings",openings]]:
		var group := body.find_child(pair[0],true,false)
		if group:
			for marker in group.get_children():
				if marker is Marker3D:
					pair[1].append(body.to_local(marker.global_position))
	if entrances.is_empty():
		entrances.append(Vector3(0,0,size.z/2+1))
		entrances.append(Vector3(0,0,-size.z/2-1))

	if openings.is_empty():
		for direction in [Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK,Vector3.LEFT]:
			openings.append(direction*size*0.51+Vector3.UP*1.3)

func reserve(id: int, side: int, entrance: int) -> bool:
	if entrance==blocked or integrity<=0 or entrance<0 or entrance>=entrances.size() or occupants.has(id):
		return false
	if occupants.size()>=capacity or (not occupants.is_empty() and not occupants.values().has(side)):
		return false
	occupants[id] = side
	return true

func release(id: int) -> bool:
	return occupants.erase(id)

func damage(amount: int) -> Array:
	integrity = maxi(0,integrity-maxi(0,amount))
	if integrity>0:
		return []
	var released := occupants.keys()
	occupants.clear()
	return released
