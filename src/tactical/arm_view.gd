extends Node3D
## The camera holds one local assembly. No firing or inventory logic here.
const Finish = preload("res://src/tactical/arm_finish.gd")
var parts := {}
var family: Dictionary
var config: Dictionary
var slot := -1
var phase := 0.
var elapsed := 0.
var ads := 0.
var muzzle := Marker3D.new()
var port := Marker3D.new()
var impulse := 0.
var age := 0.
var draw_time := .28
var aim_fov := 57.
var assembly: Node3D
var world := false

static func available() -> bool:
    if OS.get_environment("FIELD_SIMPLE_VIEW")=="1":
        return false
    for file in ["rifle","pistol","hands"]:
        if not ResourceLoader.exists(Finish.ROOT+file+".glb"):
            return false
    return true

func build(unit) -> void:
    add_child(muzzle)
    add_child(port)
    equip(unit)

func equip(unit) -> void:
    if assembly:
        assembly.hide()
        assembly.queue_free()
    assembly = Node3D.new()
    add_child(assembly)
    parts.clear()
    var kit = unit.kit
    slot = kit.slot
    family = Finish.library[kit.handling().family]
    config = family.configs.get(kit.package.configuration,family.configs.line)
    Finish.populate(assembly,family.source,parts,config)
    if not world:
        Finish.populate(assembly,"hands",parts,config)
    if config.get("aperture",false):
        aperture()
    muzzle.position = socket(config.get("muzzle",family.muzzle))
    port.position = socket(family.eject)
    aim_fov = config.get("aim_fov",family.aim_fov)
    draw_time = 0.

# Aperture and cross-pin share the bore frame. Only the iron kit uses this mount.
func mount(mesh: Mesh, at: Vector3, roll := 0.) -> MeshInstance3D:
    var part := MeshInstance3D.new()
    assembly.add_child(part)
    part.mesh = mesh
    part.material_override = Finish.surface("coated_steel",Color("49484a"))
    part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    part.position = at
    part.rotation.z = roll
    return part

func aperture() -> void:
    var ring := TorusMesh.new()
    ring.inner_radius = .008
    ring.outer_radius = .0118
    ring.rings = 36
    ring.ring_segments = 10
    mount(ring,Vector3(0,.070,-.008)).rotation.x = PI*.5
    var stand := CylinderMesh.new()
    stand.top_radius = .005
    stand.bottom_radius = .012
    stand.height = .031
    mount(stand,Vector3(0,.045,-.008))
    var pin := CylinderMesh.new()
    pin.top_radius = .005
    pin.bottom_radius = .005
    pin.height = .034
    mount(pin,Vector3(0,.042,-.008),PI*.5)
    for side in [-1,1]:
        var nut := CylinderMesh.new()
        nut.radial_segments = 12
        nut.top_radius = .007
        nut.bottom_radius = .007
        nut.height = .006
        mount(nut,Vector3(side*.014,.042,-.008),PI*.5)

func socket(v: Array) -> Vector3:
    return Vector3(v[0],v[1],v[2])

func update_pose(unit,dt: float) -> void:
    var kit = unit.kit
    if kit.slot!=slot or config!=family.configs.get(kit.package.configuration,family.configs.line):
        equip(unit)
    var profile: Dictionary = kit.handling()
    draw_time = minf(.28,draw_time+dt)
    elapsed += dt
    var pace := clampf(unit.velocity.length()/5.,0,1)
    phase += dt*pace*11.
    age = kit.fire.age if kit.fire.shot_slot==slot else 10.
    var cycle := clampf(age/profile.cycle_time,0.,1.)
    var slide := sin(PI*pow(cycle,.69))
    var reloading: bool = kit.remaining>0.
    var progress: float = 1.-kit.remaining/kit.rule().reload if reloading else 0.
    var lift := smoothstep(.04,.28,progress)*(1.-smoothstep(.71,.98,progress))
    var remove := smoothstep(.19,.41,progress)*(1.-smoothstep(.53,.77,progress))
    if kit.rounds()[0]==0 and age>.04 and progress<.86:
        slide = 1.
    cycle_parts(kit,slide,remove,progress)
    if world:
        return
    var draw := 1.-smoothstep(0.,.28,draw_time)
    ads = move_toward(ads,1. if kit.fire.aiming and not reloading else 0.,dt*5.7)
    var settle := smoothstep(0.,1.,ads)
    var hip := socket(family.hip)
    var line := socket(config.get("sight",family.sight))
    var gain: float = kit.fire.impulse
    impulse = gain*(.65*exp(-age*14.)+.35)*(1.-exp(-age*128.))
    var sway := Vector3(.007*sin(phase)*pace,.005*cos(2.*phase)*pace+.0015*sin(elapsed*2.2),0.)*(1.-settle*.85)
    var dip := maxf(lift,draw)
    position = hip.lerp(line,settle)+sway+Vector3(-.085*lift,-.14*draw+.105*lift,profile.kick*impulse+.026*lift)
    rotation = Vector3(.056*(1.-settle)+impulse*profile.rise-dip*.17,.14*(1.-settle)+lift*.27,-.07*(1.-settle)+dip*.73+impulse*.012)

func cycle_parts(kit, slide: float, remove: float, progress: float) -> void:
    var extract := Vector3(0,-.165,.026 if slot==1 else -.032)*remove
    for key in family.magazine:
        parts[key].position = extract
    for key in family.slide:
        parts[key].position.z = .033*slide
    if slot==1:
        parts.Hammer.rotation.x = -.17*slide
        parts.SlideCatch.position.y = .003 if slide==1. else 0.
        parts.Bullet.visible = kit.rounds()[0]>0 or progress>.55
        parts.Case.visible = parts.Bullet.visible
    parts.Trigger.position.z = .005*slide
    if world:
        return
    parts.Right.position = socket(family.strong)
    var support := socket(family.support)
    var reach := smoothstep(.02,.20,progress)*(1.-smoothstep(.78,.98,progress))
    var grab := Vector3(-.002,-.088,.19) if slot==0 else Vector3(-.024,-.125,.24)
    parts.Left.position = support.lerp(grab,reach)+extract
    parts.Left.position.x -= .058*sin(reach*PI)
    parts.Left.rotation.z = -.15*reach
    parts.Left.rotation.x = .22*reach
