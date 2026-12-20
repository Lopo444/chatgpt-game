extends SceneTree
const STORE := preload("res://src/tactical/core_frame_telemetry.gd")

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var numbers := STORE.summary(PackedFloat32Array([50.,10.,40.,20.]))
	var sane: bool = numbers.frames==4 and numbers.median_ms==30. and numbers.p95_ms==50. and numbers.over_33_3_ms==2
	var negative := not STORE.waitable(-.5) and not STORE.waitable(INF)
	var stalled := STORE.waitable(450.)
	var empty := STORE.summary(PackedFloat32Array()).is_empty()
	var recorder := STORE.new()
	var size_isolation := recorder.accept_size("rts",Vector2i(1280,720))
	recorder.observe_probe("rts","draw_calls",200.)
	recorder.observe_probe("rts","draw_calls",0.)
	recorder.observe_probe("rts","draw_calls",220.)
	recorder.observe_probe("rts","invalid",60.)
	recorder.accept_size("direct",Vector2i(1920,1080))
	recorder.observe_probe("direct","physics_tick_ms",1.2)
	var shape: Dictionary = recorder.probe_summary("rts")
	size_isolation=size_isolation and shape.size()==1 and shape.draw_calls.samples==2 and shape.draw_calls.median==210.
	size_isolation=size_isolation and not recorder.accept_size("rts",Vector2i(1920,1080))
	size_isolation=size_isolation and recorder.probe_summary("rts").is_empty() and recorder.probe_summary("direct").size()==1
	recorder.free()
	print("Core frame telemetry test: summary=",sane," long_frames_kept=",stalled," size_isolation=",size_isolation," headless_no_window=true")
	quit(0 if sane and negative and stalled and empty and size_isolation else 1)