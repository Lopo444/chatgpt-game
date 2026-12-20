extends Node
## Optional frame-pacing measurements in actual regular battles, not in a fixture.
const FLAG := "--record-core-frame-times"
const TARGET := 240
const MIN_FLUSH := 120
const OUT := "user://regular_battle_frame_times"
var field: Node
var samples := {"rts":PackedFloat32Array(),"direct":PackedFloat32Array()}
var complete := {"rts":false,"direct":false}
var previous := 0
var previous_mode := ""
var battle_id := 0
var sample_size := {"rts":Vector2i.ZERO,"direct":Vector2i.ZERO}
const PROBES := ["physics_tick_ms","draw_calls","rendered_primitives"]
var diagnostics := {"rts":{},"direct":{}}

static func summary(rows: PackedFloat32Array) -> Dictionary:
	if rows.is_empty():
		return {}
	var sorted := rows.duplicate()
	sorted.sort()
	var n := sorted.size()
	var middle := n>>1
	var median := float(sorted[middle]) if n%2 else .5*(sorted[middle]+sorted[middle-1])
	var under_floor := 0
	for x in sorted:
		if x>1000./30.:
			under_floor+=1
	return {"frames":n,"median_ms":median,"p95_ms":float(sorted[mini(n-1,ceili(n*.95)-1)]),
		"over_33_3_ms":under_floor}

func _ready() -> void:
	battle_id=Time.get_ticks_usec()

func _process(_delta: float) -> void:
	if not is_instance_valid(field) or not field.is_inside_tree():
		set_process(false)
		return
	if not field.is_physics_processing() or (not field.campaign.is_empty() and not field.field_control) \
			or field.paused or field.ended or not get_window().has_focus():
		previous=0
		previous_mode=""
		return
	var mode := "direct" if is_instance_valid(field.orders.actor) else "rts"
	var now := Time.get_ticks_usec()
	if not complete[mode] and previous>0 and previous_mode==mode:
		var ms := float(now-previous)*.001
		if waitable(ms):
			var size := Vector2i(get_viewport().get_visible_rect().size)
			if not accept_size(mode,size):
				previous=now
				return
			var slot: PackedFloat32Array = samples[mode]
			slot.append(ms)
			samples[mode]=slot
			observe_probe(mode,"physics_tick_ms",Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)*1000.)
			observe_probe(mode,"draw_calls",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			observe_probe(mode,"rendered_primitives",Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			if slot.size()==TARGET:
				write(mode)
				complete[mode]=true
	previous=now
	previous_mode=mode
	if complete.rts and complete.direct:
		set_process(false)

func accept_size(mode: String,new_size: Vector2i) -> bool:
	if new_size.x<=0 or new_size.y<=0:
		return false
	if sample_size[mode]==new_size:
		return true
	var from_empty: bool=sample_size[mode]==Vector2i.ZERO
	sample_size[mode]=new_size
	samples[mode]=PackedFloat32Array()
	diagnostics[mode]={}
	return from_empty

func observe_probe(mode: String,key: String,value: float) -> void:
	# Some render counters return zero when unsupported or no frame drew.
	if key not in PROBES or not waitable(value):
		return
	var bucket: Dictionary=diagnostics[mode]
	var values: PackedFloat32Array=bucket.get(key,PackedFloat32Array())
	if values.size()<TARGET:
		values.append(value)
		bucket[key]=values

func probe_summary(mode: String) -> Dictionary:
	var result := {}
	for key in PROBES:
		var values: PackedFloat32Array=diagnostics[mode].get(key,PackedFloat32Array())
		if values.is_empty():
			continue
		var report := summary(values)
		result[key]={"samples":report.frames,"median":report.median_ms,"p95":report.p95_ms}
	return result

static func waitable(ms: float) -> bool:
	# Ignore only clock anomalies. Long in-focus frames are meaningful and
	# must count instead of disappearing from the report.
	return is_finite(ms) and ms>0.

func write(mode: String) -> void:
	var stats := summary(samples[mode])
	if not is_instance_valid(field) or stats.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(OUT)
	var gen = field.battlefield_generator
	var row := {"seed":field.map_seed,"size":field.map_size,"mode":mode,
		"generator_version":gen.district_version,"quality":gen.landscape.preset,
		"renderer":RenderingServer.get_current_rendering_method(),"resolution":[sample_size[mode].x,sample_size[mode].y],
		"metrics":stats,"diagnostics":probe_summary(mode)}
	var path := "%s/%s-%s-%s.json" % [OUT,str(int(Time.get_unix_time_from_system())),battle_id,mode]
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(row,"  "))
		file.close()
		print("Regular battle frame-time summary: ",ProjectSettings.globalize_path(path))

func _exit_tree() -> void:
	for mode in samples:
		if not complete[mode] and samples[mode].size()>=MIN_FLUSH:
			write(mode)