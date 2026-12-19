extends RefCounted
## Fixed-step authority. All coordinates and resistance values are game units.
static var rules: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactical/ballistics.json"))
const LIMIT := 512
var pending := []
var elapsed_us := 0
var last := {}
var launched := 0
var corrections := [[],[]]

static func pack(p: Vector3) -> Array:
	return [p.x,p.y,p.z]

static func vec(p: Array) -> Vector3:
	return Vector3(p[0],p[1],p[2])

static func travel(distance: float, spec: Dictionary) -> float:
	return (exp(spec.drag*distance)-1.)/(spec.drag*spec.speed)

static func at(origin: Vector3, velocity: Vector3, drag: float, t: float) -> Vector3:
	var k := velocity.length()*drag
	return origin+velocity*(log(1.+k*t)/k if k>0 else t)+Vector3.DOWN*4.905*t*t

static func response(power: float, resistance: float, cosine: float) -> Dictionary:
	var cost := resistance/maxf(.05,cosine)
	var bounce: bool = cosine<rules.glance and power<cost
	return {"result":"ricochet" if bounce else ("penetrated" if power>cost else "stopped"),
		"remaining":power*.3 if bounce else maxf(0,power-cost)}

static func armor(victim, incoming: Vector3, power: float, consume := false, normal := Vector3.ZERO) -> Dictionary:
	var front := Vector3.FORWARD.rotated(Vector3.UP,victim.kit.facing)
	var aspect := front.dot(incoming.normalized())
	var zone := "front" if aspect>.65 else ("rear" if aspect<-.65 else "flank")
	var cosine := absf(aspect) if zone!="flank" else absf(front.cross(incoming.normalized()).y)
	if not normal.is_zero_approx():
		cosine = minf(cosine,absf(normal.dot(incoming.normalized())))
	var rating: float = victim.kit.spec.armor*victim.Kit.data.armor_factors[zone]
	var layer: Dictionary = rules.layers.get(victim.kit.variant,{})
	if zone=="front":
		rating += layer.get("front",0)
		if victim.reactive and layer.get("reactive",0)>0 and power>rating:
			rating += layer.get("reactive",0)
			if consume:
				victim.reactive = false
	var result := response(power,rating,cosine)
	result.zone = zone
	return result

func launch(field, shooter, point: Vector3, target, accuracy: float, obstacles: Array) -> void:
	var begin := Time.get_ticks_usec()
	var weapon: String = shooter.kit.spec.arms[shooter.kit.slot]
	var ammo: String = shooter.kit.rule().ammo
	var spec: Dictionary = rules.rounds[ammo]
	var origin: Vector3 = shooter.position+Vector3.UP*(shooter.kit.eye_height() if shooter.kit.fire else 1.5)
	var delta := point-origin
	var length := minf(delta.length(),shooter.weapon_range) if not target else delta.length()
	var direction := delta.normalized()
	var radial: float = shooter.rng.randf()
	var theta: float = shooter.rng.randf()*TAU
	if target or shooter.possessed:
		var spread: float = spec.spread*radial/maxf(.08,accuracy)
		var side := direction.cross(Vector3.UP).normalized()
		direction = (direction+side.rotated(direction,theta)*spread).normalized()
	var flight := travel(length,spec)
	var velocity: Vector3 = direction*spec.speed
	# Range-zero aimed shots. Unassisted free fire retains the drop.
	if target or not shooter.possessed:
		velocity.y += 4.905*flight*flight*spec.speed/maxf(length,.01)
	var shot := {"team":shooter.team,"type":ammo,"seed":radial,"accuracy":accuracy,
		"power":shooter.penetration*spec.power,"damage":shooter.weapon_damage*spec.damage,
		"seat":shooter.tactical_id-1 if shooter.seated else -1,"breach":int(shooter.kit.rule().get("breach",2))}
	var event := trace(field,origin,velocity,length,shot,obstacles)
	var end := vec(event.end)
	launched += 1
	field.intel.hear(field,shooter)
	if event.time<=1./60.:
		impact(field,event)
	else:
		pending.append(event)
	var start := origin
	if shooter.presentation and (field.campaign.is_empty() or field.field_control):
		start = shooter.presentation.shot_origin(end)
	var finish: String = event.surface
	if event.wall>=0 and finish=="concrete":
		var family = field.obstacles[event.wall].node.get_meta("architecture","")
		finish = {"farm":"brick","brick":"brick","apartments":"brick","barn":"wood"}.get(family,finish)
	field.show_tracer(start,end,shooter.team,weapon,shooter.shots_fired,finish,event.unit>0 and not field.units[int(event.unit)-1].alive,shooter)
	elapsed_us += Time.get_ticks_usec()-begin

