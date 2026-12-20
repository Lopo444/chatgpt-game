extends RefCounted
## Sequential indoor traversal for an ordered set of actor slots.
##
## The adapter owns site identity, admission, portal leases, collision
## bindings, protected positions and all physical interaction.
##
## This controller owns sequencing, route progress, cancellation,
## motion budgets and the identity of the single permitted move writer.

enum Phase {
	IDLE,
	ENTER,
	HOLD,
	LEAVE,
	BACKTRACK,
}

enum Result {
	UNCHANGED,
	REFUSED,
	ENTERING,
	MOVING,
	HOLDING,
	RETURNING,
	BACKTRACKING,
	ROLLBACK,
	UNSAFE,
	OWNERSHIP_LOST,
	INVALID_ROUTE,
	EXIT_BLOCKED,
	MOTION_BLOCKED,
	TIMED_OUT,
	INSIDE_UNCONFIRMED,
	OUTSIDE_UNCONFIRMED,
	SERVICE_FAULT,
	COMPLETE,
}

enum Admission {
	REFUSED,
	CLAIMED,
	FAULT,
}

enum Motion {
	ADVANCED,
	REACHED,
	BLOCKED,
}

## Adapter contract:
##
## - Each instance represents one fixed site epoch and an ordered roster.
## - Validation must be observational and must reject replacement actors,
##   replacement sites and invalidated environment state.
## - begin_move(CLAIMED) establishes an exclusive portal claim.
## - begin_move(REFUSED) leaves no new claim or outstanding reservation.
## - begin_move(FAULT) means clean refusal cannot be established.
## - route() supplies the checked forward ingress route for the slot.
## - BACKTRACK retains the original ingress claim.
## - finish_move() performs the authoritative ownership transition.
## - move_step() may move only the supplied slot, once per invocation.
## - stop() must tolerate an invalid environment and a destroyed actor.
##
## All callbacks are synchronous. Callers invoke start() and tick() from
## their movement context. The controller never inspects the world itself.
class Services extends RefCounted:
	func slot_count() -> int:
		return 0

	func epoch_valid(_epoch: int) -> bool:
		return false

	func actor_valid(_slot: int) -> bool:
		return false

	func origin(_slot: int) -> Vector3:
		return Vector3.INF

	func begin_move(_slot: int, _phase: Phase) -> Admission:
		return Admission.FAULT

	func owns_move(_slot: int, _phase: Phase) -> bool:
		return false

	func route(_slot: int) -> PackedVector3Array:
		return PackedVector3Array()

	func finish_move(_slot: int, _phase: Phase) -> bool:
		return false

	func move_step(
		_slot: int,
		_target: Vector3,
		_max_distance: float,
		_tolerance: float
	) -> Motion:
		return Motion.BLOCKED

	func stop(_slot: int) -> void:
		pass


const DEFAULT_STEP_BUDGET := 900
const DEFAULT_MAX_DISTANCE := 0.04
const DEFAULT_TOLERANCE := 0.015

var phase: Phase = Phase.IDLE
var result: Result = Result.UNCHANGED
var index := 0
var waypoint := 0
var cancelled := false
var done := false
var blocked := false

var _services: Services
var _epoch := 0
var _count := 0
var _held := 0
var _writer := -1
var _origins := PackedVector3Array()
var _path := PackedVector3Array()

var _budget_limit := DEFAULT_STEP_BUDGET
var _budget := 0
var _max_distance := DEFAULT_MAX_DISTANCE
var _tolerance := DEFAULT_TOLERANCE

var _return_pending := false
var _service_fault := false


func _init(
	step_budget: int = DEFAULT_STEP_BUDGET,
	max_distance: float = DEFAULT_MAX_DISTANCE,
	tolerance: float = DEFAULT_TOLERANCE
) -> void:
	_budget_limit = maxi(1, step_budget)
	if is_finite(max_distance) and max_distance > 0.0:
		_max_distance = max_distance
	if is_finite(tolerance) and tolerance > 0.0:
		_tolerance = tolerance


## A clean initial refusal is restartable. An admitted order cannot be
## replaced by another order until all of its ownership has been resolved.
func start(services: Services, epoch: int) -> Result:
	if phase != Phase.IDLE or done or _writer != -1 or _service_fault:
		return _report(Result.UNCHANGED)

	if services == null or epoch == 0:
		return _report(Result.REFUSED)

	_services = services
	_epoch = epoch
	_count = services.slot_count()
	_held = 0
	index = 0
	waypoint = 0
	cancelled = false
	blocked = false
	_return_pending = false
	_path.clear()
	_origins.clear()

	if _count <= 0 or not _valid():
		return _refuse_start()

	for slot in range(_count):
		var point := _services.origin(slot)
		if not point.is_finite():
			return _refuse_start()
		_origins.append(point)

	phase = Phase.ENTER
	return _begin_entry()


