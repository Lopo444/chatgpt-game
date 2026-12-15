extends RefCounted
class_name PerformanceMetrics
var counters: Dictionary = {}
var gauges: Dictionary = {}
func increment(name: String, amount := 1) -> void: counters[name] = int(counters.get(name,0)) + amount
func set_gauge(name: String, value: float) -> void: gauges[name] = value
func snapshot() -> Dictionary: return {"utc":Time.get_datetime_string_from_system(true),"counters":counters.duplicate(true),"gauges":gauges.duplicate(true)}
func reset() -> void: counters.clear(); gauges.clear()