# Reflected shots reuse this query without firing a weapon or spending another round.
func trace(field, origin: Vector3, velocity: Vector3, length: float, shot: Dictionary, obstacles: Array) -> Dictionary:
	var spec: Dictionary = rules.rounds[shot.type]
	var flight := travel(length,spec)
	var normal := Vector3.ZERO
	var end := at(origin,velocity,spec.drag,flight)
	var power: float = shot.power*exp(-2*spec.drag*length)
	var energy := power
	var surface := ""
	var wall := -1
	var rock := -1
	var contact = null
	var roll := ""
	var ray := (end-origin).normalized()
	var limit := origin.distance_to(end)
	var hit_point := end
	# Resolve nearest geometry first, including incidental hits on point fire.
	var candidates: Array = field.neighborhood.candidates(origin,length+2,[]) if field.field_step>0 else field.units
	for other in candidates:
		if other.team==shot.team or not other.deployed():
			continue
		var body: Vector3 = other.position+Vector3.UP*(1.4 if other.kind=="vehicle" else other.kit.eye_height()*.72)
		var radius := 1.52 if other.kind=="vehicle" else .62
		var along := clampf((body-origin).dot(ray),0,limit)
		var miss := body.distance_squared_to(origin+ray*along)
		if miss>radius*radius:
			continue
		var entry := maxf(0,along-sqrt(radius*radius-miss))
		if entry<limit:
			limit = entry
			contact = other
			hit_point = origin+ray*along
	var live_profile = field.get("live_cottage")
	var layers := []
	for item in (field.neighborhood.between(origin,end) if field.field_step>0 else obstacles):
		if item.get("destroyed",false) or (shot.seat>=0 and item.has("garrison") and item.garrison.occupants.has(shot.seat)):
			continue
		# One opt-in building may use its actual opening geometry without
		# creating another obstacle or another impact/damage event.
		if live_profile and not item.has("pieces") and item.get("node")==live_profile.stock:
			var obstruction: Dictionary = live_profile.obstruction_for(item,origin,origin+ray*limit)
			if obstruction.get("state",0)!=0:
				var sheltered_target:bool=contact!=null and contact.seated and item.has("garrison") and item.garrison.occupants.has(contact.tactical_id-1) and shot.seed<shot.accuracy
				if not sheltered_target and obstruction.state==2 and obstruction.distance<limit:
					layers.append([obstruction.distance,item,1.])
				continue
		if item.has("pieces"):
			var distance := preload("res://src/tactical/structure_damage.gd").segment(item,origin,origin+ray*limit)
			if distance<limit:
				layers.append([distance,item,1.])
			continue
		if item.get("low",false) and Geometry3D.get_closest_point_to_segment(item.position,origin,end).y>item.position.y+.68:
			continue
		var center: Vector3 = item.position+Vector3.UP
		var along := (center-origin).dot(ray)
		var chord: float = item.radius*item.radius-center.distance_squared_to(origin+ray*along)
		if along<0 or chord<0 or along-sqrt(chord)>limit:
			continue
		var entry := maxf(0,along-sqrt(chord))
		if contact and contact.seated and item.has("garrison") and item.garrison.occupants.has(contact.tactical_id-1) and shot.seed<shot.accuracy:
			continue
		layers.append([entry,item,sqrt(chord)/maxf(.01,item.radius)])
	layers.sort_custom(func(a,b): return a[0]<b[0])
	for layer in layers:
		var item: Dictionary = layer[1]
		var material: String = {"forest_cluster":"vegetation","wood":"wood","tree":"wood","metal":"metal","vegetation":"vegetation"}.get(item.get("kind",""),"concrete")
		var result := response(energy,rules.resistance[material],layer[2])
		energy = result.remaining
		if item.get("kind")=="rock" and shot.type=="solid" and result.result!="ricochet":
			rock = field.obstacles.find(item)
		if item.has("garrison") and wall<0 and result.result!="ricochet":
			wall = field.obstacles.find(item)
		if result.result!="penetrated":
			roll = result.result
			limit = layer[0]
			surface = material
			normal = (origin+ray*limit-item.position-Vector3.UP).normalized()
			contact = null
			break
	# Follow the ballistic arc, stopping at the nearest candidate. Refine
	# segments locally against the same triangles as the terrain collider.
	var previous := origin
	var steps := maxi(1,ceili(limit/(2. if length<70 else 5.)))
	end = origin+ray*limit
	for i in range(1,steps+1):
		var t := travel(limit*i/steps,spec)
		var p := at(origin,velocity,spec.drag,t)
		var hit := Vector3.INF
		var ground = field.terrain_services
		if not ground.relief.samples.is_empty():
			hit = ground.relief.crossing(previous,p)
		elif p.y<=field.terrain_height_at(p)+.001:
			hit = ground.relief.crossing(previous,p)
		if hit.is_finite():
			end = hit
			limit = origin.distance_to(hit)
			surface = "pavement" if ground.route_weight(hit,false)==1. else "soil"
			var dx: float = ground.elevation_at(hit+Vector3.RIGHT*.1)-ground.elevation_at(hit-Vector3.RIGHT*.1)
			var dz: float = ground.elevation_at(hit+Vector3.BACK*.1)-ground.elevation_at(hit-Vector3.BACK*.1)
			normal = Vector3(-dx,.2,-dz).normalized()
			wall = -1
			rock = -1
			roll = ""
			contact = null
			break
		previous = p
	flight = travel(limit,spec)
	if contact:
		surface = "armor" if contact.kind=="vehicle" else "person"
	return {"type":shot.type,"time":flight,"from":pack(origin),"end":pack(end),"hit":pack(hit_point),
		"unit":contact.tactical_id if contact else 0,"rock":rock,"wall":wall,"breach":shot.breach,
		"power":energy,"damage":shot.damage*energy/maxf(.01,power),
		"team":shot.team,"surface":surface,"result":roll,"seed":shot.seed,
		"normal":pack(normal),"spent":shot.get("spent",false)}

