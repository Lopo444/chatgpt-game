extends CharacterBody3D
class_name TacticalUnit

signal damaged_visual(at: Vector3, infantry: bool, fatal: bool, seated_inside: bool)
signal unit_destroyed(unit: TacticalUnit)

var identity := ""
var medical := preload("res://src/tactical/triage.gd").condition()
var prior_losses := 0
var exited := false
var abandoned := false
var autonomy := 0
var intent := Vector3.INF
var task := "Direct"
var reactive := true
var shelter := -1
var doorway := 0
var seated := false
const Kit = preload("res://src/tactical/loadout.gd")
const Traffic = preload("res://src/tactical/squad_traffic.gd")
var traffic_axis := Vector3.ZERO
var traffic_lane := 0.
var traffic_hold := 0.
var traffic_probe_cooldown := 0.
var kit
var profile := false
var scans_us := 0
var los_us := 0
var movement_us := 0
var collision_us := 0
var shots_fired := 0
var vicinity
var aim_point := Vector3.INF
var carrier := 0
var cargo := 0

func deployed() -> bool:
    return alive and carrier==0 and not exited and not abandoned and medical.state not in ["down","stable","evacuated"]
var primary: Dictionary
var penetration := 0.0
var possessed := false
var sprinting := false
var direct_run_weight := 0.

func direct_leg_pace(dt: float) -> float:
    if not possessed or kit.posture!=0:
        direct_run_weight=0.
        return 1.
    if kit.fire.aiming or kit.walking:
        direct_run_weight=0.
        return .56 if kit.fire.aiming else .72
    var target := 1. if sprinting else 0.
    direct_run_weight=move_toward(direct_run_weight,target,maxf(0.,dt)*(5.8 if sprinting else 8.6))
    return lerpf(.72,.88,direct_run_weight)
var trigger := false
var pending_motion := 0.0
var retry_motion := 0.0
var auto_route: Dictionary = {}
var movement_serial := 0
var crossing_admission: RefCounted = null
var scan_wait := 0.0
var tracked: TacticalUnit
var team: int = 0
var kind: String = "infantry"
var hp: float
var max_hp: float
var speed: float
var weapon_range: float
var weapon_damage: float
var cooldown: float
var base_accuracy: float
var cooldown_left: float = 0.0
var suppression: float = 0.0
var selected: bool = false
var stance: int = 2 # 0 hold, 1 return fire, 2 fire at will
var retaliate_time: float = 0.0
var target: TacticalUnit
var path: Array[Vector3] = []
var path_index: int = 0
var stuck_seconds: float = 0.0
var last_position: Vector3 = Vector3.ZERO
var replan_cooldown: float = 0.0
var yield_seconds: float = 0.0
var arrival_tolerance: float = 1.7
var tactical_id: int = 0
var formation_compressed: bool = false
var assigned_lane: int = 0
var move_goal: Vector3
var attack_move: bool = false
var alive: bool = true
static var selection_meshes := {}
static var selection_paint: StandardMaterial3D
var indicator: MeshInstance3D
const FieldVisual = preload("res://src/tactical/field_visual.gd")
var presentation: FieldVisual
var body_mesh: MeshInstance3D
var rng := RandomNumberGenerator.new()

