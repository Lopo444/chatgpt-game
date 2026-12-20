extends RefCounted
## Only sensors may query actual opposing positions. Planning consumes contact copies.
const B = preload("res://src/tactical/ballistics.gd")
var contacts := [{},{}]
var smoke := []
var next := 0.
var elapsed_us := 0
var observers := []
var phase := 0

func observed(team: int, unit) -> bool:
	return contacts[team].get(str(unit.tactical_id),{}).get("state","")=="observed"

func obscure(a: Vector3,b: Vector3) -> bool:
	for cloud in smoke:
		var p := B.vec(cloud.p)
		if Geometry3D.get_closest_point_to_segment(p,a,b).distance_squared_to(p)<cloud.radius*cloud.radius:
			return true
	return false

func range_for(u) -> float:
	return 65. if u.kind=="vehicle" or u.kit.variant=="observer" else 42.

func optical(f,u,enemy) -> bool:
	var distance: float = u.position.distance_to(enemy.position)
	if distance<4.:
		return true
	var a: Vector3 = u.position+Vector3.UP*(2. if u.kind=="vehicle" else u.kit.eye_height())
	var b: Vector3 = enemy.position+Vector3.UP*(2. if enemy.kind=="vehicle" else enemy.kit.eye_height())
	var light: float = f.battlefield_generator.landscape.transmittance(a,b)
	return distance<=range_for(u)*minf(1.,sqrt(light)*1.045)

func concealed(o: Dictionary) -> bool:
	return not o.get("destroyed",false) and o.get("kind") in ["vegetation","tree","forest_cluster"]

func detect(f, u, enemy, obstacles: Array) -> bool:
	if u.team==enemy.team or not u.deployed() or not enemy.deployed():
		return false
	var d: float = u.position.distance_squared_to(enemy.position)
	var reach := range_for(u)
	if d>reach*reach or not optical(f,u,enemy) or not u._clear_line(enemy,obstacles):
		return false
	if d>9 and obscure(u.position,enemy.position):
		return false
	if not f.terrain_services.relief.samples.is_empty():
		var start: Vector3 = u.position+Vector3.UP*(2. if u.kind=="vehicle" else u.kit.eye_height())
		var target: Vector3 = enemy.position+Vector3.UP*(2. if enemy.kind=="vehicle" else enemy.kit.eye_height())
		if f.terrain_services.relief.blocked(start,target):
			return false
	if d>225:
		var eye: Vector3 = u.position+Vector3.UP*(2. if u.kind=="vehicle" else u.kit.eye_height())
		var dest: Vector3 = enemy.position+Vector3.UP*(2. if enemy.kind=="vehicle" else enemy.kit.eye_height())
		for ratio in [.25,.5,.75]:
			var p := eye.lerp(dest,ratio)
			if f.terrain_height_at(p)>p.y:
				return false
		if enemy.kind=="infantry":
			reach *= [1.,.83,.66][enemy.kit.posture]
			for o in f.neighborhood.local_obstacles(enemy.position):
				if concealed(o):
					reach *= .74
					break
			if d>reach*reach:
				return false
	var key := str(enemy.tactical_id)
	contacts[u.team][key] = {"state":"observed","p":B.pack(enemy.position),"time":f.time_elapsed,"confidence":1.,
		"kind":enemy.kind,"source":"sensor" if u.kind=="vehicle" else "visual"}
	return true

func hear(f, shooter) -> void:
	var team: int = 1-shooter.team
	var id := str(shooter.tactical_id)
	if observed(team,shooter):
		return
	var radius := 27. if shooter.kit.package.get("suppressed",false) else 75.
	for u in f.neighborhood.candidates(shooter.position,radius,[]):
		if u.team==team and u.deployed() and u.position.distance_squared_to(shooter.position)<radius*radius:
			var guess: Vector3 = shooter.position.snapped(Vector3(12,1,12))+Vector3.RIGHT.rotated(Vector3.UP,shooter.tactical_id+floor(f.time_elapsed/4))*6.
			contacts[team][id] = {"state":"suspected","p":B.pack(guess),"time":f.time_elapsed,"confidence":.4,"kind":"unknown","source":"sound"}
			break

func decay(now: float) -> void:
	for book in contacts:
		for id in book.keys():
			var c: Dictionary = book[id]
			var age: float = maxf(0,now-c.time)
			c.confidence = (.4 if c.source=="sound" else 1.)-age*.05
			if c.confidence<=0:
				book.erase(id)
			elif c.source!="sound" and age>.4:
				c.state = "identified" if age<2. else "last known"
	smoke = smoke.filter(func(s): return s.until>now)

func refresh_view(f) -> void:
	observers.clear()
	for u in f.units:
		if u.team==0 and u.deployed():
			observers.append([u.position,range_for(u)])
		elif u.team==1:
			u.visible = u.deployed() and observed(0,u)

func advance(f) -> void:
	if f.time_elapsed<next:
		return
	var start := Time.get_ticks_usec()
	next = f.time_elapsed+.1
	decay(f.time_elapsed)
	observers.clear()
	var pass_candidates: Array[Dictionary] = [{},{}]
	for subject in f.units:
		if subject.team==0 and subject.deployed():
			observers.append([subject.position,range_for(subject)])
		if subject.deployed() and subject.tactical_id%3==phase:
			var side: int = 1-subject.team
			var seen := false
			for watcher in f.neighborhood.sensor_candidates(subject.position,side,pass_candidates[side]):
				watcher.vicinity = f.neighborhood
				if detect(f,watcher,subject,f.obstacles):
					seen = true
					break
			if not seen and observed(side,subject):
				contacts[side][str(subject.tactical_id)].state = "identified"
		if subject.team==1:
			subject.visible = subject.deployed() and observed(0,subject)
	phase = (phase+1)%3
	elapsed_us += Time.get_ticks_usec()-start

func snapshot() -> Dictionary:
	return {"books":contacts.duplicate(true),"clouds":smoke.duplicate(true),"phase":phase,"next":next}

func restore(row: Dictionary) -> void:
	contacts = row.get("books",[{},{}]).duplicate(true)
	smoke = row.get("clouds",[]).duplicate(true)
	phase = int(row.get("phase",0))
	next = row.get("next",0.)

static func valid(row, total: int) -> bool:
	if not row is Dictionary or not row.get("books") is Array or row.books.size()!=2 or not row.get("clouds") is Array or row.clouds.size()>24:
		return false
	for book in row.books:
		if not book is Dictionary or book.size()>total:
			return false
		for id in book:
			var c = book[id]
			if not id is String or not id.is_valid_int() or int(id)<1 or int(id)>total or not c is Dictionary:
				return false
			if c.get("state") not in ["observed","identified","last known","suspected"] or c.get("source") not in ["visual","sensor","sound"] or not c.get("kind") is String:
				return false
			if not B.vector(c.get("p")) or not B.number(c.get("confidence")) or not B.number(c.get("time")):
				return false
	for cloud in row.clouds:
		if not cloud is Dictionary or not B.vector(cloud.get("p")) or not B.number(cloud.get("radius")) or not B.number(cloud.get("until")):
			return false
	return B.number(row.get("next")) and row.get("phase") in [0,1,2,0.,1.,2.]
