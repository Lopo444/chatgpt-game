extends RefCounted
class_name ProfilingScope

var label := ""
var started_usec := 0
var finished_usec := 0

func begin(scope_label: String) -> ProfilingScope:
    label = scope_label
    started_usec = Time.get_ticks_usec()
    finished_usec = 0
    return self

func finish() -> int:
    if finished_usec == 0:
        finished_usec = Time.get_ticks_usec()
    return finished_usec - started_usec

func milliseconds() -> float:
    return float(finish()) / 1000.0