func setup(side: int, unit_kind: String, seed_value: int, identifier: int, definition: Dictionary) -> void:
    motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
    team = side
    kind = unit_kind
    tactical_id = identifier
    rng.seed = seed_value
    kit = Kit.new(definition.id)
    if definition.id=="main_battle_tank" and (identifier>>1)%2==1:
        kit.configure_package("guard")
    if definition.id=="rifle_squad" and (identifier>>1)%4==1:
        kit.configure_package("observer")
    cargo = int(kit.spec.get("cargo",0))
    kit.facing = PI if side==1 else 0.0
    if kit.vehicle:
        kit.vehicle.yaw = kit.facing
    primary = definition.weapon
    penetration = primary.penetration
    max_hp = definition.max_health
    speed = definition.movement_speed
    weapon_range = definition.weapon.range
    weapon_damage = definition.weapon.damage
    cooldown = definition.weapon.cooldown
    base_accuracy = definition.weapon.base_accuracy
    apply_weapon()
    hp = max_hp
    move_goal = global_position
    last_position = global_position
    collision_layer = 2 if side == 0 else 4
    collision_mask = 1 | 2 | 4 # terrain plus friendly/enemy unit bodies
    var shape := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()
    capsule.radius = 0.55 if kind == "infantry" else 1.4
    capsule.height = 2.2 if kind == "infantry" else 2.8
    shape.shape = capsule
    shape.position.y = 1.2 if kind == "infantry" else 1.5
    add_child(shape)
    if definition.visual != null:
        presentation = preload("res://src/tactical/field_visual.gd").new()
        add_child(presentation)
        var chosen: PackedScene = definition.visual
        if team == 1 and not definition.get("variants",[]).is_empty():
            chosen = definition.variants[0]
        presentation.configure(chosen, team)

    else:
        body_mesh = MeshInstance3D.new()
        if kind == "infantry":
            var m := CapsuleMesh.new()
            m.radius = 0.55
            m.height = 2.2
            body_mesh.mesh = m
            body_mesh.position.y = 1.2
        else:
            var m := BoxMesh.new()
            m.size = Vector3(2.8, 2.0, 4.3)
            body_mesh.mesh = m
            body_mesh.position.y = 1.5
        var material := StandardMaterial3D.new()
        material.albedo_color = Color(0.22, 0.58, 0.93) if side == 0 else Color(0.9, 0.25, 0.21)
        body_mesh.material_override = material
        add_child(body_mesh)
    indicator = MeshInstance3D.new()
    if not selection_meshes.has(kind):
        selection_meshes[kind] = selection_brackets(kind=="infantry")
    indicator.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    indicator.mesh = selection_meshes[kind]
    indicator.position.y = 0.08
    if not selection_paint:
        selection_paint = StandardMaterial3D.new()
        selection_paint.albedo_color = Color(.91,.95,.75,.95)
        selection_paint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        selection_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
        selection_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    indicator.material_override = selection_paint
    indicator.visible = false
    add_child(indicator)

static func selection_brackets(infantry: bool) -> ArrayMesh:
    var radius := 1.13 if infantry else 2.48
    var arm := .56 if infantry else 1.03
    var width := .14 if infantry else .20
    var surface := SurfaceTool.new()
    surface.begin(Mesh.PRIMITIVE_TRIANGLES)
    for x in [-1.,1.]:
        for z in [-1.,1.]:
            var corner := Vector3(x*radius,0.,z*radius)
            bracket_bar(surface,corner,Vector3(-x*arm,0.,0.),Vector3(0.,0.,-z*width))
            bracket_bar(surface,corner,Vector3(0.,0.,-z*arm),Vector3(-x*width,0.,0.))
    return surface.commit()

static func bracket_bar(surface: SurfaceTool, corner: Vector3, along: Vector3, across: Vector3) -> void:
    for point in [corner,corner+along,corner+across,corner+along,corner+along+across,corner+across]:
        surface.add_vertex(point)

func apply_weapon() -> void:
    if presentation and presentation.motion:
        presentation.motion.equip(kit)
    var w: Dictionary = kit.rule() if kit.rule().has("damage") else primary
    weapon_range = w.range
    cooldown = w.cooldown*(kit.package.get("cycle",1.0) if kit.slot==0 else 1.0)
    base_accuracy = w.base_accuracy
    penetration = w.penetration
    weapon_damage = w.damage

func set_posture(value: int) -> void:
    if kind!="infantry":
        return
    kit.posture = clampi(value,0,2)
    var model: Node3D = presentation if presentation else body_mesh
    if model:
        model.scale.y = 1.0 if presentation and presentation.motion else [1.0,0.72,0.38][kit.posture]
        if not presentation:
            model.position.y = 1.2*model.scale.y

func show_casualty() -> void:
    set_posture(2)
    if presentation and presentation.motion:
        presentation.motion.posture = 2
        presentation.motion.hold = 0.
        presentation.motion.start("flat",1.,0.)
        presentation.player.advance(0.)

func select(value: bool) -> void:
    selected = value
    indicator.visible = value

func order_move(points: Array[Vector3], is_attack_move: bool = false) -> void:
    movement_serial += 1
    clear_traffic()
    auto_route.clear()
    pending_motion = 0.0
    retry_motion = 0.0
    path = points
    path_index = 0
    attack_move = is_attack_move
    target = null
    stuck_seconds = 0.0
    replan_cooldown = 0.0
    yield_seconds = 0.0
    if not points.is_empty():
        move_goal = points[points.size() - 1]

func clear_traffic() -> void:
    traffic_hold=0.
    traffic_probe_cooldown=0.
    if has_meta(&"squad_traffic_waiting"):
        remove_meta(&"squad_traffic_waiting")

func order_attack(enemy: TacticalUnit) -> void:
    movement_serial += 1
    clear_traffic()
    auto_route.clear()
    pending_motion = 0.0
    retry_motion = 0.0
    target = enemy
    path.clear()
    path_index = 0

