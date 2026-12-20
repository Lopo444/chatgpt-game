extends RefCounted
## One certified doorway. This is serialized traversal, not a limit on
## how many units a building can hold. The caller verifies floor, slots,
## actor identity and door state in the physics tick before calling.
enum Direction { ENTER, EXIT }

var _enabled := true
var _serial := 0
var _in_transit := 0
var _requests := {}
var _by_actor := {}

func enqueue(actor_id: int, instance: int, direction: Direction) -> int:
	if not _enabled or actor_id<=0 or instance<=0 or direction not in [Direction.ENTER,Direction.EXIT]:
		return 0
	if _by_actor.has(actor_id):
		var prior := int(_by_actor[actor_id])
		var row: Dictionary = _requests[prior]
		return prior if row.instance==instance and row.direction==direction else 0
	_serial += 1
	_requests[_serial] = {"actor":actor_id,"instance":instance,"direction":direction}
	_by_actor[actor_id] = _serial
	return _serial

func is_owned(token: int, actor_id: int, instance: int) -> bool:
	return token>0 and _in_transit==token and _matches(token,actor_id,instance)

## Readiness can be passed explicitly from the exact admitted site's staging
## check. Closed doors or occupied threshold probes never allocate the portal.
func try_acquire(token: int, actor_id: int, instance: int, ready: bool, open_clear: bool) -> bool:
	if not _enabled or not ready or not open_clear or not _matches(token,actor_id,instance):
		return false
	if _in_transit!=0:
		return _in_transit==token
	if _next()!=token:
		return false
	_in_transit = token
	return true

## A caller may abandon a waiting request any time. Clearing a held lease
## requires a fresh observation that its capsule left the shared threshold.
func release(token: int, actor_id: int, instance: int, threshold_clear := false) -> bool:
	if not _matches(token,actor_id,instance) or (_in_transit==token and not threshold_clear):
		return false
	_requests.erase(token)
	_by_actor.erase(actor_id)
	if _in_transit==token:
		_in_transit = 0
	return true

## When geometry is invalidated, no new crossing may begin. Keep only a
## crossing owner until the caller resolves that actor through safe recovery.
func retire() -> void:
	_enabled = false
	for token: int in _requests.keys():
		if token!=_in_transit:
			var row: Dictionary = _requests[token]
			release(token,row.actor,row.instance)

func _matches(token: int, actor_id: int, instance: int) -> bool:
	var row: Dictionary = _requests.get(token,{})
	return not row.is_empty() and row.actor==actor_id and row.instance==instance

func _next() -> int:
	# Monotonic enqueue tokens provide stable FIFO within each direction.
	# Let already-indoor units clear out before admitting a waiting arrival.
	var arrival := 0
	var departure := 0
	for token: int in _requests:
		if _requests[token].direction==Direction.EXIT:
			departure = token if departure==0 else mini(departure,token)
		else:
			arrival = token if arrival==0 else mini(arrival,token)
	return departure if departure>0 else arrival
