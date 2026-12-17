extends RefCounted

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactical/loadouts.json"))
var item: String
var spec: Dictionary
var pools := {}
var slot := 0
var remaining := 0.0
var posture := 0
var squad := 0
var detached := false
var walking := false
var facing := 0.0

func _init(key: String) -> void:
	item = key
	spec = data.profiles[key]
	for id in spec.arms:
		var rule: Dictionary = data.weapons[id]
		pools[id] = [int(rule.mag),int(rule.reserve)]

func rule() -> Dictionary:
	return data.weapons[spec.arms[slot]]

func rounds() -> Array:
	return pools[spec.arms[slot]]

func cycle() -> bool:
	if remaining>0 or spec.arms.size()<2:
		return false
	slot = (slot+1)%spec.arms.size()
	return true

func reload_weapon() -> bool:
	if remaining>0 or rounds()[1]<=0 or rounds()[0]>=rule().mag:
		return false
	remaining = rule().reload
	return true

func advance(dt: float) -> void:
	if remaining<=0:
		return
	remaining = maxf(0,remaining-dt)
	if remaining==0:
		var a := rounds()
		var n := mini(rule().mag-a[0],a[1])
		a[0] += n
		a[1] -= n

func spend() -> bool:
	if remaining>0 or rounds()[0]<=0:
		return false
	rounds()[0] -= 1
	if rounds()[0]==0:
		reload_weapon()
	return true

func snapshot() -> Dictionary:
	return {"item":item,"pools":pools.duplicate(true),"slot":slot,"remaining":remaining,"posture":posture,"squad":squad,"detached":detached,"walking":walking,"facing":facing}

func restore(row: Dictionary) -> void:
	pools = row.pools.duplicate(true)
	slot = int(row.slot)
	remaining = row.remaining
	posture = int(row.posture)
	squad = int(row.squad)
	detached = row.detached
	walking = row.walking
	facing = row.facing

static func valid(row: Variant, key: String) -> bool:
	if not row is Dictionary or row.get("item")!=key or not row.get("pools") is Dictionary:
		return false
	var arms: Array = data.profiles[key].arms
	for k in ["squad","slot","posture"]:
		if not GameState.Forces.whole(row.get(k)):
			return false
	for k in ["remaining","facing"]:
		if typeof(row.get(k)) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(row[k]):
			return false
	if row.slot>=arms.size() or row.posture>2 or row.pools.size()!=arms.size() or row.remaining<0 or row.remaining>data.weapons[arms[int(row.slot)]].reload:
		return false
	for id in arms:
		var a = row.pools.get(id)
		var weapon: Dictionary = data.weapons[id]
		if not a is Array or a.size()!=2 or not GameState.Forces.whole(a[0]) or not GameState.Forces.whole(a[1]) or a[0]>weapon.mag or a[1]>weapon.reserve:
			return false
	return row.get("walking") is bool and row.get("detached") is bool
