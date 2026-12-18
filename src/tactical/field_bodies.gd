extends RefCounted
## Only detached visuals are owned here. The roster still owns every casualty.
var lifetime := 600.0
var limit := 150
var clock := 0.0
var bodies := []
var falling := []
var sinking := []

func retain(field, soldier, direction: Vector3, age := 0.) -> void:
    if soldier.alive or soldier.kind!="infantry" or soldier.seated or soldier.carrier or not soldier.presentation:
        return
    var view = soldier.presentation
    soldier.presentation = null
    if limit<=0 or age>=lifetime:
        view.queue_free()
        return
    while sinking and bodies.size()+sinking.size()>=limit:
        var old: Dictionary = sinking.pop_front()
        old.view.hide()
        old.view.queue_free()
    while bodies.size()>=limit:
        retire(false)
    view.reparent(field)
    view.show()
    var p: Vector3 = soldier.position
    p.y = field.terrain_height_at(p)+.025
    view.position = p
    var heading: float = view.rotation.y
    var side := Vector3.RIGHT.rotated(Vector3.UP,heading)
    var back := Vector3.BACK.rotated(Vector3.UP,heading)
    var pitch := clampf((field.terrain_height_at(p-back)-field.terrain_height_at(p+back))*.5,-.28,.28)
    var roll := clampf((field.terrain_height_at(p+side)-field.terrain_height_at(p-side))*.5,-.28,.28)
    view.rotation = Vector3(pitch,heading,roll)
    var duration: float = view.fall(direction,soldier.kit.posture)
    var item := {"id":soldier.tactical_id,"view":view,"born":clock-age,"duration":duration,
        "dir":direction,"yaw":heading,"ground":p.y}
    bodies.append(item)
    falling.append(item)
    if age>0:
        pose(item,age)

func pose(item: Dictionary, age: float) -> bool:
    var view = item.view
    if view.can_fall():
        view.player.seek(minf(age,item.duration),true)
    else:
        # Portable scene has no death clip. Lay the rigid model on its back.
        var blend := smoothstep(0.,item.duration,age)
        view.get_child(0).rotation.x = blend*PI*.5
        view.position.y = item.ground+.23*blend
    if age<item.duration:
        return false
    if view.player:
        view.player.pause()
        view.player.active = false
    view.process_mode = Node.PROCESS_MODE_DISABLED
    return true

func retire(soft: bool) -> void:
    var item: Dictionary = bodies.pop_front()
    falling.erase(item)
    if soft and sinking.size()<4:
        item.start = clock
        item.height = item.view.position.y
        sinking.append(item)
    else:
        item.view.hide()
        item.view.queue_free()

func advance(dt: float) -> void:
    clock += dt
    for i in range(falling.size()-1,-1,-1):
        var item: Dictionary = falling[i]
        if pose(item,clock-item.born):
            falling.remove_at(i)
    for i in range(sinking.size()-1,-1,-1):
        var item: Dictionary = sinking[i]
        var t: float = (clock-item.start)/.85
        item.view.position.y = item.height-smoothstep(0.,1.,t)*.85
        if t>=1.:
            item.view.queue_free()
            sinking.remove_at(i)
    while bodies.size()>maxi(0,limit):
        retire(false)
    if bodies and clock-bodies[0].born>=lifetime and sinking.size()<4:
        retire(true)

func snapshot() -> Array:
    var result := []
    for b in bodies:
        result.append([b.id,clock-b.born,b.dir.x,b.dir.z,b.yaw])
    return result

func restore(field, rows: Variant) -> void:
    if not rows is Array:
        return
    for row in rows:
        if not row is Array or row.size()!=5 or not row.all(func(v):return typeof(v) in [TYPE_INT,TYPE_FLOAT] and is_finite(v)):
            continue
        if row[0]<1 or row[0]>field.units.size() or row[0]!=floor(row[0]) or row[1]<0:
            continue
        var u = field.units[int(row[0])-1]
        if u.alive or not u.presentation or u.kind!="infantry":
            continue
        u.presentation.rotation.y = row[4]
        retain(field,u,Vector3(row[2],0,row[3]),float(row[1]))