func deflect(field,event: Dictionary, normal: Vector3) -> void:
	if event.get("spent",false) or normal.is_zero_approx() or pending.size()>=LIMIT:
		return
	var p := vec(event.end)
	var dir := vec(event.from).direction_to(p).bounce(normal.normalized())
	var speed: float = rules.rounds[event.type].speed
	var shot := {"team":event.team,"type":event.type,"seed":event.seed,"accuracy":0.,
		"power":event.power,"damage":event.damage,"seat":-1,"breach":0,"spent":true}
	var leg := trace(field,p+dir*.03,dir*speed,rules.rebound_range,shot,field.obstacles)
	pending.append(leg)
	if event.team==0:
		field.show_tracer(p,vec(leg.end),0)

func mission(field,gun,aim: Vector3,smoke: bool) -> bool:
	var spec: Dictionary = rules.mission
	if field.paused or field.ended or not aim.is_finite() or not gun.deployed() or gun.possessed or pending.size()>=LIMIT:
		return false
	if gun.kit.spec.arms[gun.kit.slot]!=spec.weapon or not field.units.has(gun):
		return false
	var start: Vector3 = gun.position+Vector3.UP*1.6
	var distance := start.distance_to(aim)
	if distance<spec.minimum or distance>spec.maximum or maxf(absf(aim.x),absf(aim.z))>field.battlefield_half:
		return false
	var spotted := false
	for report in field.intel.contacts[gun.team].values():
		if report.state=="observed" and vec(report.p).distance_to(aim)<14:
			spotted = true
			break
	if not spotted or not gun.begin_shot():
		return false
	var prior: Array = corrections[gun.team]
	var spread: float = spec.spread*(.42 if prior and vec(prior).distance_to(aim)<10. else 1.)
	var point: Vector3 = aim+Vector3.RIGHT.rotated(Vector3.UP,gun.rng.randf()*TAU)*spread*sqrt(gun.rng.randf())
	point.y = field.terrain_height_at(point)
	var flight: float = maxf(2.4,distance/spec.speed)
	var launch := (point-start)/flight+Vector3.UP*4.905*flight
	for i in range(1,33):
		var t := flight*i/32.
		var pos := at(start,launch,0.,t)
		var blocked: bool = pos.y<field.terrain_height_at(pos)
		for o in field.neighborhood.local_obstacles(pos):
			if not o.destroyed and o.has("garrison") and pos.distance_to(o.position+Vector3.UP*2.)<o.radius:
				blocked = true
				break
		if blocked:
			point = pos
			flight = t
			break
	pending.append({"type":"shell","mission":"smoke" if smoke else "blast","aim":pack(aim),"launch":pack(launch),
		"time":flight,"duration":flight,"from":pack(start),"end":pack(point),"hit":pack(point),"unit":0,"wall":-1,
		"breach":spec.breach,"power":0,"damage":spec.damage,"team":gun.team,"surface":"soil","seed":0})
	field.intel.hear(field,gun)
	launched += 1
	if field.campaign.is_empty() or field.field_control:
		field.effects.discharge(start,launch.normalized(),true)
	return true

