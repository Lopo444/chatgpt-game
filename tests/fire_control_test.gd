extends SceneTree
const Kit = preload("res://src/tactical/loadout.gd")
var failures := 0
var f
var u
var o

func _initialize() -> void:
    run.call_deferred()

func check(value: bool, label: String) -> void:
    if not value:
        failures += 1
        printerr("FAIL ",label)

func ticks(pressed: bool, count: int) -> void:
    u.trigger = pressed
    u.aim_point = u.position+Vector3(0,-3,-13)
    for i in count:
        u.tick(.02,[],f.navigation.grids.infantry,[],f.battlefield_half,f)
        f._clean_tracers(.02)
        f.effects.advance(.02)

func run() -> void:
    f = load("res://scenes/tactical/rts_demo.tscn").instantiate()
    root.add_child(f)
    f.set_physics_process(false)
    f.set_process(false)
    f.paused = false
    u = f.units[0]
    o = f.orders
    f.hud.select_all(u)
    o.command(KEY_V)
    o.command(KEY_I)
    var k = u.kit
    var control = k.fire
    var initial: int = k.rounds()[0]+k.rounds()[1]
    var group = k.squad
    ticks(true,1)
    check(u.shots_fired==1 and control.impulse>0 and u.cooldown_left>0,"First impulse")
    check(f.tracers.size()==1 and not f.tracers[0].cannon and f.tracers[0].surface!="","One impact pending")
    ticks(true,22)
    check(u.shots_fired==1 and control.impulse==0 and not f.effects.live.is_empty(),"Semi held, recovery and delayed ground impact")
    ticks(false,1)
    ticks(true,1)
    check(u.shots_fired==2,"Semi rearmed")
    ticks(false,15)
    o.command(KEY_M)
    ticks(true,1)
    check(control.burst==2,"Burst begins")
    o.command(KEY_I)
    ticks(false,20)
    check(u.shots_fired==5 and control.burst==0,"Burst completes after release and camera switch")
    ticks(true,12)
    check(u.shots_fired==5,"Press during burst pause cannot become a delayed burst")
    ticks(false,1)
    ticks(true,42)
    check(u.shots_fired==8,"Held burst cannot retrigger")
    ticks(false,1)
    o.command(KEY_M)
    ticks(true,13)
    check(u.shots_fired==11 and control.impulse>1.,"Auto cadence and accumulation")
    ticks(false,22)
    check(u.shots_fired==11,"Auto release")
    o.command(KEY_M)
    ticks(true,32)
    check(control.mode(k)=="safe" and u.shots_fired==11 and not k.spend(),"Safety")
    ticks(false,1)
    o.command(KEY_M)
    o.command(KEY_M)
    o.command(KEY_I)
    o.command(KEY_R)
    ticks(true,9)
    u.presentation.advance(Vector3.ZERO,.05)
    if u.presentation.motion:
        check(u.presentation.player.current_animation=="ops/reload","Reload animation")
    var left: float = k.remaining
    var magazine: int = k.rounds()[0]
    o.command(KEY_Y)
    check(k.slot==0 and left>0 and u.shots_fired==11,"Blocked during reload")
    o.command(KEY_V)
    check(not u.possessed and k.remaining==left and k.squad==group and control.mode(k)=="burst","RTS continuity")
    var snap: Dictionary = JSON.parse_string(JSON.stringify(f.snapshot_field()))
    check(Kit.valid(snap.units[0].kit,k.item),"Saved state valid")
    k.remaining = 0.
    control.rotate(k)
    f.restore_field(snap)
    check(k.fire.mode(k)=="burst" and is_equal_approx(k.remaining,left) and k.rounds()[0]==magazine,"Field restore")
    var bad: Dictionary = k.snapshot()
    bad.fire.modes.sidearm = "auto"
    check(not Kit.valid(bad,k.item),"Reject unsupported mode")
    bad.erase("fire")
    check(Kit.valid(bad,k.item),"Legacy state")
    o.command(KEY_V)
    o.command(KEY_I)
    o.command(KEY_R)
    check(k.remaining==0 and k.rounds()[0]==magazine,"Cancel without issue")
    o.command(KEY_R)
    ticks(false,180)
    check(k.rounds()[0]==k.rule().mag and k.rounds()[0]+k.rounds()[1]==initial-11,"Conserved issue")
    o.command(KEY_Y)
    o.command(KEY_M)
    check(k.slot==1 and k.fire.mode(k)=="safe","Pistol selector")
    o.command(KEY_M)
    check(k.fire.mode(k)=="semi","No pistol auto")
    k.rounds()[0] = 1
    k.rounds()[1] = 0
    ticks(true,1)
    ticks(false,20)
    ticks(true,1)
    check(u.shots_fired==12 and k.rounds()[0]==0,"Empty")
    o.command(KEY_Y)
    check(k.fire.mode(k)=="burst" and k.rounds()[0]==k.rule().mag,"Remembered per weapon")
    o.leave()
    k.configure_package("observer")
    u.apply_weapon()
    o.command(KEY_V)
    o.command(KEY_I)
    if o.view is Weapon:
        check(o.view.parts.Optic.visible and o.view.parts.Suppressor.visible and not o.view.parts.Crown.visible,"Variant attachments")
    o.leave()
    var other = f.units[1]
    var enemy = f.units.filter(func(x):return x.team==1 and x.kind=="infantry")[0]
    var their_ammo: int = other.kit.rounds()[0]
    other.kit.fire.rotate(other.kit)
    other.kit.fire.rotate(other.kit)
    other.kit.fire.rotate(other.kit)
    other._fire(enemy,f)
    check(other.kit.rounds()[0]==their_ammo and not other.shots_fired,"AI safety")
    var hp: float = enemy.hp
    enemy.position = u.position+Vector3.FORWARD*6.
    u.base_accuracy = 12.
    u.rng.seed = 63
    u._fire(enemy,f)
    var result: float = enemy.hp
    f._clean_tracers(.4)
    f.effects.advance(.2)
    check(result<hp and result==enemy.hp and k.rounds()[0]==k.rule().mag-1,"One AI damage and one round")
    check(k.fire.burst==2 and other.kit.fire.burst==0 and other.kit.rounds()[0]==their_ammo,"Concurrent state independent")
    for key in ["wood","vegetation","armor","metal","soil","pavement","concrete"]:
        f.effects.bullet_hit(f.camera.position+Vector3.FORWARD*3,key,Vector3.BACK)
    check(f.effects.live.size()<=96 and result==enemy.hp,"Effects bounded and read only")
    f.effects.advance(12.)
    check(f.effects.live.is_empty(),"Pool cleanup")
    # Project a distant enemy over the cursor. It must not absorb the input.
    o.command(KEY_V)
    o.command(KEY_I)
    enemy.position = f.camera.position-f.camera.global_basis.z*(u.weapon_range+30.)-Vector3.UP
    o.drive(Vector2.ZERO,root.get_visible_rect().size*.5,true)
    check(u.target!=enemy,"Out of range aim assist")
    o.leave()
    f.free()
    if failures==0:
        print("Fire control tests passed.")
    quit(1 if failures else 0)

const Weapon = preload("res://src/tactical/arm_view.gd")
