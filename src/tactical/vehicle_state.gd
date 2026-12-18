extends RefCounted
## Fixed-step state only. No meshes, scene paths or rendering clocks.
static var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tactical/chassis.json"))
var spec: Dictionary
var tracked := false
# Negative IDs are organic billets scoped to this vehicle. Positive IDs are roster members.
var crew := []
var losses := 0
var cover_open := false
var wheel := -1
var spring := false
var speed := 0.
var yaw := 0.
var pitch := 0.
var ready := false
var active := false
var reverse := false
var braking := false
var travel := Vector2.ZERO
var steering := 0.

func _init(item: String) -> void:
    spec = profiles[item]
    tracked = spec.drive=="tracks"
    if tracked:
        crew = [-1,-2,-3,-4]

func available(i: int) -> bool:
    return not tracked or crew[i]!=0

func tag(i: int) -> String:
    if crew[i]>0:
        return "#"+str(crew[i])
    if crew[i]<0:
        return "On"
    return "Lost" if losses & (1<<i) else "Empty"

func casualty(slot: int) -> int:
    var prior: int = crew[slot]
    if prior<0:
        losses |= 1<<slot
    crew[slot] = 0
    return prior

func aim(kit, origin: Vector3, target: Vector3, dt: float) -> void:
    active = true
    ready = false
    if not tracked or not target.is_finite() or kit.jammed() or not available(1):
        return
    var delta := target-origin-Vector3.UP*float(spec.turret_y)
    var desired := atan2(-delta.x,-delta.z)
    var incline := atan2(delta.y,Vector2(delta.x,delta.z).length())
    var rate := (.55 if kit.sight_fault else 1.)*(1. if available(2) else .65)
    if available(2) and not kit.sight_fault:
        rate *= kit.package.get("tracking",1.)
    yaw = rotate_toward(yaw,desired,dt*kit.family.traverse*rate)
    var angle := clampf(incline,kit.family.min_pitch,kit.family.max_pitch)
    pitch = move_toward(pitch,angle,dt*kit.family.elevation*rate)
    ready = absf(angle_difference(yaw,desired))<spec.aim_error and absf(pitch-angle)<spec.aim_error and absf(incline-angle)<spec.aim_error

func drive(kit, desired: float, limit: float, distance: float, grade: float, dt: float) -> float:
    var mass: float = kit.package.get("inertia",1.)
    var grip := clampf(1.-absf(grade)*1.45,.28,1.)*(.56 if wheel>=0 else 1.)
    var turn: float = kit.spec.turn*grip/mass
    var old: float = kit.facing
    if reverse:
        desired = wrapf(desired+PI,-PI,PI)
    var error := angle_difference(old,desired)
    steering = clampf(error,-.48,.48)
    if not tracked:
        turn *= clampf(.24+absf(speed)*.14,.24,1.)
    kit.facing = rotate_toward(old,desired,turn*dt)
    if kit.jammed():
        yaw = wrapf(yaw+angle_difference(old,kit.facing),-PI,PI)
    var brakes: float = spec.brake*grip/mass
    var desired_speed := minf(limit,sqrt(maxf(0.,2.*brakes*distance)))*maxf(0.,cos(error))
    desired_speed *= clampf(1.-grade*1.9,.25,1.08)*(.68 if spring else 1.)*(.5 if wheel>=0 else 1.)
    if reverse:
        desired_speed *= -.44
    if braking:
        desired_speed = 0.
    var decelerating := absf(desired_speed)<absf(speed) or speed*desired_speed<0.
    speed = move_toward(speed,desired_speed,dt*(brakes if decelerating else spec.accel*grip/mass))
    return speed

func roll(distance: float, turn: float) -> void:
    var difference: float = turn*spec.half_gauge
    travel += Vector2(distance-difference,distance+difference)

func snapshot() -> Dictionary:
    return {"crew":crew.duplicate(),"lost":losses,"hatch":cover_open,"wheel":wheel,"spring":spring,
        "yaw":yaw,"pitch":pitch,"speed":speed,"left":travel.x,"right":travel.y}

func restore(row: Dictionary) -> void:
    crew.clear()
    for member in row.crew:
        crew.append(int(member))
    losses = int(row.lost)
    cover_open = row.hatch
    wheel = int(row.wheel)
    spring = row.spring
    speed = row.speed
    yaw = row.yaw
    pitch = row.pitch
    travel = Vector2(row.left,row.right)
    active = true

static func valid(row: Variant, key: String) -> bool:
    if not profiles.has(key) or not row is Dictionary or not row.get("crew") is Array:
        return false
    var tank := key=="main_battle_tank"
    if row.crew.size()!=(4 if tank else 0) or not row.get("spring") is bool or not row.get("hatch") is bool:
        return false
    if not GameState.Forces.whole(row.get("lost")) or row.lost>15 or (not tank and (row.lost!=0 or row.hatch)):
        return false
    for name in ["yaw","pitch","speed","left","right","wheel"]:
        var v = row.get(name)
        if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v) or absf(v)>1e7:
            return false
    if absf(row.speed)>100 or absf(row.pitch)>1.57 or row.wheel!=floor(row.wheel) or row.wheel< -1 or row.wheel>(-1 if tank else 7):
        return false
    var used := {}
    for i in row.crew.size():
        var id = row.crew[i]
        if typeof(id) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(id) or id>1e7 or id!=floor(id):
            return false
        if id<0 and (id!= -i-1 or int(row.lost)&(1<<i)):
            return false
        if id>0 and used.has(int(id)):
            return false
        if id>0:
            used[int(id)] = true
    return true