func take_hit(amount: float, incoming := Vector3.ZERO, show_effect := true, leave_body := true) -> void:
    if not alive:
        return
    if kind=="vehicle" and amount>=max_hp*Kit.data.components.threshold and incoming.length_squared()>0:
        var front := Vector3.FORWARD.rotated(Vector3.UP,kit.facing)
        var aspect := front.dot(incoming.normalized())
        var side := front.cross(incoming).y
        var repeat: bool = kit.drive_fault
        kit.damage_component(aspect)
        if kit.vehicle.tracked:
            if amount>=max_hp*kit.vehicle.spec.spring_hit and absf(aspect)<.55:
                kit.vehicle.spring = true
            if amount>=max_hp*kit.vehicle.spec.casualty and hp>amount:
                var seat := 2 if kit.vehicle.cover_open else (0 if aspect< -.45 else (1 if side>0. else 3))
                var person: int = kit.vehicle.casualty(seat)
                if person>0:
                    var passenger = get_parent().units[person-1]
                    passenger.carrier = 0
                    passenger.take_hit(passenger.hp,Vector3.ZERO,false,false)
        elif repeat and aspect<=.45:
            if kit.vehicle.wheel>=0:
                kit.vehicle.spring = true
            else:
                kit.vehicle.wheel = (0 if side>0 else 4)+(0 if aspect>=0 else 3)
        if kit.immobilized():
            velocity = Vector3.ZERO
    var previous := hp
    hp = maxf(0.0, hp - amount)
    if show_effect and hp < previous and is_inside_tree():
        if hp>0 and presentation and presentation.motion:
            presentation.motion.hit()
        var point := global_position
        if kind=="vehicle":
            incoming.y = 0
            point += incoming.normalized()*1.45 + Vector3.UP*1.12
        damaged_visual.emit(point, kind=="infantry", hp<=0.0, seated)
    suppression = minf(1.0, suppression + amount / (400.0 if kind == "vehicle" else 120.0))
    retaliate_time = 8.0
    if hp <= 0.0:
        alive = false
        medical.state = "dead"
        visible = false
        velocity = Vector3.ZERO
        if leave_body and kind=="infantry" and is_inside_tree() and get_parent().get("remains"):
            get_parent().remains.retain(get_parent(),self,incoming.normalized())
        collision_layer = 0
        collision_mask = 0
        get_parent().call("release_route_reservation", tactical_id)
        unit_destroyed.emit(self)

