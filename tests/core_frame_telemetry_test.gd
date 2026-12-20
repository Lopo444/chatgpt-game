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
	print("Core frame telemetry test: summary=",sane," long_frames_kept=",stalled," headless_no_window=true")
	quit(0 if sane and negative and stalled and empty else 1)