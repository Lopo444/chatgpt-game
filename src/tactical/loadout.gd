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
var drive_fault := false
var sight_fault := false
var spares := 0

func repair() -> bool:
	if spares<=0 or not (drive_fault or sight_fault):
		return false
	spares -= 1
	if drive_fault:
		drive_fault = false
	else:
		sight_fault = false
	return true

func condition() -> String:
	if drive_fault and sight_fault:
		return "Drive + sight"
	if drive_fault:
		return "Drive"
	if sight_fault:
		return "Sight"
	return "OK"

func _init(key: String) -> void:
	item = key
	spec = data.profiles[key]
	if spec.armor>0:
		spares = int(data.components.spares)
	for id in spec.arms:
		var rule: Dictionary = data.weapons[id]
		pools[id] = [int(rule.mag),int(rule.reserve)]

# One battle issue costs the formation's existing 1500-point settlement debit.
func issue(supply: int) -> void:
	if supply<1500:
		spares = 0
	var fraction := clampf(supply/1500.0,0,1)
	for a in pools.values():
		a[0] = floori(a[0]*fraction)
		a[1] = floori(a[1]*fraction)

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
	return {"drive":drive_fault,"sight":sight_fault,"spares":spares,"item":item,"pools":pools.duplicate(true),"slot":slot,"remaining":remaining,"posture":posture,"squad":squad,"detached":detached,"walking":walking,"facing":facing}

func restore(row: Dictionary) -> void:
	for id in spec.arms:
		pools[id] = [int(row.pools[id][0]),int(row.pools[id][1])]
	slot = int(row.slot)
	remaining = row.remaining
	posture = int(row.posture)
	squad = int(row.squad)
	detached = row.detached
	walking = row.walking
	facing = row.facing
	drive_fault = row.get("drive",false)
	sight_fault = row.get("sight",false)
	spares = int(row.get("spares",spares))

static func valid(row: Variant, key: String) -> bool:
	if not row is Dictionary or row.get("item")!=key or not row.get("pools") is Dictionary:
		return false
	var arms: Array = data.profiles[key].arms
	if not row.get("drive",false) is bool or not row.get("sight",false) is bool:
		return false
	if not GameState.Forces.whole(row.get("spares",0)) or row.get("spares",0)>data.components.spares:
		return false
	if data.profiles[key].armor==0 and (row.get("spares",0)>0 or row.get("drive",false) or row.get("sight",false)):
		return false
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