func tick(dt: float, enemies: Array, navigation: AStarGrid2D, obstacles: Array, bounds: float, battle: Node3D, neighborhood = null) -> void:
    if not alive:
        return
    var carry := pending_motion
    pending_motion = 0.0
    if has_meta(&"squad_traffic_waiting"):
        remove_meta(&"squad_traffic_waiting")
    vicinity = neighborhood
    var before: float = kit.remaining
    kit.advance(dt)
    if before>0 and kit.fire and battle.get("effects"):
        var seat: float = kit.rule().reload*.28
        if before>seat and kit.remaining<=seat:
            battle.effects.sound("seat",position+Vector3.UP)
    cooldown_left = maxf(0.0, cooldown_left - dt)
    replan_cooldown = maxf(0.0, replan_cooldown - dt)
    yield_seconds = maxf(0.0, yield_seconds - dt)
    retaliate_time = maxf(0.0, retaliate_time - dt)
    suppression = maxf(0.0, suppression - dt * 0.11)
    if target != null and (not target.deployed() or not battle.intel.observed(team,target)):
        target = null
    if tracked and not battle.intel.observed(team,tracked):
        tracked = null
    scan_wait -= dt
    var nearest: TacticalUnit = null
    if not possessed and (stance == 2 or (stance == 1 and retaliate_time > 0.0)):
        if scan_wait<=0:
            var scan_start := Time.get_ticks_usec() if profile else 0
            scan_wait = 0.16 + (tactical_id%5)*0.025
            tracked = null
            var best := INF
            var origin := position
            var range_sq := weapon_range*weapon_range
            for enemy: TacticalUnit in (neighborhood.candidates(origin,weapon_range,neighborhood.threats) if neighborhood else enemies):
                if enemy.team==team or not enemy.deployed():
                    continue
                var distance := origin.distance_squared_to(enemy.position)
                if distance>range_sq or not battle.intel.detect(battle,self,enemy,obstacles):
                    continue
                var cost := sqrt(distance)
                if enemy.kind=="vehicle":
                    cost *= 0.55 if penetration>=enemy.kit.spec.armor else 2.0
                if (cost<best or (cost==best and enemy.tactical_id<tracked.tactical_id)) :
                    tracked = enemy
                    best = cost
            if profile:
                scans_us += Time.get_ticks_usec()-scan_start
        if tracked and tracked.deployed() and global_position.distance_to(tracked.position)<=weapon_range and battle.intel.optical(battle,self,tracked):
            nearest = tracked
    if possessed and kit.fire:
        if not trigger:
            kit.fire.latched = false
        elif kit.remaining>0 or (cooldown_left>0 and kit.fire.burst==0):
            kit.fire.latched = true
    var firing: bool = trigger or (possessed and kit.fire and kit.fire.burst>0)
    if possessed and not firing:
        target = null
        nearest = null
    if kind=="vehicle" and kit.vehicle.tracked:
        var contact := target if target else nearest
        var point: Vector3 = contact.position+Vector3.UP*1.5 if contact else (aim_point if possessed else Vector3.INF)
        kit.vehicle.aim(kit,position,point,dt)
    if target == null and nearest != null and not possessed and not kit.jammed():
        if kit.rounds()[0]>0 or kit.remaining>0:
            if cooldown_left<=0 and kit.remaining<=0 and _clear_line(nearest, obstacles) and not battle.intel.obscure(position,nearest.position):
                _fire(nearest, battle)
            if attack_move and (not kit.fire or kit.fire.mode(kit)!="safe"):
                velocity = Vector3.ZERO
                return
    if target != null and target.deployed():
        var dist := global_position.distance_to(target.global_position)
        if dist <= weapon_range and battle.intel.optical(battle,self,target) and _clear_line(target, obstacles) and not battle.intel.obscure(position,target.position):
            _fire(target, battle)
            if not possessed or kind!="vehicle":
                velocity = Vector3.ZERO
                return
        elif possessed and kit.fire:
            # A screen-space candidate behind cover must not swallow the trigger.
            target = null
        if not possessed and not path.is_empty():
            move_goal = target.global_position
    if possessed and firing and target==null and aim_point.is_finite():
        fire_at_point(aim_point,battle,obstacles)
    if retry_motion>0 and not possessed:
        retry_motion -= dt
        stuck_seconds += dt
        velocity = Vector3.ZERO
        return
    if seated or (kind=="vehicle" and (kit.immobilized() or not kit.vehicle.available(0))):
        velocity = Vector3.ZERO
        return
    if crossing_admission and crossing_admission.should_wait(self):
        velocity = Vector3.ZERO
        return
    # In large fields integrate ongoing infantry locomotion on alternating
    # fixed steps. Input, first motion, attacks, facing and clocks stay live.
    var frame_dt := dt
    if enemies.size()>=128 and kind=="infantry" and not possessed and dt<=0.02 and neighborhood:
        if carry==0 and velocity.length_squared()>0.01 and (battle.field_step+(tactical_id>>1))%2==0:
            pending_motion = dt
            return
        dt += carry
    var at := global_position
    var goal := move_goal
    if path_index < path.size():
        goal = path[path_index]
        if Vector2(at.x-goal.x,at.z-goal.z).length() < 2.3:
            path_index += 1
            goal = path[path_index] if path_index < path.size() else move_goal
    var direction := goal-at
    direction.y = 0.0
    var remaining_distance := direction.length()
    var live_profile = battle.live_cottage if possessed else null
    var cottage_floor: bool = live_profile!=null and live_profile.mobility(self)
    if remaining_distance < arrival_tolerance:
        if possessed and not sprinting:
            direct_run_weight=0.
        stuck_seconds = 0.0
        last_position = at
        velocity = Vector3.ZERO
        return
    var move_start := Time.get_ticks_usec() if profile else 0
    direction = direction.normalized()
    var local_ground_move := bounds<1000 and kind=="infantry" and team==0 and not possessed \
        and target==null and shelter<0 and task=="Advance" and auto_route.is_empty() \
        and intent.is_finite() and intent.is_equal_approx(move_goal)
    var close: bool = vicinity==null or frame_dt>0.02 or vicinity.bridges.has(vicinity.key(position))
    for item in (vicinity.local_obstacles(position) if vicinity else obstacles):
        close = true
        if cottage_floor and item.get("node")==live_profile.stock:
            continue
        if item.get("destroyed", false):
            continue
        var offset: Vector3 = at-item["position"]
        offset.y = 0.0
        var limit: float = float(item["radius"])+(1.7 if kind=="vehicle" else 0.8)
        var distance := offset.length()
        if not (distance>0.1 and distance<limit+3.):
            continue
        if item.has("pieces") and not preload("res://src/tactical/structure_damage.gd").occupies(item,position+direction*1.6,.65):
            continue
        if bounds<1000:
            # Keep ordinary infantry Move orders on their traversable line
            # beside small scenery. Native sweeps still own real contact.
            if local_ground_move and not item.has("pieces") and float(item.radius)<=2.5:
                var step := clampf(-offset.dot(direction.normalized()),0.,minf(remaining_distance,limit+3.))
                if (offset+direction.normalized()*step).length_squared()>=limit*limit:
                    continue
            direction += offset.normalized()*1.4
        elif direction.dot(offset)<0:
            var outward := offset.normalized()
            var tangent := outward.cross(Vector3.UP)
            if tangent.dot(direction)<0:
                tangent = -tangent
            var weight := clampf((limit+3.-distance)/3.,0.,1.)
            direction += (outward+tangent)*weight
    # Friendly local courtesy is based on physical direction and gap, never
    # on another unit's unrelated waypoint count.
    # Collision remains enabled for both teams. No permanent collision-mask changes.
    var neighbor_pressure := 0
    var gap_limit := 4.2 if kind=="vehicle" else (3.2 if bounds>=1000 else 2.5)
    var here := position
    var traffic_active := kind=="infantry" and not possessed and path_index<path.size() and target==null
    var route_heading := Traffic.heading(self,here) if traffic_active else Vector3.ZERO
    var opposing := false
    var closest_opposing := INF
    var passing_midline := here
    var following := false
    var following_stop := false
    if not traffic_active:
        clear_traffic()
    else:
        traffic_hold=maxf(0.,traffic_hold-dt)
        traffic_probe_cooldown=maxf(0.,traffic_probe_cooldown-dt)
    var gap_sq := gap_limit*gap_limit
    var body_radius := 1.4 if kind=="vehicle" else 0.55
    for other: TacticalUnit in (neighborhood.candidates(here,gap_limit,neighborhood.nearby) if neighborhood else enemies):
        if other==self:
            continue
        var gap := here.distance_squared_to(other.position)
        # Both possible swept-contact radii are below gap_limit. Reject
        # distant occupants of the coarse bucket before reading their state.
        if gap>gap_sq or not other.deployed():
            continue
        var reach := body_radius+(1.4 if other.kind=="vehicle" else 0.55)+0.51
        if gap<=reach*reach:
            close = true
        if other.team==team and gap<gap_sq:
            neighbor_pressure += 1
            # An occupied waypoint can be valid on the terrain grid. Steer
            # around a stopped ally instead of replanning into the same cell.
            var settled: bool = local_ground_move and other.path_index>=other.path.size() and not other.possessed and not other.seated
            if (bounds>=1000 or settled) and not possessed and other.velocity.length_squared()<.1:
                var ahead := other.position-here
                ahead.y = 0.
                var lateral := direction.normalized().cross(Vector3.UP)
                var across := lateral.dot(ahead)
                if direction.dot(ahead)>0. and absf(across)<reach:
                    direction += lateral*(-1.6 if across>.001 else 1.6)
            if traffic_active and other.kind=="infantry" and not other.possessed and not other.seated:
                var along := Traffic.flat(other.position-here)
                var forward_gap := route_heading.dot(along)
                if forward_gap>.15:
                    var side_gap := absf(route_heading.cross(along).y)
                    if side_gap<1.05:
                        var other_heading := Traffic.heading(other,other.position)
                        var similarity := route_heading.dot(other_heading)
                        if similarity<-.55 and gap<closest_opposing:
                            opposing=true
                            closest_opposing=gap
                            passing_midline=(here+other.position)*.5
                        following = following or (similarity>.65 and forward_gap<1.68 and side_gap<.74)
                        following_stop = following_stop or (similarity>.65 and forward_gap<1.40 and side_gap<.64)
            elif kind=="vehicle" and not possessed and other.path_index > path_index and yield_seconds <= 0.0:
                yield_seconds = 0.18
    if traffic_active and opposing and traffic_hold<=0. and traffic_probe_cooldown<=0.:
        traffic_probe_cooldown=.14+.025*float(tactical_id%4)
        var right := Vector3(-route_heading.z,0.,route_heading.x)
        if not right.is_zero_approx():
            var lane := passing_midline.dot(right)+Traffic.PASS_WIDTH
            # Sample both real sides at body height before assuming there is
            # passing room. Standard collision still owns the swept motion.
            var waist := global_position+Vector3.UP*1.2
            var world_space := get_world_3d().direct_space_state
            var a := world_space.intersect_ray(PhysicsRayQueryParameters3D.create(waist,waist+right*2.25,1))
            var b := world_space.intersect_ray(PhysicsRayQueryParameters3D.create(waist,waist-right*2.25,1))
            if not a.is_empty() and not b.is_empty():
                var low: float = (b.position as Vector3).dot(right)
                var high: float = (a.position as Vector3).dot(right)
                if high-low>=2.29:
                    lane=clampf((low+high)*.5+Traffic.PASS_WIDTH,low+.59,high-.59)
                else:
                    # Truly single-file geometry cannot support reciprocal
                    # lane offsets. Leave routes and physical collision intact.
                    lane=INF
            if is_finite(lane):
                traffic_axis=right
                traffic_lane=lane
                traffic_hold=Traffic.HOLD_TIME
    elif opposing and traffic_hold>0.:
        traffic_hold=Traffic.HOLD_TIME
    if traffic_active and traffic_hold>0.:
        var lane_error := clampf(traffic_lane-here.dot(traffic_axis),-.48,1.15)
        var advance := Vector3(-traffic_axis.z,0.,traffic_axis.x)
        if advance.dot(route_heading)<0.:
            advance=-advance
        var guided := advance+traffic_axis*lane_error*2.35
        direction=direction.normalized().lerp(guided.normalized(),.91)
    if following and not opposing and traffic_hold<=0.:
        yield_seconds=maxf(yield_seconds,.16)
        if following_stop:
            set_meta(&"squad_traffic_waiting",true)
            last_position=at
            velocity=Vector3.ZERO
            stuck_seconds=maxf(0.,stuck_seconds-dt)
            return
    var slowdown := 0.35 if yield_seconds > 0.0 else 1.0
    if neighbor_pressure >= 3:
        slowdown = minf(slowdown, 0.55)
    var terrain_speed: float = battle.terrain_movement_multiplier(at,kind)
    var pace: float = [1.0,0.64,0.31][kit.posture]
    var turning := 0.
    if kind=="vehicle":
        var desired := atan2(-direction.x,-direction.z)
        var ahead := position+direction.normalized()*2.
        var ground_before: float = battle.terrain_height_at(position)
        var grade: float = (battle.terrain_height_at(ahead)-ground_before)*.5
        var old: float = kit.facing
        var limit: float = speed*slowdown*terrain_speed*(1.-suppression*.35)*kit.package.get("pace",1.)
        if kit.drive_fault:
            limit *= Kit.data.components.mobility
        if velocity.is_zero_approx():
            kit.vehicle.speed = 0.
        var actual: float = kit.vehicle.drive(kit,desired,limit,maxf(.04,remaining_distance-arrival_tolerance),grade,dt)
        turning = angle_difference(old,kit.facing)
        direction = Vector3.FORWARD.rotated(Vector3.UP,kit.facing)
        velocity = direction*actual
        var probe := position+velocity*dt
        if absf(turning)>.0001 and absf(actual)>.001:
            var course := position+direction*signf(actual)*2.
            grade = (battle.terrain_height_at(course)-ground_before)*.5
        var cut := false
        if battle.damage.craters and battle.terrain_services.relief.samples.has(battle.terrain_services.relief.cell(probe)):
            var slope: float = battle.terrain_services.relief.grade(probe,direction,kit.vehicle.spec.half_gauge)
            cut = slope>kit.vehicle.spec.grade*(1.25 if kit.vehicle.tracked else 1.)
        if cut or absf(grade)>kit.vehicle.spec.grade or battle.terrain_services.blocks_movement(probe):
            velocity = Vector3.ZERO
            kit.vehicle.speed = 0.
            stuck_seconds += dt
    else:
        if possessed:
            pace *= direct_leg_pace(dt)
        if medical.zone=="leg":
            pace *= .62
        if kit.walking:
            pace *= 0.6
        velocity = direction.normalized()*speed*pace*slowdown*terrain_speed*(1.-suppression*.35)
    var collision_start := Time.get_ticks_usec() if profile else 0
    # Swept bounds are clear only on the canonical indexed field. Resolve all
    # potential contacts (including opponents and buildings) with Godot.
    var stride := velocity.length_squared()*dt*dt
    var sweep := cottage_floor or close or stride>0.25
    if kind=="vehicle" and sweep:
        # Use the simulation step even during replay or a multi-step frame.
        var hit := move_and_collide(velocity*dt)
        if hit:
            var slide := hit.get_remainder().slide(hit.get_normal())
            if slide.length_squared()>.000001:
                move_and_collide(slide)
            if not possessed and stride>.00001 and position.distance_squared_to(here)<stride*.09:
                retry_motion = .09+.015*(tactical_id%5)
    elif cottage_floor:
        # Native heightfield and dedicated fixture both support the ordinary capsule.
        velocity.y = -1.5
        move_and_slide()
    elif sweep:
        # Godot integrates velocity over one physics delta. Sweep the entire
        # accumulated displacement, then restore velocity in units per second.
        var step_scale := dt/maxf(frame_dt,0.000001)
        velocity *= step_scale
        # Terrain follows the foot sample below. A floating capsule sliding
        # horizontally would snag its lower hemisphere on an uphill lip.
        var surface = battle.terrain_services.relief
        var climbing: bool = not surface.samples.is_empty() and surface.samples.has(surface.cell(position))
        if climbing:
            add_collision_exception_with(surface.body_node)
        move_and_slide()
        if climbing:
            remove_collision_exception_with(surface.body_node)
        velocity /= step_scale
        if not possessed and stride>0.00001 and position.distance_squared_to(here)<stride*0.09:
            # Yield a short staggered interval on a blocked slide. Combat, timers
            # and path recovery still run. Direct input and orders bypass this.
            retry_motion = 0.09+0.015*(tactical_id%5)
    if profile:
        collision_us += Time.get_ticks_usec()-collision_start

    var next := position
    var world: Vector3
    if sweep:
        world = global_position
    else:
        # The clear lane needs no intermediate native transform update.
        # Sample the unsnapped destination exactly as the old two writes did.
        next += velocity*dt
        var parent := get_parent_node_3d()
        world = parent.to_global(next) if parent and not top_level else next
    var terrain_y: float = battle.terrain_height_at(world)

    # CharacterBody3D origin represents the unit's feet.
    # Keep the unit slightly above the generated heightfield.
    var ground_clearance := 0.08
    if not cottage_floor:
        next.y = terrain_y+ground_clearance
    next.x = clampf(next.x,2.0-bounds,bounds-2.0)
    next.z = clampf(next.z,2.0-bounds,bounds-2.0)
    position = next
    if kind=="vehicle":
        var travel := clampf((next-here).dot(direction),minf(0.,kit.vehicle.speed*dt),maxf(0.,kit.vehicle.speed*dt))
        kit.vehicle.roll(travel,turning)
        kit.vehicle.speed = travel/maxf(.0001,dt)
        velocity = direction*kit.vehicle.speed
        kit.vehicle.active = true

    if profile:
        movement_us += Time.get_ticks_usec()-move_start
    var arrived := global_position
    var moved_distance := arrived.distance_to(last_position)
    var has_active_destination := arrived.distance_to(goal)>3.0

    if has_active_destination and (retry_motion>0 or (stride>0.00001 and moved_distance*moved_distance<stride*0.16)):
        stuck_seconds += dt
    else:
        stuck_seconds = maxf(
            0.0,
            stuck_seconds - dt * 1.5
        )

    last_position = arrived

    if (
        stuck_seconds > 2.0
        and auto_route.is_empty()
        and replan_cooldown <= 0.0
        and target == null
    ):
        replan_cooldown = 2.5
        stuck_seconds = 0.0

        # Explicit ground orders retain the assigned formation endpoint,
        # including after an unchanged RTS handoff or save/load.
        var exact := not possessed and team==0 and shelter<0 and task=="Advance" \
            and intent.is_finite() and intent.is_equal_approx(move_goal)
        var route_result: Variant = battle.call(
            "replan_ground_order" if exact else "replan_unit_route",
            arrived,
            move_goal,
            kind,
            tactical_id,
            assigned_lane
        )

        if (
            route_result is Array
            and not route_result.is_empty()
        ):
            path.clear()

            for waypoint in route_result:
                if waypoint is Vector3:
                    path.append(waypoint)

            path_index = 0

