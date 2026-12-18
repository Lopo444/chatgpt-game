extends RefCounted
## Stable obstacle indices belong to a particular generation seed. A crater
## changes one navigation cell; adjacent road links retain the original cost.
const B = preload("res://src/tactical/ballistics.gd")
var craters := {}
var rubble := {}
var smoke_tick := 0.

func crater(f, point: Vector3) -> void:
	var cell: Vector2i = f.navigation.to_cell(point)
	if craters.has(cell) or craters.size()>=256:
		return
	var p := point
	p.y = f.terrain_height_at(p)
	craters[cell] = B.pack(p)
	for kind in f.navigation.grids:
		var grid: AStarGrid2D = f.navigation.grids[kind]
		grid.set_point_weight_scale(cell,maxf(3.,grid.get_point_weight_scale(cell)))
		f.navigation.paths[kind].clear()
	var mark := MeshInstance3D.new()
	var bowl := CylinderMesh.new()
	bowl.top_radius = 1.8
	bowl.bottom_radius = 2.4
	bowl.height = .19
	mark.mesh = bowl
	var dirt := StandardMaterial3D.new()
	dirt.albedo_color = Color("423528")
	mark.material_override = dirt
	mark.position = p
	f.add_child(mark)
	var chunks = preload("res://src/tactical/structure_damage.gd").scatter()
	mark.add_child(chunks)
	chunks.position.y = .12
	f.terrain_services.register_cover(p,3.,.86)

func remove_cover(f,index: int) -> void:
	if index<0 or index>=f.obstacles.size():
		return
	var item: Dictionary = f.obstacles[index]
	if item.get("kind")!="rock" or item.destroyed or not item.has("node"):
		return
	rubble[str(index)] = true
	item.node.hide()
	item.node.set_deferred("collision_layer",0)
	item.node.set_deferred("collision_mask",0)
	for feature in f.terrain_services.cover_features:
		if feature.position==item.position:
			f.terrain_services.cover_features.erase(feature)
			break
	f.notify_structure_destroyed(index,false)

func add_smoke(f,point: Vector3,radius: float,duration: float) -> void:
	if f.intel.smoke.size()>=24:
		f.intel.smoke.pop_front()
	f.intel.smoke.append({"p":B.pack(point),"radius":radius,"until":f.time_elapsed+duration})

func present(f) -> void:
	if f.intel.smoke.is_empty() or f.time_elapsed<smoke_tick or DisplayServer.get_name()=="headless":
		return
	smoke_tick = f.time_elapsed+.48
	for cloud in f.intel.smoke:
		var point := B.vec(cloud.p)
		if not f.effects.nearby(point,175):
			continue
		for i in 4:
			var offset: Vector3 = Vector3.RIGHT.rotated(Vector3.UP,i*PI*.5)*cloud.radius*.38
			f.effects.emit_piece(f.effects.plume,point+offset+Vector3.UP*1.7,Color(.46,.47,.46,.82),cloud.radius*1.55,Vector3.UP*.9,1.65)

func snapshot(f) -> Dictionary:
	var walls := []
	for i in f.obstacles.size():
		var o: Dictionary = f.obstacles[i]
		if o.has("garrison") and o.garrison.integrity<100:
			walls.append([i,o.garrison.integrity])
	return {"seed":f.map_seed,"holes":craters.values().duplicate(true),"removed":rubble.keys(),"walls":walls}

func restore(f,marks: Dictionary, buildings: bool) -> void:
	if marks.get("seed")!=f.map_seed:
		return
	for p in marks.holes:
		crater(f,B.vec(p))
	for index in marks.removed:
		remove_cover(f,int(index))
	if buildings:
		for row in marks.walls:
			f.damage_structure(int(row[0]),100-int(row[1]),false)

static func valid(m) -> bool:
	if not m is Dictionary or not B.number(m.get("seed")):
		return false
	for k in ["holes","removed","walls"]:
		if not m.get(k) is Array or m[k].size()>4096:
			return false
	for p in m.holes:
		if not B.vector(p):
			return false
	for key in m.removed:
		if not key is String or not key.is_valid_int():
			return false
	for w in m.walls:
		if not w is Array or w.size()!=2 or not GameState.Forces.whole(w[0]) or not GameState.Forces.whole(w[1]) or w[1]>100:
			return false
	return true