func detonate(field,e: Dictionary,point: Vector3) -> void:
	var spec: Dictionary = rules.mission
	var smoke: bool = e.mission=="smoke"
	for report in field.intel.contacts[int(e.team)].values():
		if report.state=="observed" and vec(report.p).distance_to(point)<16:
			corrections[int(e.team)] = e.aim
			break
	field.damage.add_smoke(field,point,spec.radius if smoke else 4.,spec.smoke_seconds if smoke else 3.)
	if field.campaign.is_empty() or field.field_control:
		field.effects.shell_hit(point,field.damage.material_at(field,point,"soil"),Vector3.UP,false)
	if smoke:
		return
	field.damage.crater(field,point,e)
	for o in field.neighborhood.local_obstacles(point):
		if o.destroyed or o.position.distance_to(point)>o.radius+4:
			continue
		if o.has("garrison"):
			field.damage_structure(field.obstacles.find(o),int(e.breach),true,point)
		else:
			field.damage.remove_cover(field,field.obstacles.find(o))
	for u in field.neighborhood.candidates(point,spec.radius,[]):
		var fraction: float = 1.-u.position.distance_to(point)/spec.radius
		if fraction<=0 or not u.deployed():
			continue
		u.suppression = minf(1.,u.suppression+fraction)
		var amount: float = e.damage*fraction*field.target_cover_accuracy_multiplier(u.position,point)
		if u.kind=="infantry":
			field.triage.wound(field,u,amount,point-u.position,"leg",field.campaign.is_empty() or field.field_control)
		else:
			u.take_hit(amount*.35,point-u.position,false)

func advance(field, dt: float) -> void:
	if pending.is_empty():
		return
	var start := Time.get_ticks_usec()
	var due := []
	for e in pending:
		e.time -= dt
		if e.time<=0:
			due.append(e)
	for e in due:
		pending.erase(e)
		impact(field,e)
	elapsed_us += Time.get_ticks_usec()-start