func _clear_line(enemy: TacticalUnit, obstacles: Array) -> bool:
    if not profile:
        return _visible_to(enemy,obstacles)
    var start := Time.get_ticks_usec()
    var result := _visible_to(enemy,obstacles)
    los_us += Time.get_ticks_usec()-start
    return result

func _visible_to(enemy: TacticalUnit, obstacles: Array) -> bool:
    var start := global_position
    var end := enemy.global_position
    var segment := end - start
    for item in (vicinity.between(start,end) if vicinity else obstacles):
        if item.get("destroyed", false):
            continue
        if item.has("garrison") and ((seated and item.garrison.occupants.has(tactical_id-1)) or (enemy.seated and item.garrison.occupants.has(enemy.tactical_id-1))):
            continue
        if item.has("pieces"):
            if is_finite(preload("res://src/tactical/structure_damage.gd").segment(item,start+Vector3.UP*kit.eye_height(),end+Vector3.UP*enemy.kit.eye_height())):
                return false
            continue
        if item.get("low",false) and minf(kit.eye_height(),enemy.kit.eye_height())>.72:
            continue
        var center: Vector3 = item["position"]
        var ratio := clampf((center - start).dot(segment) / maxf(segment.length_squared(), 0.01), 0.0, 1.0)
        if center.distance_to(start + segment * ratio) < float(item["radius"]):
            return false
    return true

