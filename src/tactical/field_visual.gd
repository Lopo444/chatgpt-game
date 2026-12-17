extends Node3D
## Presentation only. The unit owns orders, time, hit rolls and collision.
var turret: Node3D
var gun: Node3D
var muzzle: Node3D
var left: Node3D
var right: Node3D
var phase := 0.0

func configure(scene: PackedScene, team: int) -> void:
    var model := scene.instantiate()
    add_child(model)
    turret = model.find_child("Turret", true, false)
    muzzle = model.find_child("Muzzle", true, false)
    left = model.find_child("LeftLeg", true, false)
    right = model.find_child("RightLeg", true, false)
    gun = model.find_child("Gun", true, false)
    if turret and gun:
        gun.reparent(turret)
    if turret and muzzle:
        muzzle.reparent(gun if gun else turret)
    var mount := model.find_child("RoofMount",true,false)
    if turret and mount:
        mount.reparent(turret)
    if team == 1:
        rotation.y = PI
    var flag := MeshInstance3D.new()
    var band := CylinderMesh.new()
    band.height = 0.045
    band.radial_segments = 24
    band.top_radius = 1.91 if turret else 0.74
    band.bottom_radius = band.top_radius
    var paint := StandardMaterial3D.new()
    paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    paint.albedo_color = Color(0.09,0.54,1,0.48) if team == 0 else Color(1,0.18,0.09,0.48)
    flag.mesh = band
    flag.material_override = paint
    flag.position.y = 0.045
    add_child(flag)

func advance(velocity: Vector3, dt: float) -> void:
    var moving := velocity.length_squared() > 0.01
    if moving:
        var heading := atan2(-velocity.x,-velocity.z)
        if turret:
            turret.rotation.y = move_toward(wrapf(turret.rotation.y + rotation.y - heading,-PI,PI),0,dt)
        rotation.y = heading
    if left and right:
        phase = fmod(phase + velocity.length() * dt * 4.0, TAU) if moving else 0.0
        left.rotation.x = 0.46 * sin(phase)
        right.rotation.x = -left.rotation.x

func shot_origin(destination: Vector3) -> Vector3:
    var delta := destination - global_position
    if delta.x * delta.x + delta.z * delta.z > 0.0001:
        var pivot := turret if turret else self
        pivot.global_rotation.y = atan2(-delta.x,-delta.z)
        if gun:
            var offset := destination - gun.global_position
            var horizontal := Vector2(offset.x,offset.z).length()
            gun.rotation.x = clampf(atan2(offset.y,horizontal),-0.15,0.35)
    return muzzle.global_position if muzzle else global_position + Vector3.UP * 1.5