func impact(field, e: Dictionary) -> void:
	last = e
	var point := vec(e.end)
	if e.has("mission"):
		detonate(field,e,point)
		return
	var incoming := vec(e.from)-point
	if e.get("result","")=="ricochet" and e.has("normal"):
		deflect(field,e,vec(e.normal))
	if e.get("rock",-1)>=0:
		field.damage.remove_cover(field,int(e.rock))
	if e.type=="solid" and e.surface=="concrete" and e.wall<0 and point.y<=field.terrain_height_at(point)+.6:
		var spall := e.duplicate()
		if e.get("rock",-1)>=0:
			spall.surface = "rock"
		field.damage.crater(field,point,spall)
	if e.type=="solid" and e.surface in ["soil","pavement"]:
		field.damage.crater(field,point,e)
	if e.type=="solid" and e.surface=="vegetation":
		for tree in field.neighborhood.local_obstacles(point).duplicate():
			if tree.get("kind")=="forest_cluster" and tree.position.distance_squared_to(point)<6.:
				field.damage.fell(field,field.obstacles.find(tree))
	if e.wall>=0 and e.wall<field.obstacles.size():
		field.damage_structure(int(e.wall),int(e.breach),true,point)
	var victim = field.units[int(e.unit)-1] if e.unit>0 else null
	if victim and victim.deployed():
		var center: Vector3 = victim.position+Vector3.UP*(1.4 if victim.kind=="vehicle" else victim.kit.eye_height()*.72)
		if center.distance_to(vec(e.hit))<=(1.52 if victim.kind=="vehicle" else .62):
			if victim.kind=="vehicle":
				var normal := center.direction_to(point)
				var result := armor(victim,incoming,e.power,true,normal)
				e.merge(result,true)
				if result.result=="ricochet":
					e.damage *= result.remaining/maxf(.001,e.power)
					e.power = result.remaining
					deflect(field,e,normal)
				if result.result!="penetrated":
					e.damage = 0.
			if e.damage>0:
				if victim.kind=="infantry":
					var zone := "head" if e.seed>.9 else ("chest" if e.seed<.48 else ("arm" if e.seed<.7 else "leg"))
					field.triage.wound(field,victim,e.damage,incoming,zone,field.campaign.is_empty() or field.field_control)
				else:
					victim.take_hit(e.damage,incoming,false)
	for u in field.neighborhood.neighbors(point):
		if u.team!=e.team and u.deployed() and u.position.distance_squared_to(point)<16:
			u.suppression = minf(1.,u.suppression+.12)

static func valid(rows, size: int) -> bool:
	if not rows is Array or rows.size()>LIMIT:
		return false
	for e in rows:
		if not e is Dictionary or not rules.rounds.has(e.get("type")):
			return false
		for key in ["unit","time","wall","breach","power","damage","team","seed"]:
			if typeof(e.get(key)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(e[key]):
				return false
		if e.unit<0 or e.unit>size or e.unit!=floor(e.unit) or e.time<0 or e.time>120 or e.damage<0 or e.damage>10000 or not e.has("surface"):
			return false
		if e.team not in [0,1,0.,1.] or not number(e.get("rock",-1)):
			return false
		if not e.get("spent",false) is bool or (e.has("normal") and not vector(e.normal)):
			return false
		if e.has("mission") and (e.mission not in ["smoke","blast"] or not vector(e.get("aim")) or not vector(e.get("launch")) or not number(e.get("duration"))):
			return false
		for key in ["from","hit","end"]:
			if not e.get(key) is Array or e[key].size()!=3 or not e[key].all(func(v): return typeof(v) in [TYPE_FLOAT,TYPE_INT] and is_finite(v)):
				return false
	return true

static func number(v) -> bool:
	return typeof(v) in [TYPE_FLOAT,TYPE_INT] and is_finite(v)

static func vector(p) -> bool:
	return p is Array and p.size()==3 and p.all(number)