# ACCURACY_COVER_FIRE_V2
func _fire(
    enemy: TacticalUnit,
    battle: Node3D
) -> void:
    if kind=="vehicle" and kit.vehicle.tracked and not kit.vehicle.ready:
        return
    if enemy==null or not enemy.deployed() or battle.ballistics.pending.size()>=battle.ballistics.LIMIT or not begin_shot():
        return

    #
    # Base weapon accuracy.
    #
    var accuracy: float = base_accuracy * [1.0,0.85,0.68][enemy.kit.posture]
    accuracy *= [1.0,1.05,1.1][kit.posture]

    #
    # Suppressed shooters are less accurate.
    #
    var suppression_multiplier: float = clampf(
        1.0 - suppression * 0.55,
        0.20,
        1.0
    )

    accuracy *= suppression_multiplier
    if medical.zone=="arm":
        accuracy *= .68
    if kit.sight_fault:
        accuracy *= Kit.data.components.aim

    #
    # Firing while moving is less accurate.
    #
    var movement_multiplier: float = 1.0

    if velocity.length() > 0.5:
        movement_multiplier = (
            0.75
            if kind == "infantry"
            else 0.68
        )

    accuracy *= movement_multiplier
    if kit.slot==0 and velocity.length_squared()<0.01:
        accuracy *= kit.package.get("steady",1.0)

    #
    # Accuracy decreases toward maximum weapon range.
    #
    var distance_to_target: float = global_position.distance_to(
        enemy.global_position
    )

    var range_ratio: float = clampf(
        distance_to_target / maxf(weapon_range, 0.01),
        0.0,
        1.0
    )

    var range_multiplier: float = lerpf(
        1.0,
        0.58,
        range_ratio
    )

    accuracy *= range_multiplier

    #
    # Directional cover lowers hit probability.
    # It does not reduce damage after a successful hit.
    #
    var cover_multiplier: float = 1.0

    if battle.has_method(
        "target_cover_accuracy_multiplier"
    ):
        cover_multiplier = float(
            battle.call(
                "target_cover_accuracy_multiplier",
                enemy.global_position,
                global_position
            )
        )

    if enemy.seated:
        cover_multiplier = minf(cover_multiplier,1.0-0.45*battle.obstacles[enemy.shelter].garrison.integrity/100.0)
    accuracy *= clampf(
        cover_multiplier,
        0.05,
        1.0
    )

    #
    # Keep a small minimum hit probability so combat cannot
    # become permanently stalled.
    #
    accuracy = clampf(
        accuracy,
        0.04,
        0.98
    )

    if kit.fire:
        accuracy *= clampf(1.-maxf(0.,kit.fire.impulse-.86)*.14,.72,1.)
    var height: float = 1.4 if enemy.kind=="vehicle" else enemy.kit.eye_height()*.72
    battle.ballistics.launch(battle,self,enemy.position+Vector3.UP*height,enemy,accuracy, battle.obstacles)

