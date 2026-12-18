extends RefCounted

static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactical/loadouts.json"))
static var packages: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactical/field_packages.json"))
const TRACK := 1
const ENGINE := 2
const TRAVERSE := 4
const BREECH := 8
var failures := 0
var family: Dictionary = {}
var variant := "line"
var package: Dictionary = {}
const Vehicle = preload("res://src/tactical/vehicle_state.gd")
const ControlState = preload("res://src/tactical/fire_control.gd")
var fire: ControlState
var vehicle: Vehicle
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

func configure_package(id: String) -> void:
	variant = id
	package = family.variants[id] if not family.is_empty() else {}
	spec = data.profiles[item]
	if not package.is_empty():
		spec = spec.duplicate()
		spec.name = package.name
		spec.armor = roundi(spec.armor*package.get("armor_scale",1.0))

func eye_height() -> float:
	return [1.65,1.18,.64][posture]

func handling() -> Dictionary:
	return packages.handling.get(spec.arms[slot],{})

func immobilized() -> bool:
	return (failures & (TRACK|ENGINE))!=0

func jammed() -> bool:
	return (failures & (TRAVERSE|BREECH))!=0

func damage_component(aspect: float) -> void:
	# A repeated qualifying impact on a degraded system can disable it.
	if aspect>0.45:
		if sight_fault and item=="main_battle_tank":
			failures |= BREECH if failures & TRAVERSE else TRAVERSE
		sight_fault = true
	else:
		if drive_fault and item=="main_battle_tank":
			failures |= ENGINE if aspect< -0.45 else TRACK
		drive_fault = true

func repair() -> bool:
	if spares<=0 or not (drive_fault or sight_fault or (vehicle and (vehicle.spring or vehicle.wheel>=0))):
		return false
	spares -= 1
	if failures:
		failures &= failures-1
	elif vehicle and vehicle.wheel>=0:
		vehicle.wheel = -1
	elif vehicle and vehicle.spring:
		vehicle.spring = false
	elif drive_fault:
		drive_fault = false
	else:
		sight_fault = false
	return true

func condition() -> String:
	if failures:
		var labels := PackedStringArray()
		for pair in [[TRACK,"Track"],[ENGINE,"Engine"],[TRAVERSE,"Turret"],[BREECH,"Gun"]]:
			if failures & pair[0]:
				labels.append(pair[1])
		return "+".join(labels)+" out"
	if vehicle and vehicle.wheel>=0:
		return "Wheel "+str(vehicle.wheel+1)
	if vehicle and vehicle.spring:
		return "Suspension"
	if drive_fault and sight_fault:
		return "Drive + sight"
	if drive_fault:
		return "Drive"
	if sight_fault:
		return "Sight"
	return "OK"

func _init(key: String) -> void:
	item = key
	if key=="rifle_squad":
		fire = ControlState.new()
	if Vehicle.profiles.has(key):
		vehicle = Vehicle.new(key)
	family = packages.families.get(key,{})
	configure_package("line")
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
	return equip((slot+1)%spec.arms.size())

func equip(index: int) -> bool:
	if remaining>0 or index==slot or index<0 or index>=spec.arms.size():
		return false
	if fire:
		fire.reset_input()
		fire.impulse = 0.
	slot = index
	return true

func reload_weapon() -> bool:
	if remaining>0 or rounds()[1]<=0 or rounds()[0]>=rule().mag:
		return false
	if fire:
		fire.burst = 0
		fire.volley = 0
	remaining = rule().reload
	return true

func advance(dt: float) -> void:
	if fire:
		fire.advance(self,dt)
	if remaining<=0 or (vehicle and not vehicle.available(3)):
		return
	remaining = maxf(0,remaining-dt)
	if remaining==0:
		var a := rounds()
		var n := mini(rule().mag-a[0],a[1])
		a[0] += n
		a[1] -= n

func spend() -> bool:
	if fire and fire.mode(self)=="safe":
		return false
	if jammed() or (vehicle and not vehicle.available(1)) or remaining>0 or rounds()[0]<=0:
		return false
	rounds()[0] -= 1
	if rounds()[0]==0:
		reload_weapon()
	return true

func snapshot() -> Dictionary:
	var result := {"package":variant,"failures":failures,"drive":drive_fault,"sight":sight_fault,"spares":spares,"item":item,"pools":pools.duplicate(true),"slot":slot,"remaining":remaining,"posture":posture,"squad":squad,"detached":detached,"walking":walking,"facing":facing}
	if vehicle:
		result.vehicle = vehicle.snapshot()
	if fire:
		result.fire = fire.snapshot()
	return result

func restore(row: Dictionary) -> void:
	configure_package(row.get("package","line"))
	failures = int(row.get("failures",0))
	for id in spec.arms:
		pools[id] = [int(row.pools[id][0]),int(row.pools[id][1])]
	slot = int(row.slot)
	if fire:
		if row.has("fire"):
			fire.restore(row.fire)
		else:
			fire = ControlState.new()
	remaining = row.remaining
	posture = int(row.posture)
	squad = int(row.squad)
	detached = row.detached
	walking = row.walking
	facing = row.facing
	if vehicle:
		vehicle.yaw = facing
		if row.has("vehicle"):
			vehicle.restore(row.vehicle)
	drive_fault = row.get("drive",false)
	sight_fault = row.get("sight",false)
	spares = int(row.get("spares",spares))

static func valid(row: Variant, key: String) -> bool:
	if not row is Dictionary or row.get("item")!=key or not row.get("pools") is Dictionary:
		return false
	if row.has("vehicle") and not Vehicle.valid(row.vehicle,key):
		return false
	var choice = row.get("package","line")
	if not choice is String or (choice!="line" and not packages.families.get(key,{}).get("variants",{}).has(choice)):
		return false
	var state = row.get("failures",0)
	if not GameState.Forces.whole(state) or state>15 or (state!=0 and key!="main_battle_tank"):
		return false
	if (int(state)&3 and not row.get("drive",false)) or (int(state)&12 and not row.get("sight",false)):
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
	if row.has("fire") and (key!="rifle_squad" or not ControlState.valid(row.fire,arms,packages.handling,int(row.slot))):
		return false
	for id in arms:
		var a = row.pools.get(id)
		var weapon: Dictionary = data.weapons[id]
		if not a is Array or a.size()!=2 or not GameState.Forces.whole(a[0]) or not GameState.Forces.whole(a[1]) or a[0]>weapon.mag or a[1]>weapon.reserve:
			return false
	return row.get("walking") is bool and row.get("detached") is bool
