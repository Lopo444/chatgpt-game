extends RefCounted
## The local cache splits only the near representation. No additional collision bodies.
var wheels := []
var original: Mesh
var replacement: Mesh
var centers := []
var radii := []
var hatch: MeshInstance3D
var near := false
var elapsed := 1.
var slope := Vector2.ZERO
var bounce := 0.
var last_speed := 0.
var last_heading := 0.
var last_distance := Vector2.ZERO
var loss := -1
var supports := []
var smoke_timer := 0.
var settle := 0.

func apply_materials(part: ArrayMesh, source: Mesh) -> void:
    for j in part.get_surface_count():
        if part.surface_get_material(j)==null:
            part.surface_set_material(j,source.surface_get_material(int(part.surface_get_name(j))))

func bind(view, name: String) -> void:
    last_heading = view.get_parent().kit.facing
    var path := "res://assets/local_detail/mechanics/".path_join(name+".res")
    if not ResourceLoader.exists(path):
        return
    var cache: Resource = load(path)
    centers = cache.get_meta("centers")
    radii = cache.get_meta("radii")
    var parts: Dictionary = cache.get_meta("Hull")
    original = view.hull.mesh
    replacement = parts[0]
    apply_materials(replacement,original)
    for i in centers.size():
        var wheel := MeshInstance3D.new()
        wheel.name = "Axle"+str(i)
        wheel.mesh = parts[i+1]
        apply_materials(wheel.mesh,original)
        wheel.position = centers[i]
        wheel.hide()
        view.hull.add_child(wheel)
        wheels.append(wheel)
        supports.append(0.)
    if not cache.has_meta("Turret"):
        return
    var roof: Dictionary = cache.get_meta("Turret")
    for piece in roof.values():
        apply_materials(piece,view.turret.mesh)
    view.turret.mesh = roof[0]
    hatch = MeshInstance3D.new()
    hatch.name = "CrewHatch"
    hatch.mesh = roof[1]
    hatch.position = cache.get_meta("hinge")
    view.turret.add_child(hatch)
    # Dark recess below the original lid. It hides the unmodeled crew compartment.
    var well := MeshInstance3D.new()
    var shape := CylinderMesh.new()
    shape.top_radius = .216 if name=="leopard" else .24
    shape.bottom_radius = shape.top_radius
    shape.height = .009
    var dark := StandardMaterial3D.new()
    dark.albedo_color = Color(.022,.024,.022)
    dark.roughness = .96
    shape.material = dark
    well.mesh = shape
    well.position = hatch.position+Vector3(0,-.012,-.259 if name=="leopard" else -.302)
    view.turret.add_child(well)

func terrain(field, p: Vector3, basis: Basis, state) -> void:
    var front := basis.z*float(state.spec.half_length)
    var right := basis.x*float(state.spec.half_gauge)
    slope.x = clampf(atan2(field.terrain_height_at(p-front)-field.terrain_height_at(p+front),front.length()*2.),-.31,.31)
    slope.y = clampf(atan2(field.terrain_height_at(p+right)-field.terrain_height_at(p-right),right.length()*2.),-.27,.27)
    if not near:
        return
    var center: float = field.terrain_height_at(p)
    var sin_pitch := sin(slope.x)
    var sin_roll := sin(slope.y)
    var limit := .037 if state.tracked else .112
    for i in centers.size():
        var c: Vector3 = centers[i]
        var ground: float = field.terrain_height_at(p+basis*Vector3(c.x,0,c.z))-center
        var offset := ground+c.z*sin_pitch-c.x*sin_roll
        supports[i] = clampf(offset,-limit,limit)

func advance(view, velocity: Vector3, dt: float) -> void:
    var u = view.get_parent()
    var state = u.kit.vehicle
    var field = u.get_parent()
    var model := view.get_child(0) as Node3D
    var delta := angle_difference(last_heading,u.kit.facing)
    last_heading = u.kit.facing
    view.rotation.y = last_heading
    var rate := 1.-exp(-dt*9.)
    var speed := velocity.dot(-view.global_basis.z)
    var travel: Vector2 = state.travel
    if not state.active:
        travel = last_distance+Vector2.ONE*speed*dt
    var step := travel-last_distance
    last_distance = travel
    if not step.is_zero_approx():
        for i in view.treads.size():
            var belt: StandardMaterial3D = view.treads[i]
            belt.uv1_offset.y = fposmod(belt.uv1_offset.y+step[i]*view.tread_rate,1.)
    if hatch:
        hatch.rotation.x = move_toward(hatch.rotation.x,1.41 if state.cover_open else 0.,dt*2.1)
    elapsed += dt
    if elapsed>.085 and field and field.has_method("terrain_height_at"):
        var camera := view.get_viewport().get_camera_3d() as Camera3D
        var detailed: bool = replacement!=null and (not camera or camera.global_position.distance_squared_to(u.global_position)<3600.)
        var changed := detailed!=near
        if changed:
            near = detailed
            settle = 0.
            view.hull.mesh = replacement if near else original
            for wheel in wheels:
                wheel.visible = near
        if changed or elapsed>=1. or absf(speed)>.01 or absf(delta)>.0001 or loss!=state.wheel:
            terrain(field,u.position,view.global_basis,state)
            elapsed = 0.
    var pitch := clampf((speed-last_speed)/maxf(.001,dt)*.002,-.023,.023)
    last_speed = speed
    var lean := clampf(-delta*speed*.19,-.036,.036)
    if state.spring:
        lean += .032
    model.rotation.x = lerpf(model.rotation.x,slope.x+pitch,rate)
    model.rotation.z = lerpf(model.rotation.z,slope.y+lean,rate)
    model.position.y = lerpf(model.position.y,-.074-(.024 if state.spring else 0.),rate)
    if near and u.kit.immobilized() and field and field.get("effects"):
        smoke_timer -= dt
        if smoke_timer<=0.:
            var exhaust := view.global_position+view.global_basis*Vector3(.78,1.36,2.1) as Vector3
            field.effects.emit_piece(field.effects.plume,exhaust,Color(.14,.13,.12,.42),1.36,Vector3(.19,1.,.12),2.1)
            smoke_timer = .36
    if not step.is_zero_approx() or loss!=state.wheel:
        settle = 0.
    if near and settle<.85:
        settle += dt
        var steers: bool = not state.tracked and absf(speed)>=.01
        var straight := Basis(Vector3.UP,0.)
        var strong := Basis(Vector3.UP,float(state.steering)) if steers else straight
        var mild := Basis(Vector3.UP,float(state.steering)*.64) if steers else straight
        for i in wheels.size():
            var wheel: MeshInstance3D = wheels[i]
            var c: Vector3 = centers[i]
            var flat: bool = state.wheel==i
            var side := 0 if c.x<0 else 1
            var roll := 0. if flat else -float(travel[side])/float(radii[i])
            var steer_basis := straight if c.z>0 else (mild if c.z> -1. else strong)
            wheel.basis = steer_basis*Basis(Vector3.RIGHT,roll)
            if flat:
                wheel.basis = Basis(Vector3.FORWARD,.115)*wheel.basis
            wheel.position.y = lerpf(wheel.position.y,c.y+supports[i]-(.014 if flat else 0.),rate)
        loss = state.wheel
    if state.active and state.tracked and view.turret and view.gun:
        view.turret.rotation.y = angle_difference(last_heading,state.yaw)
        view.gun.global_basis = Basis(Vector3.UP,state.yaw)*Basis(Vector3.RIGHT,state.pitch)
    elif not state.active and view.finish:
        view.track_target(dt)
