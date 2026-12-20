extends RefCounted
## Observes authoritative actor/equipment state. Never alters an input, kit, or simulation timer.
enum State { SUSPENDED, UNAVAILABLE, LOADING, SAFE, NEEDS_RELOAD, EMPTY, RECOVERY, RELEASE, READY }
var status := State.SUSPENDED
var remaining := 0.
var progress := -1.
var loaded := 0
var reserve := 0
var selector := ""

func project(kit, cooldown: float, captured: bool, possessed: bool) -> void:
    progress = -1.
    remaining = maxf(0.,kit.remaining)
    var ammo: Array = kit.rounds()
    loaded = ammo[0]
    reserve = ammo[1]
    selector = kit.fire.mode(kit).to_upper() if kit.fire else ""
    if not captured:
        status = State.SUSPENDED
    elif kit.jammed() or (kit.vehicle and (not kit.vehicle.available(1) or (kit.vehicle.tracked and not kit.vehicle.ready))):
        status = State.UNAVAILABLE
    elif remaining>0.:
        status = State.LOADING
        progress = clampf(1.-remaining/maxf(.001,float(kit.rule().reload)),0.,1.)
    elif selector=="SAFE":
        status = State.SAFE
    elif loaded<=0:
        status = State.NEEDS_RELOAD if reserve>0 else State.EMPTY
    elif cooldown>0.:
        status = State.RECOVERY
    elif kit.fire and not kit.fire.allowed(kit,possessed):
        status = State.RELEASE
    else:
        status = State.READY

func label() -> String:
    match status:
        State.SUSPENDED: return "INPUT PAUSED"
        State.UNAVAILABLE: return "UNAVAILABLE"
        State.LOADING: return "RELOADING  %.1fs" % remaining
        State.SAFE: return "SAFE"
        State.NEEDS_RELOAD: return "R   RELOAD"
        State.EMPTY: return "NO AMMO"
        State.RECOVERY: return "RECOVERING"
        State.RELEASE: return "RELEASE INPUT"
    return "READY"

static func strip_width(screen_width: float, count: int) -> float:
    if count<=0:
        return 0.
    return clampf((screen_width-24.-float(count-1)*5.)/float(count),18.,134.)
