extends RefCounted
## One selector per carried firearm. Trigger edges belong to the operator,
## while magazine, mode and recovery remain with the kit in every camera.
var modes := {}
var latched := false
var burst := 0
var volley := 0
var impulse := 0.
var age := 10.
var aiming := false
var shot_slot := -1

func reset_input() -> void:
    latched = false
    burst = 0
    volley = 0
    aiming = false

func mode(kit) -> String:
    return modes.get(kit.spec.arms[kit.slot],"semi")

func rotate(kit) -> void:
    var list: Array = kit.handling().modes
    modes[kit.spec.arms[kit.slot]] = list[(list.find(mode(kit))+1)%list.size()]
    reset_input()

func advance(kit, dt: float) -> void:
    age = minf(10.,age+dt)
    if impulse>0:
        impulse = maxf(0.,impulse-dt*kit.handling().recover)

func allowed(kit, manual: bool) -> bool:
    match mode(kit):
        "safe": return false
        "semi": return not manual or not latched
        "burst": return not manual or burst>0 or not latched
    return true

func discharge(kit, manual: bool, motion: float, deliberate: float) -> float:
    var h: Dictionary = kit.handling()
    var selected := mode(kit)
    var period: float = h.period[selected]
    shot_slot = kit.slot
    age = 0.
    latched = manual
    var gain: float = [1.,.78,.59][kit.posture]*(.66 if aiming else 1.)*(1.+minf(motion*.055,.35))
    impulse = minf(h.limit,impulse+gain)
    if selected=="burst":
        if burst==0:
            burst = int(h.burst)
        burst -= 1
        if burst==0:
            period = h.burst_pause if manual else deliberate
    elif not manual:
        volley += 1
        if selected=="semi" or volley>=int(h.get("volley",1)):
            period = deliberate
            volley = 0
    if kit.remaining>0 or kit.rounds()[0]==0:
        burst = 0
        volley = 0
    return period

func snapshot() -> Dictionary:
    return {"modes":modes.duplicate(),"impulse":impulse,"age":age,"slot":shot_slot,"burst":burst,"volley":volley}

func restore(row: Dictionary) -> void:
    reset_input()
    modes = row.modes.duplicate()
    impulse = row.impulse
    age = row.age
    shot_slot = int(row.slot)
    burst = int(row.burst)
    volley = int(row.volley)

static func valid(row: Variant, weapons: Array, handling: Dictionary, slot: int) -> bool:
    if not row is Dictionary or not row.get("modes") is Dictionary:
        return false
    for name in row.modes:
        if name not in weapons or row.modes[name] not in handling[name].modes:
            return false
    for key in ["impulse","age","slot","burst","volley"]:
        var n = row.get(key)
        if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n<(-1 if key=="slot" else 0) or n>10:
            return false
        if key in ["slot","burst","volley"] and floor(n)!=n:
            return false
    var id: String = weapons[slot]
    var mode_name: String = row.modes.get(id,"semi")
    return row.slot<weapons.size() and row.impulse<=4. and row.burst<handling[id].get("burst",1) and row.volley<handling[id].get("volley",1) and (row.burst==0 or mode_name=="burst") and (row.volley==0 or mode_name=="auto")
