extends RefCounted
## Presentation-only fabric cues from a real player pose change.
## Bounded active identities are not a soldier/squad limit.
const CHANNEL := preload("res://src/tactical/presentation_cue_channel.gd")
const FIXED_CUES: Array[Dictionary] = [{"id":&"cloth","at":.105}]
const LIMIT := 8
var _pending := {}
var _seq := 0
var emitted := 0

func staged(unit: TacticalUnit) -> bool:
	if not is_instance_valid(unit) or not unit.deployed():
		return false
	var identity := unit.get_instance_id()
	if not _pending.has(identity) and _pending.size()>=LIMIT:
		return false
	_seq += 1
	var channel = _pending[identity].channel if _pending.has(identity) else CHANNEL.new()
	if not channel.start(_seq,&"pose_shift",.225,FIXED_CUES):
		return false
	channel.bind(&"field_audio")
	_pending[identity] = {"actor":weakref(unit),"channel":channel}
	return true

func advance(dt: float, field) -> void:
	if _pending.is_empty():
		return
	for identity: int in _pending.keys():
		var row: Dictionary = _pending[identity]
		var unit := row.actor.get_ref() as TacticalUnit
		if not is_instance_valid(unit) or not unit.deployed():
			_pending.erase(identity)
			continue
		for cue: StringName in row.channel.advance(dt):
			emitted += 1
			field.effects.sound(str(cue),unit.global_position+Vector3.UP*.65)
		if row.channel.state().phase >= 1.:
			_pending.erase(identity)
