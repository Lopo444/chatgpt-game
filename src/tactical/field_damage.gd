extends RefCounted
## Stable obstacle indices and ordered, versioned impact records belong to one site.
const B = preload("res://src/tactical/ballistics.gd")
var craters := {}
var rubble := {}
var smoke_tick := 0.
var hulls := {}
var fallen := {}

# Abandonment retires the unit. Its hull becomes inert terrain with no inventory.
func abandon(f,u) -> void:
	u.abandoned = true
	u.task = "Abandoned"
	u.collision_layer = 0
	u.collision_mask = 0
	u.hide()
	f.release_route_reservation(u.tactical_id)
	f.selected.erase(u)
	wreck(f,{"p":B.pack(u.position),"item":u.kit.item,"yaw":u.kit.facing,"team":u.team})

func wreck(f,row: Dictionary) -> void:
	var p := B.vec(row.p)
	var cell: Vector2i = f.navigation.to_cell(p)
	if hulls.has(cell) or hulls.size()>=96:
		return
	hulls[cell] = row.duplicate(true)
	var body := StaticBody3D.new()
	body.position = p
	body.rotation.y = row.yaw
	var collider := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.height = 2.2
	shape.radius = 2.05
	collider.shape = shape
	collider.position.y = 1.1
	body.add_child(collider)
	var definition: Dictionary = f.catalog.equipment[row.item]
	var scene: PackedScene = definition.variants[0] if row.team==1 and definition.variants else definition.visual
	if scene:
		var model := scene.instantiate()
		var scorched := StandardMaterial3D.new()
		scorched.albedo_color = Color("423c36")
		for mesh in model.find_children("*","MeshInstance3D",true,false):
			mesh.material_override = scorched
		body.add_child(model)
	else:
		var box := MeshInstance3D.new()
		var hull := BoxMesh.new()
		hull.size = Vector3(2.8,2.,4.3)
		box.mesh = hull
		box.position.y = 1.
		body.add_child(box)
	f.add_child(body)
	var item := {"position":p,"radius":shape.radius,"kind":"metal","destroyed":false,"node":body}
	f.obstacles.append(item)
	f.neighborhood.index_one(item)
	f.navigation.refresh_blocker(item,f.obstacles)
	f.terrain_services.register_cover(p,4.,.52)


func material_at(f,p: Vector3, surface: String) -> String:
	if surface=="concrete":
		for o in f.neighborhood.local_obstacles(p):
			if o.has("garrison") and o.position.distance_squared_to(p)<pow(o.radius+1.,2):
				return {"brick":"brick","apartments":"brick","barn":"wood"}.get(o.node.get_meta("architecture",""),surface)
	if surface not in ["soil","pavement"]:
		return surface
	var t = f.terrain_services
	if t.route_weight(p,false)==1.:
		return "asphalt"
	if f.battlefield_generator.biome=="desert":
		return "sand"
	if f.battlefield_generator.landscape.wet>0:
		return "mud"
	if t._slope_at(p)>.14:
		return "rock"
	return "soil"

func crater(f, point: Vector3, event := {}) -> void:
	if craters.size()>=256 or not point.is_finite() or maxf(absf(point.x),absf(point.z))>f.battlefield_half:
		return
	var t = f.terrain_services
	if t.route_weight(point,false)<=0:
		return
	var ground := material_at(f,point,"soil")
	if event.get("surface","") in ["concrete","rock","sand","mud"]:
		ground = event.surface
	var id := craters.size()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([f.map_seed,id,roundi(point.x*100),roundi(point.z*100),float(event.get("seed",0))])
	var dir := point-B.vec(event.from) if event.has("from") else Vector3.ZERO
	var angle := Vector2(dir.x,dir.z).angle() if dir.length()>0.01 else rng.randf()*TAU
	var scale_factor := clampf(.88+float(event.get("damage",80))*.0015,.92,1.22)
	point.y = f.terrain_height_at(point)
	var row := {"id":id,"p":B.pack(point),"angle":angle,"phase":rng.randf()*TAU,"scale":scale_factor,"material":ground}
	craters[id] = row
	t.relief.apply([row])
	for o in f.neighborhood.local_obstacles(point).duplicate():
		if o.get("kind")=="forest_cluster" and o.position.distance_squared_to(point)<10.:
			fell(f,f.obstacles.find(o))
	refresh_ground(f,row)

