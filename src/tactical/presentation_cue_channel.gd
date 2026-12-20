extends RefCounted
## One actor's presentation clock. Simulation and both views are external.
## No Node or per-frame processing is allocated for an unbound actor.
var _sequence := 0
var _action: StringName
var _duration := 0.
var _elapsed := 0.
var _epoch := 0
var _view: StringName
var _cue_cursor := 0
var _cues: Array[Dictionary] = []
var _retired := false

func start(sequence: int, action: StringName, duration: float, cues: Array[Dictionary]) -> bool:
	if _retired or sequence<=_sequence or action==&"" or not is_finite(duration) or duration<=0.:
		return false
	var previous_time := 0.
	var seen := {}
	var rows: Array[Dictionary] = []
	for row in cues:
		var id: Variant = row.get("id")
		var offset: Variant = row.get("at")
		if not (id is StringName or id is String) or String(id).is_empty() or seen.has(StringName(id)) 				or not (offset is float or offset is int):
			return false
		var time := float(offset)
		if not is_finite(time) or time<previous_time or time>duration:
			return false
		previous_time = time
		seen[StringName(id)] = true
		rows.append({"id":StringName(id),"at":time})
	_sequence = sequence
	_action = action
	_duration = duration
	_elapsed = 0.
	_cue_cursor = 0
	_cues = rows
	return true

func bind(view: StringName) -> int:
	if _retired or view==&"":
		return 0
	_epoch += 1
	_view = view
	return _epoch

func owns(view: StringName, epoch: int) -> bool:
	return not _retired and epoch>0 and epoch==_epoch and view==_view

func advance(dt: float, paused := false) -> Array[StringName]:
	var due: Array[StringName] = []
	if _retired or paused or _duration<=0. or not is_finite(dt) or dt<=0.:
		return due
	_elapsed = minf(_duration,_elapsed+dt)
	while _cue_cursor<_cues.size() and _cues[_cue_cursor].at<=_elapsed:
		due.append(_cues[_cue_cursor].id)
		_cue_cursor += 1
	# Unbound world chunks can catch up animation pose without replaying cues
	# that were never visible/audible in the first place.
	if _view==&"":
		due.clear()
	return due

func unbind(view: StringName, epoch: int) -> bool:
	if not owns(view,epoch):
		return false
	_view = &""
	_epoch += 1
	return true

func normalized_phase() -> float:
	return _elapsed/maxf(_duration,.00001)

func state() -> Dictionary:
	return {"sequence":_sequence,"action":_action,"phase":normalized_phase(),"view":_view,"epoch":_epoch}

func retire() -> void:
	_retired = true
	_epoch += 1
	_view = &""
	_cues.clear()
