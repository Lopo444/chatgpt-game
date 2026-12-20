extends RefCounted
## Sample authored visual hips once, not per actor/tick. Interruption
## windows are used only for transitions involving the prone pose.
const POINTS := 48
const RATE := 2.15
const HIP := "mixamorig_Hips"
var ascent := PackedVector2Array()
var descent := PackedVector2Array()
var crouch_gate := -1.

func _init(player: AnimationPlayer) -> void:
	if not (player.has_animation("ops/low") and player.has_animation("ops/up") and player.has_animation("ops/down")):
		return
	var low := player.get_animation("ops/low")
	var up := player.get_animation("ops/up")
	var down := player.get_animation("ops/down")
	if not low or not up or not down:
		return
	var hip := position_track(low)
	if hip<0:
		return
	var crouch_height := low.position_track_interpolate(hip,low.length*.5).y
	ascent=curve(up)
	descent=curve(down)
	if ascent.size()<2 or descent.size()<2:
		return
	# A secondary body rise comes later in the clip. Choose the first
	# crossing, and cut the exit blend there only when crouch is desired.
	for i in range(1,ascent.size()):
		var previous := ascent[i-1]
		var point := ascent[i]
		if previous.y<crouch_height and point.y>=crouch_height:
			crouch_gate=lerpf(previous.x,point.x,inverse_lerp(previous.y,point.y,crouch_height))
			break
	if crouch_gate<.15 or crouch_gate>up.length*.7:
		crouch_gate=-1.

func position_track(clip: Animation) -> int:
	for i in clip.get_track_count():
		var path := clip.track_get_path(i)
		if clip.track_get_type(i)==Animation.TYPE_POSITION_3D and path.get_subname_count() and path.get_subname(0)==HIP:
			return i
	return -1

func curve(clip: Animation) -> PackedVector2Array:
	var values := PackedVector2Array()
	var hip := position_track(clip)
	if hip<0:
		return values
	for i in POINTS+1:
		var stamp := float(i)/POINTS*clip.length
		values.append(Vector2(stamp,clip.position_track_interpolate(hip,stamp).y))
	return values

func resume_at(rising: bool, hip_y: float) -> float:
	if crouch_gate<0. or not is_finite(hip_y):
		return 0.
	var path := ascent if rising else descent
	var best := 0.
	var error := INF
	for point in path:
		if rising and point.x>crouch_gate:
			break
		var distance := absf(point.y-hip_y)
		if distance<error:
			error=distance
			best=point.x
	return best
