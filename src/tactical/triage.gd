extends RefCounted
## A casualty is the existing counter. Treatment never spawns a replacement.
const B = preload("res://src/tactical/ballistics.gd")
var priority := 0
var next := 0.
var patients := []
var treated := 0

static func condition() -> Dictionary:
	return {"state":"fit","zone":"","bleed":0.,"recovery":0.,"dressings":1}

static func valid(m) -> bool:
	if not m is Dictionary or m.get("state") not in ["fit","wounded","down","stable","evacuated","dead"]:
		return false
	if m.get("zone") not in ["","head","chest","arm","leg"]:
		return false
	return B.number(m.get("bleed")) and m.bleed>=0 and m.bleed<=2 and B.number(m.get("recovery")) and m.get("dressings") in [0,1,0.,1.]

func wound(f,u,amount: float,incoming: Vector3,zone: String,show_fx: bool) -> void:
	var m: Dictionary = u.medical
	m.zone = zone
	var damage: float = amount*{"head":1.45,"chest":.78,"arm":.82,"leg":.92}[zone]
	var down: bool = u.hp-damage<u.max_hp*.22 and damage<u.max_hp*.9
	if down:
		damage = minf(damage,maxf(0,u.hp-1.))
	u.take_hit(damage,incoming,show_fx)
	if not u.alive:
		return
	m.state = "down" if down else "wounded"
	m.bleed = minf(1.5,m.bleed+damage*.012)
	if down:
		if f.orders.actor==u:
			f.orders.leave()
		f.release_slot(u.tactical_id-1)
		f.selected.erase(u)
		f.release_route_reservation(u.tactical_id)
		u.select(false)
		u.show_casualty()
		u.velocity = Vector3.ZERO
		u.path.clear()
		u.target = null
		u.move_goal = u.position
		u.collision_layer = 0
		u.collision_mask = 0
	if not patients.has(u):
		patients.append(u)

func prioritize(f, point: Vector3) -> void:
	var distance := 12.
	priority = 0
	for u in patients:
		var d: float = point.distance_to(u.position)
		if u.team==0 and u.alive and d<distance:
			priority = u.tactical_id
			distance = d
	f.feedback = "Aid priority #%d" % priority if priority else "Point near a casualty and press F9"

func stabilize(medic,patient,manual := false) -> bool:
	if medic.team!=patient.team or not medic.deployed() or (medic.possessed and not manual) or medic.kind!="infantry" or medic.medical.dressings<1:
		return false
	if not patient.alive or patient.exited or patient.carrier or patient.medical.bleed<=0 or medic.position.distance_squared_to(patient.position)>25:
		return false
	medic.medical.dressings -= 1
	patient.medical.bleed = 0.
	if patient.medical.state=="down":
		patient.medical.state = "stable"
	patient.medical.recovery = 35.
	if priority==patient.tactical_id:
		priority = 0
	treated += 1
	return true

func evacuate(f,patient,truck) -> bool:
	if patient.team!=truck.team or patient.medical.state!="stable" or patient.carrier or not truck.deployed():
		return false
	if f.Carriers.count(f,truck)>=truck.kit.spec.get("seats",0) or truck.position.distance_to(patient.position)>6:
		return false
	if not truck._clear_line(patient,f.obstacles):
		return false
	f.Carriers.mount(f,patient,truck)
	patient.medical.state = "evacuated"
	return true

func advance(f) -> void:
	if f.time_elapsed<next:
		return
	var dt := clampf(f.time_elapsed-next+1.,0.,1.1) if next>0 else 0.
	next = f.time_elapsed+1.
	patients.clear()
	for u in f.units:
		if not u.alive or u.kind!="infantry" or u.exited or u.medical.state=="fit":
			continue
		var m: Dictionary = u.medical
		if u.carrier:
			if m.bleed>0 and dt>0:
				u.take_hit(m.bleed*dt,Vector3.ZERO,false)
			continue
		if m.state=="evacuated":
			m.state = "stable"
			u.show_casualty()
		if m.bleed>0:
			if m.state=="wounded" and u.hp-m.bleed*dt<u.max_hp*.22:
				wound(f,u,0.,Vector3.ZERO,m.zone,false)
			if dt>0:
				u.take_hit(m.bleed*dt,Vector3.ZERO,false)
			if not u.alive:
				continue
		elif m.recovery>0 and not u.carrier:
			m.recovery = maxf(0,m.recovery-dt)
			if not m.recovery:
				m.state = "wounded"
				u.hp = maxf(u.hp,u.max_hp*.26)
				if not u.seated:
					u.collision_layer = 2 if u.team==0 else 4
					u.collision_mask = 7
		patients.append(u)
	patients.sort_custom(func(a,b): return urgency(a)>urgency(b))
	for u in patients:
		if u.carrier:
			continue
		if u.medical.state=="stable":
			for truck in f.neighborhood.neighbors(u.position):
				if truck.kind=="vehicle" and evacuate(f,u,truck):
					break
		elif u.medical.bleed>0:
			var assigned := false
			for medic in f.neighborhood.candidates(u.position,16,[]):
				if medic.team!=u.team or medic.kind!="infantry" or medic.possessed or not medic.medical.dressings or medic.seated:
					continue
				if not medic._clear_line(u,f.obstacles):
					continue
				if stabilize(medic,u):
					break
				if assigned or medic.autonomy==0 or medic.task=="Aid" or f.operation.retreat[u.team] or medic.suppression>.6:
					continue
				if medic.position.distance_to(u.position)<=16 and (medic.kit.squad==u.kit.squad or priority==u.tactical_id):
					var route: Array[Vector3] = f.replan_unit_route(medic.position,u.position,medic.kind,medic.tactical_id)
					if route:
						medic.order_move(route)
						medic.task = "Aid"
						assigned = true

func urgency(u) -> float:
	return (100. if u.tactical_id==priority else 0.)+(10. if u.medical.state=="down" else 0.)+u.medical.bleed
