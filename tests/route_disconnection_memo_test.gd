extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const Memo := preload("res://src/tactical/route_disconnection_memo.gd")
var errors := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        errors+=1
        printerr(message)

func run() -> void:
    var field=FIELD.instantiate()
    field.map_seed=81214
    field.map_size="small"
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    var nav=field.navigation
    var grid: AStarGrid2D=nav.grids.infantry
    var target := Vector2i.ZERO
    for y in range(5,nav.grid_size-5):
        for x in range(5,nav.grid_size-5):
            var at := Vector2i(x,y)
            var open := true
            for dy in range(-4,5):
                for dx in range(-4,5):
                    open=open and not grid.is_point_solid(at+Vector2i(dx,dy))
            if open:
                target=at
                break
        if target!=Vector2i.ZERO:
            break
    check(target!=Vector2i.ZERO,"No clear patch on real generated map.")
    if target==Vector2i.ZERO:
        quit(1)
        return
    var start:=target+Vector2i(-3,-3)
    var start_pos: Vector3=nav.to_world(start)
    var target_pos: Vector3=nav.to_world(target)
    check(not nav.route(start_pos,target_pos,"infantry").is_empty(),"Open baseline has no path.")
    var enclosing: Array[Vector2i] = []
    for y in range(-1,2):
        for x in range(-1,2):
            if x!=0 or y!=0:
                var cell:=target+Vector2i(x,y)
                enclosing.append(cell)
                grid.set_point_solid(cell,true)
    # A prescribed isolated pocket controls the exact topology. Production
    # impact/blocker hooks already have their own revision test.
    nav.paths.infantry.clear()
    nav.revision+=1
    var initial: int=nav.native_path_queries
    var risk: Dictionary={target+Vector2i(-3,-2):1.4}
    for dx in range(-4,5):
        for dy in [-4,4]:
            var pos: Vector3=nav.to_world(target+Vector2i(dx,dy))
            check(nav.route(pos,target_pos,"infantry",0,1,risk).is_empty(),"Accepted an isolated goal.")
            check(nav.route(target_pos,pos,"infantry",0,1,{}).is_empty(),"Ignored bidirectional island proof.")
    var spent: int=nav.native_path_queries-initial
    check(spent==1,"An isolated objective caused repeated native A* queries.")
    var memo: Memo=nav.disconnection_memos.infantry
    check(memo.hits>=35 and memo.dfs_cells<=2*Memo.FLOOD_LIMIT,"Island proof is unbounded or was not used.")
    # Moving inside an already-proven component is not rejected.
    check(not memo.proves_disconnected(target,target),"Same cell rejected.")
    var reopened:=enclosing[0]
    for at in enclosing:
        grid.set_point_solid(at,false)
    nav.paths.infantry.clear()
    nav.revision+=1
    check(not nav.route(start_pos,target_pos,"infantry",0,1,risk).is_empty(),"Opening the grid did not invalidate the disconnection proof.")
    check(not grid.is_point_solid(reopened) and nav.native_path_queries==initial+spent+1,"Reopened branch did not use fresh A*.")
    print("NAV_PROOF native_Astar=",spent," requests=36 cached=",memo.hits," flood_cells=",memo.dfs_cells)
    field.free()
    print("Route disconnection proof failures=",errors)
    quit(int(errors!=0))