func impact_against(enemy: TacticalUnit) -> float:
    var impact := weapon_damage
    if enemy.kind=="vehicle":
        var incoming := (global_position-enemy.global_position).normalized()
        var front := Vector3.FORWARD.rotated(Vector3.UP,enemy.kit.facing)
        var aspect := front.dot(incoming)
        var zone := "front" if aspect>0.45 else ("rear" if aspect< -0.45 else "flank")
        var protection: float = enemy.kit.spec.armor*Kit.data.armor_factors[zone]
        impact *= clampf(penetration/protection,0.04,1.0)
    return impact

func begin_shot() -> bool:
    if kit.fire and not kit.fire.allowed(kit,possessed):
        return false
    if cooldown_left>0 or not kit.spend():
        return false
    shots_fired += 1
    cooldown_left = cooldown*(Kit.data.components.cycle if kit.sight_fault else 1.0)
    if kit.fire:
        cooldown_left = kit.fire.discharge(kit,possessed,velocity.length(),cooldown)
    return true

static func wall_contact(body: Node3D, start: Vector3, point: Vector3, fallback: Vector3) -> Vector3:
    for child in body.get_children():
        if child is CollisionShape3D and child.shape is BoxShape3D:
            var size: Vector3 = child.shape.size
            var hit = AABB(-size*.5,size).intersects_segment(child.to_local(start),child.to_local(point))
            if hit is Vector3:
                return child.to_global(hit)
    return fallback

func fire_at_point(point: Vector3, battle: Node3D, obstacles: Array) -> void:
    if kind=="vehicle" and kit.vehicle.tracked and not kit.vehicle.ready:
        return
    if battle.ballistics.pending.size()>=battle.ballistics.LIMIT or not begin_shot():
        return
    battle.ballistics.launch(battle,self,point,null,base_accuracy,obstacles)