func refresh_ground(f,row) -> void:
	var p := B.vec(row.p)
	f.navigation.refresh_impact(p,5.8)
	var plants = f.battlefield_generator.ground_cover
	if plants and plants.plants:
		plants.disturb(Vector2(p.x,p.z),float(f.terrain_services.relief.PROFILES[row.material][0])*row.scale)
	for u in f.neighborhood.candidates(p,7.,[]):
		if u.deployed() and not u.seated and u.position.distance_squared_to(p)<36.:
			u.position.y = f.terrain_height_at(u.position)+.08

func fell(f,index: int) -> void:
	if index<0 or index>=f.obstacles.size() or fallen.size()>=384:
		return
	var o: Dictionary = f.obstacles[index]
	if o.get("kind")!="forest_cluster" or o.destroyed:
		return
	fallen[str(index)] = true
	var point: Vector3 = o.position
	var key := Vector2(point.x,point.z)
	for pair in f.battlefield_generator.tree_slots.get(key,[]):
		pair[0].set_instance_transform(pair[1],Transform3D(Basis.IDENTITY.scaled(Vector3.ONE*.00001),point-Vector3.UP*8.))
	var cell := Vector2i(floori(point.x/10.),floori(point.z/10.))
	f.battlefield_generator.trunks.get(cell,[]).erase(point)
	o.destroyed = true
	f.navigation.remove_blocker(o,f.obstacles)
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = .11
	log_mesh.bottom_radius = .29
	log_mesh.height = 3.6
	log_mesh.radial_segments = 7
	var log_view := MeshInstance3D.new()
	log_view.mesh = log_mesh
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color("5a4030")
	log_view.material_override = paint
	log_view.rotation.z = PI*.5
	log_view.position.y = .22
	barrier(f,point,1.55,"wood",log_view)

func barrier(f, p: Vector3, radius: float, kind: String, visual = null) -> void:
	p.y = f.terrain_height_at(p)
	var body := StaticBody3D.new()
	body.position = p
	var collision := CollisionShape3D.new()
	if kind=="wood":
		var box := BoxShape3D.new()
		box.size = Vector3(3.6,.48,.52)
		collision.shape = box
	else:
		var shape := CylinderShape3D.new()
		shape.height = .69
		shape.radius = radius
		collision.shape = shape
	collision.position.y = .24
	body.add_child(collision)
	if visual:
		body.add_child(visual)
	f.add_child(body)
	var o := {"position":p,"radius":radius,"kind":kind,"node":body,"destroyed":false,"low":true}
	f.obstacles.append(o)
	f.neighborhood.index_one(o)
	f.navigation.refresh_blocker(o,f.obstacles)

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
	var faces := {}
	for i in f.obstacles.size():
		var o: Dictionary = f.obstacles[i]
		if o.has("garrison") and o.garrison.integrity<100:
			var corner: Vector2 = o.get("quadrant",Vector2.ONE)
			faces[str(i)] = [corner.x,corner.y]
			walls.append([i,o.garrison.integrity])
	var sky = f.battlefield_generator.landscape
	var generator = f.battlefield_generator
	return {"district_version":generator.district_version,"legacy_layout":generator.legacy_layout,
		"clear_routes":generator.clear_routes,"profile":f.terrain_services.region.name if f.terrain_services.region else "",
		"weather":{"state":sky.sky_state,"hour":sky.sun_hour},"seed":f.map_seed,"map_size":f.map_size,"hulls":hulls.values().duplicate(true),"version":2,"faces":faces,"fallen":fallen.keys(),"holes":craters.values().map(func(r):return r.p.duplicate()),"impacts":craters.values().duplicate(true),"removed":rubble.keys(),"walls":walls}

