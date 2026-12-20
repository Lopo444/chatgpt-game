extends Node3D
## The camera holds one local assembly. No firing or inventory logic here.
const Stride := preload("res://src/tactical/first_person_stride_presentation.gd")
var stride: Stride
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
var pose: Dictionary
var pace := 0.
var drift := Vector2.ZERO
var prior := Vector3.INF
var posture_dip := 0.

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
    if not world and Stride.FLAG in OS.get_cmdline_user_args():
        stride=Stride.new()
    equip(unit)

func equip(unit) -> void:
    if stride:
        stride.reset()
    if assembly:
        assembly.hide()
        assembly.queue_free()
    assembly = Node3D.new()
    add_child(assembly)
    parts.clear()
    var kit = unit.kit
    slot = kit.slot
    family = Finish.library[kit.handling().family]
    pose = family.pose
    ads = 0.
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
    draw_time = minf(pose.draw,draw_time+dt)
    elapsed += dt
    pace = lerpf(pace,clampf(unit.velocity.length()/5.,0,1),1.-exp(-dt*13.))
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
    var draw := 1.-smoothstep(0.,pose.draw,draw_time)
    var forward := -get_parent_node_3d().global_basis.z
    var delta := Vector2.ZERO
    if prior.is_finite() and dt>0.:
        var relative := get_parent_node_3d().global_basis.inverse()*(forward-prior)
        delta = Vector2(relative.x,relative.y).limit_length(.045)/maxf(dt,.008)
    prior = forward
    drift = drift.lerp(delta.limit_length(3.),1.-exp(-dt*16.))
    posture_dip = lerpf(posture_dip,unit.kit.posture*.009,1.-exp(-dt*12.))
    ads = move_toward(ads,1. if kit.fire.aiming and not reloading else 0.,dt*5.7)
    var settle := smoothstep(0.,1.,ads)
    var hip := socket(family.hip)
    var line := socket(config.get("sight",family.sight))
    var gain: float = kit.fire.impulse
    impulse = gain*(.65*exp(-age*14.)+.35)*(1.-exp(-age*128.))
    var sway := Vector3(.007*sin(phase)*pace,.005*cos(2.*phase)*pace+.0015*sin(elapsed*2.2),0.)*(1.-settle*.85)
    sway -= Vector3(drift.x*.004,drift.y*.004+posture_dip,0.)*(1.-settle)
    var dip := maxf(lift,draw)
    var compact: bool = family.source=="pistol"
    position = hip.lerp(line,settle)+sway+Vector3(-.085*lift,-.14*draw+.105*lift,profile.kick*impulse+.026*lift)
    if stride:
        var horizontal: Vector3 = unit.velocity
        horizontal.y=0.
        var in_view := get_parent_node_3d().global_basis.transposed()*horizontal
        stride.tick(Vector2(in_view.x,in_view.z),dt)
        position+=stride.offset(settle)
    # Keep the rear of the assembly ahead of the camera during high cant.
    position.z = minf(position.z,-.315 if compact else -.342)
    rotation = Vector3(.056*(1.-settle)+impulse*profile.rise-dip*.17,.14*(1.-settle)+lift*(.13 if compact else .27),-.07*(1.-settle)+dip*(.46 if compact else .69)+impulse*.012)

    if stride:
        rotation+=stride.cant(settle)

func cycle_parts(kit, slide: float, remove: float, progress: float) -> void:
    var extract := socket(pose.extract)*remove
    for key in family.magazine:
        parts[key].position = extract
    for key in family.slide:
        parts[key].position.z = .033*slide
    if family.source=="pistol":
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
    var grab := socket(pose.grab)
    parts.Left.position = support.lerp(grab,reach)+extract*reach
    parts.Left.position.x -= .058*sin(reach*PI)
    # Keep the gloved palm on the moving magazine during extraction.
    var sweep := sin(reach*PI)
    parts.Left.rotation.z = -.11*sweep
    parts.Left.rotation.x = .14*sweep
