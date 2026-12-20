extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ACTORS := 300
const WAVES := 40
var faults := 0

func _initialize() -> void:
    run.call_deferred()

func expect(ok: bool, label: String) -> void:
    if not ok:
        faults+=1
        printerr(label)

func run() -> void:
    var f=FIELD.instantiate()
    f.map_seed=81213
    f.map_biome="forest"
    f.map_size="large"
    f.strategic_region_metadata=""
    f.unit_limit=ACTORS
    root.add_child(f)
    f.set_process(false)
    f.set_physics_process(false)
    var nav=f.navigation
    var infantry: AStarGrid2D=nav.grids.infantry
    var index := [0,0]
    for team in [0,1]:
        var center: Vector3=f.blue_spawn if team==0 else f.red_spawn
        var at: Vector2i=nav.to_cell(center)
        for dz in range(2,25):
            if f.units.size()==ACTORS:
                break
            for dx in range(-15,16):
                var cell:=at+Vector2i(dx,dz if team==1 else -dz)
                if not infantry.region.has_point(cell) or infantry.is_point_solid(cell):
                    continue
                if index[team]>=(ACTORS-56)/2:
                    break
                f._spawn_unit(team,"infantry",nav.to_world(cell))
                index[team]+=1
    # Keep the benchmark fixed at 300 even if regular roster size changes.
    if f.units.size()<ACTORS:
        for y in nav.grid_size:
            if f.units.size()==ACTORS:
                break
            for x in nav.grid_size:
                var cell:=Vector2i(x,y)
                if not infantry.is_point_solid(cell):
                    f._spawn_unit(f.units.size()%2,"infantry",nav.to_world(cell))
                if f.units.size()==ACTORS:
                    break
    expect(f.units.size()==ACTORS,"Failed to construct the 300-actor stress case.")
    for actor: TacticalUnit in f.units:
        actor.autonomy=2
        actor.task="Deploy"
    var slices: int=f.tactics.slices_for(f.battlefield_half,f.units.size())
    expect(slices==5,"Production scheduler did not shift a 300-actor field to sliced decisions.")
    var t: Array[int] = []
    var astar: Array[int] = []
    var max_retry := 0
    for decision in WAVES:
        f.time_elapsed+=.1
        var nav_before: int=nav.native_path_queries
        var retry_before: int=f.tactics.recovery.retry_queries
        var start:=Time.get_ticks_usec()
        f.tactics.advance(f,slices)
        t.append(Time.get_ticks_usec()-start)
        astar.append(nav.native_path_queries-nav_before)
        max_retry=maxi(max_retry,f.tactics.recovery.retry_queries-retry_before)
    var total := 0
    var paths := 0
    for queries in astar:
        total+=queries
    for actor: TacticalUnit in f.units:
        if not actor.path.is_empty():
            paths+=1
    t.sort()
    expect(paths>=280,"Fresh request throttling starved units in the simulated four-second planning window.")
    expect(max_retry<=f.tactics.recovery.SEARCH_BUDGET,"Exceeded the retry budget in the 300-actor fixture.")
    expect(astar.max()<=f.tactics.recovery.FRESH_SEARCH_BUDGET and f.tactics.recovery.fresh_deferred>0,"Stress case did not exercise the fresh-route budget.")
    print("DEEP AI STRESS actors=",f.units.size()," planned=",paths," slices=",WAVES," native_astar_total=",total,
        " max_astar_per_slice=",astar.max()," deferred_fresh=",f.tactics.recovery.fresh_deferred," max_retries=",max_retry,
        " decision_p50_us=",t[WAVES/2]," decision_p95_us=",t[ceili(WAVES*.95)-1])
    f.free()
    print("Deep AI 300-actor stress failures=",faults)
    quit(int(faults!=0))
