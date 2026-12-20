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
			var slot: PackedFloat32Array = samples[mode]
			slot.append(ms)
			samples[mode]=slot
			if slot.size()==TARGET:
				write(mode)
				complete[mode]=true
	previous=now
	previous_mode=mode
	if complete.rts and complete.direct:
		set_process(false)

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
		"renderer":RenderingServer.get_current_rendering_method(),"resolution":[get_viewport().get_visible_rect().size.x,get_viewport().get_visible_rect().size.y],
		"metrics":stats}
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