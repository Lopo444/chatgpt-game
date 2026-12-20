extends SceneTree
const ORDERS := preload("res://src/tactical/field_orders.gd")

class StubUnit:
    extends RefCounted
    var position := Vector3.ZERO
    var tactical_id := 0
    var team := 1
    var autonomy := 2
    var kind := "infantry"
    var task := "Follow original route"
    var move_goal := Vector3.ZERO
    var intent := Vector3.INF
    var possessed := false
    var active := true
    var target = null
    var shelter := -1
    var suppression := 0.
    var path: Array[Vector3] = []
    var path_index := 0
    func deployed() -> bool:
        return active
    func order_move(points: Array[Vector3], _run: bool) -> void:
        path = points
        move_goal = points[-1]

class StubBattle:
    extends RefCounted
    var operation := {"retreat":[false,false]}
    var field_step := 0
    var calls: Array[int] = []
    func replan_unit_route(_a: Vector3,b: Vector3,_kind: String,id: int) -> Array[Vector3]:
        calls.append(id)
        return [b]

var failures := 0
func _initialize() -> void:
    run.call_deferred()

func require(ok: bool, why: String) -> void:
    if not ok:
        failures += 1
        printerr(why)

func job(unit: StubUnit, goal: Vector3) -> Dictionary:
    return {"unit":unit,"goal":goal,"path":unit.path,"index":unit.path_index,
        "autonomy":unit.autonomy,"step":0,"team":unit.team,"go":unit.move_goal,
        "task":unit.task,"intent":unit.intent}

func run() -> void:
    verify_burst_sizes()
    var field := StubBattle.new()
    var orders := ORDERS.new()
    var units: Array[StubUnit] = []
    for i in 16:
        var u := StubUnit.new()
        u.tactical_id = i+1
        units.append(u)
        orders.profile_queue.append(job(u,Vector3(float(i+1),0.,5.)))
    orders.drain_profile_routes(field)
    require(field.calls.is_empty(), "Normal live mode never services a prototype queue")
    orders.profile_route_slicing = true
    # A manual path replacement, possession, and loss while still queued
    # must not receive commands from stale asynchronous work.
    units[5].order_move([Vector3(33.,0.,44.)],true)
    units[6].possessed = true
    units[7].active = false
    orders.drain_profile_routes(field)
    require(field.calls==[1,2,3,4,5], "First frame processes oldest five candidates in order")
    field.field_step += 1
    orders.drain_profile_routes(field)
    require(field.calls==[1,2,3,4,5,9,10], "Second frame discards stale work without reordering valid requests")
    field.field_step += 1
    orders.drain_profile_routes(field)
    field.field_step += 1
    orders.drain_profile_routes(field)
    require(field.calls==[1,2,3,4,5,9,10,11,12,13,14,15,16],
        "All survivors finish in FIFO order across the budget boundary")
    require(units[5].move_goal==Vector3(33.,0.,44.) and units[6].path.is_empty()
        and units[7].path.is_empty(), "No overwrites of manual, possessed, or inactive units")
    require(orders.profile_queue.is_empty() and orders.profile_completed==13
        and orders.profile_discarded==3 and orders.profile_longest_wait==3,"Queue accounting stays finite")
    print("Autonomous route queue failures=",failures)
    quit(int(failures>0))

func verify_burst_sizes() -> void:
    for amount: int in [5,6,14,15]:
        var context := StubBattle.new()
        var trial := ORDERS.new()
        trial.profile_route_slicing = true
        var ids: Array[int] = []
        for i in amount:
            var unit := StubUnit.new()
            unit.tactical_id = i+1
            ids.append(unit.tactical_id)
            trial.profile_queue.append(job(unit,Vector3(15.,0.,float(i))))
        while not trial.profile_queue.is_empty() and context.field_step<4:
            var before := context.calls.size()
            trial.drain_profile_routes(context)
            require(context.calls.size()-before<=trial.PROFILE_ROUTE_BUDGET,
                "No processing burst exceeds five valid queued requests")
            context.field_step += 1
        require(context.calls==ids and trial.profile_longest_wait==floori(float(amount-1)/5.)
            and trial.profile_discarded==0, "Cap, order, and latency correct for %d queued jobs" % amount)
