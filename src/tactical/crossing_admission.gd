extends RefCounted
## One actor at a time, only for callers with a certified, staged, one-body aperture.
## No geometry inference and no rewriting orders.
const MAX_ZONES := 16
const MAX_REQUESTS := 32
const PHY_EPSILON := .6
const MAX_APPROACH_SECONDS := 5.
const RETRY_APPROACH_SECONDS := 1.
var zones: Dictionary = {}
var _waiting: Dictionary = {}
var _queued: Dictionary = {}
var admissions := 0
var wait_steps := 0

func register(key: StringName, center: Vector3, axis: Vector3, half_length: float, half_width: float) -> bool:
	if key==&"" or zones.has(key) or zones.size()>=MAX_ZONES or not center.is_finite() or not axis.is_finite():
		return false
	if absf(axis.y)>.01 or axis.length_squared()<.5 or not is_finite(half_length) or not is_finite(half_width) or half_length<1.5 or half_length>20. or half_width<.55 or half_width>1.1:
		return false
	zones[key]={"center":center,"axis":axis.normalized(),"half_length":half_length,"half_width":half_width,
		"open":true,"owner":0,"inside":false,"turn":1,"approach":0.,"requests":{}}
	return true

func set_open(key: StringName, available: bool) -> void:
	if zones.has(key):
		zones[key].open=available

func request(key: StringName, unit: TacticalUnit) -> bool:
	if not zones.has(key) or not _eligible(unit) or _queued.has(unit.tactical_id):
		return false
	var site: Dictionary = zones[key]
	if site.requests.size()>=MAX_REQUESTS:
		return false
	var u: Vector3 = unit.position-site.center
	var target: Vector3 = unit.move_goal-site.center
	var from: float = u.dot(site.axis)
	var finish: float = target.dot(site.axis)
	if absf(from)<site.half_length+PHY_EPSILON or absf(from)>site.half_length+12. or absf(finish)<site.half_length+1. or from*finish>=0. or absf(u.y)>2.:
		return false
	site.requests[unit.tactical_id]={"revision":unit.movement_serial,"direction":1 if finish>0. else -1,
		"unit":unit,"defer":0.}
	_queued[unit.tactical_id]=key
	unit.crossing_admission=self
	return true

func _eligible(unit) -> bool:
	return is_instance_valid(unit) and unit.deployed() and unit.kind=="infantry" and not unit.possessed and unit.shelter<0 and not unit.seated and unit.target==null and unit.path_index<unit.path.size()

func should_wait(unit: TacticalUnit) -> bool:
	if not _waiting.has(unit.tactical_id) or not _eligible(unit):
		return false
	return _waiting[unit.tactical_id]==unit.movement_serial

func owner(key: StringName) -> int:
	return int(zones.get(key,{}).get("owner",0))

func _inside(site: Dictionary, p: Vector3) -> bool:
	var q: Vector3=p-site.center
	var axis: Vector3=site.axis
	var right:=Vector3(-axis.z,0.,axis.x)
	return absf(q.y)<=2.4 and absf(q.dot(axis))<=site.half_length+PHY_EPSILON and absf(q.dot(right))<=site.half_width+PHY_EPSILON

func tick(units: Array, dt: float) -> void:
	_waiting.clear()
	if zones.is_empty():
		return
	for site: Dictionary in zones.values():
		var body_inside := false
		var owner_inside := false
		for unit: TacticalUnit in units:
			if not unit.deployed() or not _inside(site,unit.position):
				continue
			body_inside = true
			if unit.tactical_id==site.owner:
				owner_inside = true
		for id: int in site.requests.keys():
			var row: Dictionary=site.requests[id]
			row.defer = maxf(0.,row.defer-dt)
			if not _eligible(row.unit) or row.unit.movement_serial!=row.revision:
				_remove(site,id)
		if site.owner!=0:
			site.inside=site.inside or owner_inside
			if not owner_inside and (site.inside or not site.requests.has(site.owner)):
				_remove(site,site.owner)
				site.owner=0
				site.inside=false
			elif not site.inside:
				site.approach+=dt
				if not site.open or site.approach>=MAX_APPROACH_SECONDS:
					site.requests[site.owner].defer=RETRY_APPROACH_SECONDS if site.open else 0.
					site.owner=0
		if site.owner==0 and site.open and not body_inside:
			var first:=0
			var preferred:=0
			for id: int in site.requests:
				if site.requests[id].defer>0.:
					continue
				if first==0:
					first=id
				if site.requests[id].direction==site.turn:
					preferred=id
					break
			site.owner=preferred if preferred!=0 else first
			if site.owner!=0:
				site.turn=-site.requests[site.owner].direction
				site.approach=0.
				admissions+=1
		for id: int in site.requests:
			if id!=site.owner:
				_waiting[id]=site.requests[id].revision
				wait_steps+=1
func _remove(site: Dictionary, id: int) -> void:
	var row: Dictionary=site.requests.get(id,{})
	if row.has("unit") and is_instance_valid(row.unit) and row.unit.crossing_admission==self:
		row.unit.crossing_admission=null
	site.requests.erase(id)
	_queued.erase(id)