func restore(f,marks: Dictionary, buildings: bool) -> void:
	if marks.get("seed")!=f.map_seed:
		return
	for id in marks.get("fallen",[]):
		fell(f,int(id))
	for id in marks.get("faces",{}):
		if int(id)<f.obstacles.size() and f.obstacles[int(id)].has("garrison"):
			var q: Array = marks.faces[id]
			f.obstacles[int(id)].quadrant = Vector2(q[0],q[1])
	for hull in marks.get("hulls",[]):
		wreck(f,hull)
	if marks.has("impacts"):
		var pending := []
		for row in marks.impacts:
			if not craters.has(int(row.id)):
				craters[int(row.id)] = row.duplicate(true)
				pending.append(row)
		if pending:
			f.terrain_services.relief.apply(pending)
			for row in pending:
				refresh_ground(f,row)
	else:
		for i in marks.holes.size():
			if not craters.has(i):
				crater(f,B.vec(marks.holes[i]))
	for index in marks.removed:
		remove_cover(f,int(index))
	if buildings:
		for row in marks.walls:
			f.damage_structure(int(row[0]),100-int(row[1]),false)

static func valid(m) -> bool:
	if not m is Dictionary or not B.number(m.get("seed")) or not ProceduralBattlefieldGenerator.SIZE_HALF.has(m.get("map_size","small")):
		return false
	if m.get("district_version",1) not in [0,1,2,3,4,5,6,7,8,0.,1.,2.,3.,4.,5.,6.,7.,8.]:
		return false
	if m.get("district_version",1)>=2 and m.get("profile") not in ProceduralBattlefieldGenerator.Region.TYPES:
		return false
	for k in ["holes","removed","walls"]:
		if not m.get(k) is Array or m[k].size()>4096:
			return false
	if m.holes.size()>256 or not m.get("hulls",[]) is Array or m.get("hulls",[]).size()>96:
		return false
	if m.has("weather"):
		var sky = m.weather
		if not sky is Dictionary or sky.get("state") not in ["clear","overcast","rain","snow","fog"] or not B.number(sky.get("hour")) or sky.hour<7 or sky.hour>18:
			return false
	if m.get("version",1) not in [1,2,1.,2.] or (m.get("version",1)==2)!=m.has("impacts"):
		return false
	if m.has("impacts"):
		if not m.impacts is Array or m.impacts.size()!=m.holes.size():
			return false
		for i in m.impacts.size():
			var r = m.impacts[i]
			if not r is Dictionary or r.get("id")!=i or not B.vector(r.get("p")) or r.p!=m.holes[i]:
				return false
			if r.get("material") not in preload("res://src/tactical/generation/impact_grid.gd").PROFILES:
				return false
			if not B.number(r.get("angle")) or not B.number(r.get("phase")) or not B.number(r.get("scale")) or r.scale<.9 or r.scale>1.25:
				return false
			if maxf(absf(r.p[0]),absf(r.p[2]))>ProceduralBattlefieldGenerator.SIZE_HALF[m.get("map_size","small")]:
				return false
	if not m.get("faces",{}) is Dictionary or m.get("faces",{}).size()>4096 or not m.get("fallen",[]) is Array or m.get("fallen",[]).size()>384:
		return false
	for id in m.get("fallen",[]):
		if not id is String or not id.is_valid_int() or int(id)<0:
			return false
	for id in m.get("faces",{}):
		var q = m.faces[id]
		if not id is String or not id.is_valid_int() or int(id)<0 or not q is Array or q.size()!=2:
			return false
		if not B.number(q[0]) or not B.number(q[1]) or absf(q[0])!=1. or absf(q[1])!=1.:
			return false
	for hull in m.get("hulls",[]):
		if not hull is Dictionary or hull.get("item") not in ["main_battle_tank","dragoon","btr82at"]:
			return false
		if not B.vector(hull.get("p")) or not B.number(hull.get("yaw")) or hull.get("team") not in [0,1,0.,1.]:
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