## Queuing a return never releases a claim or moves an actor.
## In particular, a blocked ingress may still be cancelled safely.
func request_return() -> bool:
	if done or _service_fault:
		return false
	if phase != Phase.ENTER and phase != Phase.HOLD:
		return false

	_return_pending = true
	blocked = false
	_budget = _budget_limit
	return true


## Retry preserves the current route, origin, waypoint and ownership.
## It never stages a second ingress for a currently claimed actor.
func retry() -> bool:
	if done or not blocked or _service_fault:
		return false
	if phase == Phase.IDLE:
		return false

	blocked = false
	_budget = _budget_limit
	return true


## Stop physical writing without declaring success or abandoning ownership.
## A detached adapter must not use teardown as an alternative to release.
func suspend() -> void:
	if phase == Phase.IDLE or done:
		return

	_stop_writer()
	blocked = true
	result = Result.UNSAFE


func current_budget() -> int:
	return _budget


func slot_count() -> int:
	return _count


func has_writer() -> bool:
	return _writer >= 0


func tick() -> Result:
	if done or phase == Phase.IDLE:
		return _report(Result.UNCHANGED)

	if blocked:
		return result

	if _service_fault:
		return _block(Result.SERVICE_FAULT)

	if not _valid():
		return _block(Result.UNSAFE)

	if _writer >= 0 and not _owns_writer():
		return _block(Result.OWNERSHIP_LOST)

	if _return_pending:
		_return_pending = false

		if phase == Phase.HOLD:
			phase = Phase.LEAVE
			index = _held - 1
			_clear_leg()
			return _report(Result.RETURNING)

		if phase == Phase.ENTER:
			cancelled = true

			if _writer < 0:
				return _rollback_or_refuse()

			# The current position may be between waypoints. Walk back
			# through only the points already reached, then to the origin.
			var reverse := PackedVector3Array()
			for point_index in range(waypoint - 1, -1, -1):
				reverse.append(_path[point_index])
			reverse.append(_origins[index])

			phase = Phase.BACKTRACK
			_install_path(reverse)
			return _report(Result.BACKTRACKING)

	if phase == Phase.HOLD:
		return _report(Result.HOLDING)

	if _writer < 0:
		match phase:
			Phase.ENTER:
				return _begin_entry()
			Phase.LEAVE:
				return _begin_exit()
			_:
				return _block(Result.OWNERSHIP_LOST)

	if not _owns_writer():
		return _block(Result.OWNERSHIP_LOST)

	if _path.is_empty() or waypoint < 0 or waypoint > _path.size():
		return _block(Result.INVALID_ROUTE)

	if waypoint == _path.size():
		return _finish_leg()

	if _budget <= 0:
		return _block(Result.TIMED_OUT)

	var target := _path[waypoint]
	if not target.is_finite():
		return _block(Result.INVALID_ROUTE)

	_budget -= 1

	# Exactly one physical step is permitted per tick, for one writer.
	var motion: Motion = _services.move_step(
		_writer,
		target,
		_max_distance,
		_tolerance
	)

	match motion:
		Motion.REACHED:
			waypoint += 1
			return _report(Result.MOVING)
		Motion.ADVANCED:
			return _report(Result.MOVING)
		Motion.BLOCKED:
			return _block(Result.MOTION_BLOCKED)

	return _block(Result.MOTION_BLOCKED)


func _valid() -> bool:
	if _services == null or _count <= 0:
		return false
	if not _services.epoch_valid(_epoch):
		return false
	if _services.slot_count() != _count:
		return false

	for slot in range(_count):
		if not _services.actor_valid(slot):
			return false

	return true


func _owns_writer() -> bool:
	if _services == null or _writer != index:
		return false
	if _writer < 0 or _writer >= _count:
		return false
	if phase != Phase.ENTER and phase != Phase.LEAVE \
			and phase != Phase.BACKTRACK:
		return false

	return _services.owns_move(_writer, phase)


