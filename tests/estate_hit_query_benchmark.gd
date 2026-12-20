extends "res://tests/live_estate_native_controller_test.gd"

func check_estate_hits(field, trial, opened: bool) -> void:
    super.check_estate_hits(field,trial,opened)
    if not opened or trial._window_plan.is_empty():
        return
    var row: Dictionary = {}
    for item: Dictionary in field.obstacles:
        if item.get("node")==trial.stock:
            row = item
            break
    if row.is_empty():
        return
    var starts := PackedVector3Array()
    var ends := PackedVector3Array()
    var z: float = trial.profile_size().z*.5
    for i in 720:
        var x := (float(i%60)/59.-.5)*8.4
        var y := .48+float(floori(i/60.))*.215
        starts.append(trial.stock.to_global(Vector3(x,y,z+.55)))
        ends.append(trial.stock.to_global(Vector3(x,y,z-.55)))
    var authored: Dictionary = trial._window_plan
    var baseline: Array[float] = []
    var panel: Array[float] = []
    for selection: bool in [false,true,false,true,true,false,true,false]:
        trial._window_plan = authored if selection else {}
        var count := 0
        var start := Time.get_ticks_usec()
        for i in starts.size():
            count += int(trial.obstruction_for(row,starts[i],ends[i]).state==2)
        var elapsed := float(Time.get_ticks_usec()-start)/1000.
        if selection:
            panel.append(elapsed)
        else:
            baseline.append(elapsed)
        print("estate query microbench mode=",selection," elapsed_ms=",elapsed," count=",count)
    trial._window_plan = authored
    baseline.sort()
    panel.sort()
    print("Estate isolated hit-query benchmark, samples=",starts.size()," simpler_median_ms=",mean_middle(baseline),
        " calibrated_median_ms=",mean_middle(panel))

func mean_middle(values: Array[float]) -> float:
    return (values[1]+values[2])*.5