func _begin_entry() -> Result:
	if _writer != -1 or index != _held or index >= _count:
		return _block(Result.OWNERSHIP_LOST)

	if not _valid():
		if _held == 0:
			return _refuse_start()
		return _block(Result.UNSAFE)

	var admission: Admission = _services.begin_move(index, Phase.ENTER)

	match admission:
		Admission.REFUSED:
			return _rollback_or_refuse()
		Admission.FAULT:
			return _fault()
		Admission.CLAIMED:
			_writer = index

	if _writer != index:
		return _fault()

	if not _owns_writer():
		return _block(Result.OWNERSHIP_LOST)

	var forward := _services.route(index)
	if not _route_valid(forward):
		_clear_leg()
		return _block(Result.INVALID_ROUTE)

	_install_path(forward)
	return _report(Result.ENTERING)


func _begin_exit() -> Result:
	if _writer != -1 or _held <= 0 or index != _held - 1:
		return _block(Result.OWNERSHIP_LOST)

	if not _valid():
		return _block(Result.UNSAFE)

	var admission: Admission = _services.begin_move(index, Phase.LEAVE)

	match admission:
		Admission.REFUSED:
			return _block(Result.EXIT_BLOCKED)
		Admission.FAULT:
			return _fault()
		Admission.CLAIMED:
			_writer = index

	if _writer != index:
		return _fault()

	if not _owns_writer():
		return _block(Result.OWNERSHIP_LOST)

	var reverse := _services.route(index)
	if not _route_valid(reverse):
		_clear_leg()
		return _block(Result.INVALID_ROUTE)

	reverse = reverse.duplicate()
	reverse.reverse()
	reverse.append(_origins[index])
	_install_path(reverse)
	return _report(Result.RETURNING)


func _finish_leg() -> Result:
	if not _valid():
		return _block(Result.UNSAFE)
	if not _owns_writer():
		return _block(Result.OWNERSHIP_LOST)

	_stop_writer()

	# Reaching a waypoint is never accepted as evidence of release.
	# Only the adapter may confirm the ownership transition.
	if not _services.finish_move(index, phase):
		if phase == Phase.ENTER:
			return _block(Result.INSIDE_UNCONFIRMED)
		return _block(Result.OUTSIDE_UNCONFIRMED)

	_writer = -1
	_clear_leg()

	if phase == Phase.ENTER:
		_held += 1

		if _held == _count:
			phase = Phase.HOLD
			index = _count - 1
			return _report(Result.HOLDING)

		index = _held
		return _begin_entry()

	if phase == Phase.LEAVE:
		_held -= 1
	elif phase != Phase.BACKTRACK:
		return _fault()

	# BACKTRACK releases an unfinished ingress. It was never counted
	# as an indoor hold, so the previously admitted prefix is unchanged.
	if _held > 0:
		phase = Phase.LEAVE
		index = _held - 1
		return _report(Result.RETURNING)

	return _complete()


func _rollback_or_refuse() -> Result:
	if _writer != -1:
		return _block(Result.OWNERSHIP_LOST)

	if _held == 0:
		return _refuse_start()

	cancelled = true
	phase = Phase.LEAVE
	index = _held - 1
	_clear_leg()
	return _report(Result.ROLLBACK)


## Completion invariant:
## Every successful ingress was either physically backtracked or was
## followed by an authoritative exterior release. No indoor hold and
## no active writer may remain when COMPLETE is reported.
func _complete() -> Result:
	if _held != 0 or _writer != -1 or _service_fault:
		return _fault()

	phase = Phase.IDLE
	index = 0
	done = true
	blocked = false
	_return_pending = false
	_clear_leg()
	return _report(Result.COMPLETE)


func _refuse_start() -> Result:
	if _writer != -1 or _held != 0 or _service_fault:
		return _fault()

	phase = Phase.IDLE
	index = 0
	cancelled = false
	blocked = false
	_return_pending = false
	_services = null
	_epoch = 0
	_count = 0
	_origins.clear()
	_clear_leg()
	return _report(Result.REFUSED)


func _route_valid(points: PackedVector3Array) -> bool:
	if points.is_empty():
		return false

	for point in points:
		if not point.is_finite():
			return false

	return true


func _install_path(points: PackedVector3Array) -> void:
	_path = points.duplicate()
	waypoint = 0
	_budget = _budget_limit


func _clear_leg() -> void:
	_path.clear()
	waypoint = 0
	_budget = 0


func _stop_writer() -> void:
	if _services != null and _writer >= 0 and _writer < _count:
		_services.stop(_writer)


func _block(reason: Result) -> Result:
	_stop_writer()
	blocked = true
	return _report(reason)


func _fault() -> Result:
	# An indeterminate acquisition must never be treated as a clean
	# refusal, automatic rollback or successful completion.
	_service_fault = true
	return _block(Result.SERVICE_FAULT)


func _report(value: Result) -> Result:
	result = value
	return value
