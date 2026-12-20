extends "res://src/tactical/generation/estate_rts_review_button.gd"
## Isolated estate review adapter for exactly two existing infantry.
## The order controller owns sequencing. The existing estate staging
## services retain all admission, portal and collision authority.

const ORDER := preload(
	"res://src/tactical/generation/indoor_traversal_order.gd"
)

## Keep the named enum and observable fields used by the walkthrough.
enum Step { IDLE, ENTER, HOLD, LEAVE, BACKTRACK }

var members: Array[TacticalUnit] = []
var step := Step.IDLE
var index := 0
var start_requested := false
var stop_requested := false
var cancelled := false
var done := false

var _order := ORDER.new()
var _services: PairServices
var _controls_locked := false


## One immutable roster and one captured estate environment per attempt.
## Both staging instances share a portal. No global portal, alternate
## collision binding or replacement environment is created here.
class PairServices extends ORDER.Services:
	const ENTRY := preload(
		"res://src/tactical/generation/estate_rts_entry_staging.gd"
	)

	var panel: CanvasLayer
	var field: Node
	var actors: Array[TacticalUnit] = []
	var entries: Array[ENTRY] = []
	var actor_ids := PackedInt64Array()

	var epoch := 0
	var locked := false

	var _host: Object
	var _manager: Object
	var _orders: Object
	var _hud: Object
	var _profile: Object
	var _stock: Object
	var _shell: Object
	var _backing: Object
	var _leaves: Array = []
	var _certified_transform := Transform3D.IDENTITY

	func _init(
		owner: CanvasLayer,
		world: Node,
		roster: Array[TacticalUnit]
	) -> void:
		panel = owner
		field = world
		actors.assign(roster)

		_host = field.host
		_manager = field.host.manager
		_orders = field.orders
		_hud = field.hud
		_profile = field.live_cottage
		_stock = _profile.stock
		_shell = _profile.shell
		_backing = _profile._backing
		_leaves.assign(_profile._leaves)
		_certified_transform = _profile.certified_transform
		epoch = _profile.get_instance_id()

		for actor in actors:
			actor_ids.append(actor.tactical_id)

			var entry := ENTRY.new()
			if not entries.is_empty():
				entry.portal = entries[0].portal
			entries.append(entry)

	func slot_count() -> int:
		return actors.size()

	func epoch_valid(expected: int) -> bool:
		if expected != epoch or epoch == 0:
			return false

		if not is_instance_valid(panel) \
				or not panel.is_inside_tree() \
				or panel.is_queued_for_deletion():
			return false

		if not is_instance_valid(field) \
				or not field.is_inside_tree() \
				or field.is_queued_for_deletion() \
				or panel.field != field:
			return false

		for dependency in [
			_host,
			_manager,
			_orders,
			_hud,
			_profile,
			_stock,
			_shell,
			_backing,
		]:
			if not is_instance_valid(dependency) \
					or dependency.is_queued_for_deletion():
				return false

		if field.host != _host \
				or field.host.manager != _manager \
				or field.orders != _orders \
				or field.hud != _hud \
				or field.live_cottage != _profile:
			return false

		if _profile.get_instance_id() != expected \
				or _profile.stock != _stock \
				or _profile.shell != _shell \
				or _profile._backing != _backing \
				or not _profile.certified_transform.is_equal_approx(
					_certified_transform
				):
			return false

		if _profile._leaves.size() != _leaves.size():
			return false

		for leaf_index in range(_leaves.size()):
			var leaf: Object = _leaves[leaf_index]
			if not is_instance_valid(leaf) \
					or leaf.is_queued_for_deletion() \
					or _profile._leaves[leaf_index] != leaf:
				return false

		if panel.members.size() != actors.size() \
				or entries.size() != actors.size():
			return false

		if locked:
			if not field.has_meta(panel.LOCK) \
					or field.get_meta(panel.LOCK) != true:
				return false
		elif field.has_meta(panel.LOCK):
			return false

		return panel._safe_site()

	func actor_valid(slot: int) -> bool:
		if slot < 0 or slot >= actors.size():
			return false
		if not is_instance_valid(panel) \
				or panel.members.size() != actors.size():
			return false

		var actor := actors[slot]
		if not is_instance_valid(actor) \
				or actor.is_queued_for_deletion() \
				or not actor.is_inside_tree() \
				or panel.members[slot] != actor \
				or actor.tactical_id != actor_ids[slot] \
				or not actor.deployed() \
				or actor.possessed \
				or actor.team != 0 \
				or actor.kind != "infantry" \
				or actor.shelter >= 0 \
				or not actor.global_position.is_finite():
			return false

		var entry := entries[slot]

		match entry.phase:
			0:
				# An idle slot must not contain a stranded reservation.
				return entry.ticket.is_empty()
			1, 2, 3:
				if not _ticket_matches(slot):
					return false
				if not entry.binding.owns(actor):
					return false

				if entry.phase == 2:
					var checked: PackedVector3Array = entry.ticket.route
					if checked.is_empty() \
							or not checked[-1].is_finite() \
							or actor.global_position.distance_to(
								checked[-1]
							) > 0.24:
						return false

				return true

		return false

	func origin(slot: int) -> Vector3:
		if not actor_valid(slot):
			return Vector3.INF
		return actors[slot].global_position

	func begin_move(
		slot: int,
		phase: ORDER.Phase
	) -> ORDER.Admission:
		if not Engine.is_in_physics_frame() \
				or not epoch_valid(epoch) \
				or not actor_valid(slot):
			return ORDER.Admission.REFUSED

		var actor := actors[slot]
		var entry := entries[slot]

		match phase:
			ORDER.Phase.ENTER:
				if entry.phase != 0 or not entry.ticket.is_empty():
					return ORDER.Admission.FAULT

				# Existing interior holds remain reserved while the
				# next actor is evaluated by the staging service.
				entry.protected_holds.clear()

				for earlier in range(slot):
					var held := entries[earlier]
					if held.phase != 2 \
							or not actor_valid(earlier) \
							or not held.ticket.has("protected_hold"):
						return ORDER.Admission.FAULT

					entry.protected_holds.append(
						held.ticket.protected_hold
					)

				if not entry.stage(field, actor):
					if entry.phase != 0 or not entry.ticket.is_empty():
						return ORDER.Admission.FAULT
					return ORDER.Admission.REFUSED

				if not entry.consume(field, actor, true):
					# consume() may already have cleaned up an attach
					# failure. Cancel only a remaining waiting ticket.
					if entry.phase != 0:
						return ORDER.Admission.FAULT

					if not entry.ticket.is_empty():
						if not entry.cancel():
							return ORDER.Admission.FAULT

					if not entry.ticket.is_empty():
						return ORDER.Admission.FAULT

					return ORDER.Admission.REFUSED

				return ORDER.Admission.CLAIMED

			ORDER.Phase.LEAVE:
				if entry.phase != 2 or not _ticket_matches(slot):
					return ORDER.Admission.FAULT

				if not entry.begin_exit(field, actor):
					if entry.phase != 2 \
							or not _ticket_matches(slot) \
							or not entry.binding.owns(actor):
						return ORDER.Admission.FAULT

					return ORDER.Admission.REFUSED

				return ORDER.Admission.CLAIMED

		return ORDER.Admission.FAULT

	func owns_move(slot: int, phase: ORDER.Phase) -> bool:
		if not actor_valid(slot) or not _ticket_matches(slot):
			return false

		var entry := entries[slot]

		match phase:
			ORDER.Phase.ENTER, ORDER.Phase.BACKTRACK:
				if entry.phase != 1:
					return false
			ORDER.Phase.LEAVE:
				if entry.phase != 3:
					return false
			_:
				return false

		if entry.portal != entries[0].portal:
			return false

		# No other staging slot may simultaneously be in transit.
		for other in range(entries.size()):
			if other == slot:
				continue
			if entries[other].phase == 1 or entries[other].phase == 3:
				return false

		return entry.portal.is_owned(
			entry.ticket.token,
			entry.ticket.actor_id,
			entry.ticket.instance
		)

	func route(slot: int) -> PackedVector3Array:
		if not _ticket_matches(slot):
			return PackedVector3Array()

		var checked: PackedVector3Array = entries[slot].ticket.route
		return checked.duplicate()

	func finish_move(slot: int, phase: ORDER.Phase) -> bool:
		if not Engine.is_in_physics_frame() \
				or not epoch_valid(epoch) \
				or not owns_move(slot, phase):
			return false

		var entry := entries[slot]
		var actor := actors[slot]

		var token: int = entry.ticket.token
		var actor_id: int = entry.ticket.actor_id
		var instance_id: int = entry.ticket.instance

		match phase:
			ORDER.Phase.ENTER:
				if not entry.finish_inside(actor):
					return false

				# A confirmed interior hold retains its binding but
				# releases the shared passage for the next actor.
				return entry.phase == 2 \
						and _ticket_matches(slot) \
						and entry.binding.owns(actor) \
						and not entry.portal.is_owned(
							token,
							actor_id,
							instance_id
						)

			ORDER.Phase.BACKTRACK:
				if not entry.finish_ingress_return(field, actor):
					return false

			ORDER.Phase.LEAVE:
				if not entry.finish_exit(field, actor):
					return false

			_:
				return false

		# Exterior completion requires the staging service to have
		# cleared the ticket, binding and passage ownership.
		if entry.phase != 0 \
				or not entry.ticket.is_empty() \
				or entry.binding.owns(actor) \
				or entry.portal.is_owned(token, actor_id, instance_id):
			return false

		actor.velocity = Vector3.ZERO
		actor.move_goal = actor.position
		return true

	func move_step(
		slot: int,
		target: Vector3,
		max_distance: float,
		tolerance: float
	) -> ORDER.Motion:
		if not Engine.is_in_physics_frame() \
				or not epoch_valid(epoch) \
				or not actor_valid(slot) \
				or not target.is_finite():
			return ORDER.Motion.BLOCKED

		var entry := entries[slot]
		var movement_phase: ORDER.Phase

		match entry.phase:
			1:
				movement_phase = ORDER.Phase.ENTER
			3:
				movement_phase = ORDER.Phase.LEAVE
			_:
				return ORDER.Motion.BLOCKED

		if not owns_move(slot, movement_phase):
			return ORDER.Motion.BLOCKED

		var actor := actors[slot]
		var direction := target - actor.global_position
		direction.y = 0.0

		if not direction.is_finite():
			return ORDER.Motion.BLOCKED

		if direction.length() < tolerance:
			actor.velocity = Vector3.ZERO
			return ORDER.Motion.REACHED

		# Preserve the reviewed capsule movement and native ramp gravity.
		# No teleport, collision-mask override or second movement writer.
		actor.velocity = (
			direction.limit_length(max_distance)
			* Engine.physics_ticks_per_second
			+ Vector3.DOWN * 1.5
		)
		actor.move_and_slide()

		if not is_instance_valid(actor):
			return ORDER.Motion.BLOCKED

		if not actor.global_position.is_finite() \
				or actor.is_on_wall() \
				or actor.is_on_ceiling():
			actor.velocity = Vector3.ZERO
			return ORDER.Motion.BLOCKED

		return ORDER.Motion.ADVANCED

	func stop(slot: int) -> void:
		if slot < 0 or slot >= actors.size():
			return

		# Use the captured actor, never a replacement at the same index.
		# Stopping must remain possible after site invalidation.
		var actor := actors[slot]
		if is_instance_valid(actor):
			actor.velocity = Vector3.ZERO

	func _ticket_matches(slot: int) -> bool:
		if slot < 0 or slot >= entries.size():
			return false

		var actor := actors[slot]
		var entry := entries[slot]

		if not is_instance_valid(actor) \
				or not is_instance_valid(_stock) \
				or entry.ticket.is_empty():
			return false

		for key in [
			"token",
			"actor_id",
			"instance",
			"site",
			"route",
		]:
			if not entry.ticket.has(key):
				return false

		var site_ref := entry.ticket.site as WeakRef
		if site_ref == null or site_ref.get_ref() != _stock:
			return false

		return entry.ticket.token > 0 \
				and entry.ticket.actor_id == actor_ids[slot] \
				and entry.ticket.actor_id == actor.tactical_id \
				and entry.ticket.instance == actor.get_instance_id() \
				and entry.ticket.route is PackedVector3Array


func _ready() -> void:
	layer = 8

	var controls := VBoxContainer.new()
	controls.position = Vector2(24.0, 147.0)
	add_child(controls)

	action = Button.new()
	action.text = "Enter estate with two units"
	controls.add_child(action)
	action.pressed.connect(_start_or_retry)

	return_button = Button.new()
	return_button.text = "Return both units outside"
	return_button.disabled = true
	controls.add_child(return_button)
	return_button.pressed.connect(_queue_return)

	notice = Label.new()
	notice.add_theme_color_override("font_shadow_color", Color.BLACK)
	notice.text = "Open the front door, then pause in RTS."
	controls.add_child(notice)

	set_physics_process(false)


func _start_or_retry() -> void:
	if done:
		return

	if step == Step.IDLE:
		if start_requested or _controls_locked:
			return

		start_requested = true
	elif _order.retry():
		action.disabled = true
	else:
		return

	set_physics_process(true)


func _queue_return() -> void:
	if done or stop_requested:
		return
	if step != Step.ENTER and step != Step.HOLD:
		return

	if _order.request_return():
		stop_requested = true
		set_physics_process(true)


func _safe_site() -> bool:
	if not is_instance_valid(field) \
			or not field.is_inside_tree() \
			or field.is_queued_for_deletion() \
			or not is_instance_valid(field.host) \
			or not is_instance_valid(field.host.manager) \
			or not is_instance_valid(field.orders) \
			or not is_instance_valid(field.hud) \
			or field.host.manager.get_script() != GAME \
			or not field.paused \
			or not field.host.manager.is_paused() \
			or field.orders.actor \
			or not ESTATE.estate_eligible(field) \
			or members.size() != 2 \
			or members[0] == members[1]:
		return false

	var args := OS.get_cmdline_user_args()
	if STAGING.FLAG not in args \
			or STAGING.PAIR_FLAG not in args \
			or ESTATE.ESTATE_FURNISH_FLAG not in args:
		return false

	for unit in members:
		if not is_instance_valid(unit) \
				or unit.is_queued_for_deletion() \
				or not unit.is_inside_tree() \
				or not unit.deployed() \
				or unit.possessed \
				or unit.team != 0 \
				or unit.kind != "infantry" \
				or unit.shelter >= 0 \
				or not unit.global_position.is_finite():
			return false

	if members[0].tactical_id == members[1].tactical_id:
		return false

	var profile = field.live_cottage

	if not is_instance_valid(profile) \
			or profile.retired \
			or not is_instance_valid(profile.stock) \
			or not is_instance_valid(profile.shell) \
			or not is_instance_valid(profile._backing) \
			or profile.stock.name != ESTATE.ESTATE_NAME \
			or not profile.stock.global_transform.is_equal_approx(
				profile.certified_transform
			) \
			or not profile.shell.global_transform.is_equal_approx(
				profile.certified_transform
			) \
			or profile._backing.visible \
			or profile._backing.collision_layer != 0 \
			or profile._leaves.size() != 2:
		return false

	for leaf in profile._leaves:
		if not is_instance_valid(leaf) or not leaf.is_open:
			return false

	return true


func _start_pair() -> void:
	if not _safe_site() or field.has_meta(LOCK):
		notice.text = "Open the front door, leave direct control and pause the estate review."
		set_physics_process(false)
		return

	var profile = field.live_cottage
	var front: float = profile.profile_size().z * 0.5
	var lead: Vector3 = profile.stock.to_local(members[0].global_position)
	var rear: Vector3 = profile.stock.to_local(members[1].global_position)

	if absf(lead.x) > 0.15 \
			or absf(rear.x) > 0.15 \
			or lead.z < front + 1.05 \
			or lead.z > front + 1.40 \
			or rear.z < lead.z + 1.35 \
			or rear.z > front + 4.95:
		notice.text = "Move the lead unit to the center of the entry ramp. Leave the rear unit in the yard."
		set_physics_process(false)
		return

	# Capture the environment only after the fixture guards have passed.
	# A refused attempt may be retried with fresh staging services.
	_services = PairServices.new(self, field, members)

	var outcome: ORDER.Result = _order.start(_services, _services.epoch)
	_sync_order()

	if outcome == ORDER.Result.REFUSED:
		_services = null
		notice.text = "Entry refused: the lead unit or doorway is blocked."
		action.disabled = false
		return_button.disabled = true
		set_physics_process(false)
		return

	if outcome == ORDER.Result.UNCHANGED:
		set_physics_process(false)
		return

	# Initial admission and lock acquisition occur in one synchronous
	# physics callback, before the first physical movement is permitted.
	# An indeterminate admission also remains locked.
	_lock_controls()
	_controls_locked = true
	_services.locked = true

	action.disabled = true
	return_button.disabled = false

	_present(outcome)


func _physics_process(_dt: float) -> void:
	if done:
		set_physics_process(false)
		return

	if step == Step.IDLE:
		if start_requested:
			start_requested = false
			_start_pair()
		else:
			set_physics_process(false)
		return

	if not _controls_locked or _services == null:
		_order.suspend()
		_sync_order()
		_blocked(
			"Review stopped at an unsafe doorway. Close this isolated review if the site cannot recover."
		)
		return

	var outcome: ORDER.Result = _order.tick()
	_sync_order()
	_present(outcome)


## The walkthrough observes these fields directly. The order remains the
## sole source of lifecycle state and physical route progress.
func _sync_order() -> void:
	match _order.phase:
		ORDER.Phase.IDLE:
			step = Step.IDLE
		ORDER.Phase.ENTER:
			step = Step.ENTER
		ORDER.Phase.HOLD:
			step = Step.HOLD
		ORDER.Phase.LEAVE:
			step = Step.LEAVE
		ORDER.Phase.BACKTRACK:
			step = Step.BACKTRACK

	index = _order.index
	waypoint = _order.waypoint
	step_budget = _order.current_budget()
	cancelled = _order.cancelled
	done = _order.done


func _present(outcome: ORDER.Result) -> void:
	match outcome:
		ORDER.Result.ENTERING:
			action.disabled = true
			return_button.disabled = false

			if index == 0:
				notice.text = "Lead unit entering. The rear unit waits outside."
			else:
				notice.text = "Lead unit holding inside. Rear unit entering."

			set_physics_process(true)

		ORDER.Result.MOVING:
			set_physics_process(true)

		ORDER.Result.HOLDING:
			saw_inside = true
			action.disabled = true
			return_button.disabled = false
			notice.text = "Both units are inside in separate positions. Return them when ready."
			set_physics_process(false)

		ORDER.Result.RETURNING:
			stop_requested = false
			return_button.disabled = true
			action.disabled = true

			if not cancelled:
				notice.text = "Returning both units, one at a time."

			set_physics_process(true)

		ORDER.Result.BACKTRACKING:
			stop_requested = false
			return_button.disabled = true
			action.disabled = true
			notice.text = "Cancelling entry. Returning along the checked route."
			set_physics_process(true)

		ORDER.Result.ROLLBACK:
			stop_requested = false
			return_button.disabled = true
			action.disabled = true
			notice.text = "Rear unit could not enter. Returning the lead unit outside."
			set_physics_process(true)

		ORDER.Result.UNSAFE, ORDER.Result.OWNERSHIP_LOST:
			_blocked(
				"Review stopped at an unsafe doorway. Close this isolated review if the site cannot recover."
			)

		ORDER.Result.EXIT_BLOCKED:
			_blocked("Exit is blocked. Retry when the doorway is clear.")

		ORDER.Result.INSIDE_UNCONFIRMED:
			_blocked("The interior position could not be confirmed.")

		ORDER.Result.OUTSIDE_UNCONFIRMED:
			_blocked(
				"Exterior clearance is not confirmed. The review remains locked."
			)

		ORDER.Result.MOTION_BLOCKED, ORDER.Result.TIMED_OUT:
			_blocked(
				"Route blocked or timed out. Retry to resume the checked route."
			)

		ORDER.Result.INVALID_ROUTE:
			_blocked(
				"The checked route is invalid. The review remains locked."
			)

		ORDER.Result.SERVICE_FAULT:
			# The staging service could not establish clean ownership.
			# Do not offer an operation that could duplicate a claim.
			stop_requested = false
			action.text = "Retry checked route"
			action.disabled = true
			return_button.disabled = true
			notice.text = "Review stopped at an unsafe doorway. Close this isolated review if the site cannot recover."
			set_physics_process(false)

		ORDER.Result.COMPLETE:
			_finish_pair()

		ORDER.Result.REFUSED:
			_services = null
			action.disabled = false
			return_button.disabled = true
			notice.text = "Entry refused: the lead unit or doorway is blocked."
			set_physics_process(false)

		ORDER.Result.UNCHANGED:
			if _order.blocked or step == Step.IDLE:
				set_physics_process(false)


func _blocked(message: String) -> void:
	# The controller has already stopped its captured writer. Never
	# substitute a potentially replaced members[index] during recovery.
	action.text = "Retry checked route"
	action.disabled = false
	notice.text = message
	set_physics_process(false)


func _finish_pair() -> void:
	# COMPLETE is emitted only after every admitted actor has physically
	# returned and the staging service has confirmed exterior release.
	if not _order.done or _order.has_writer() or not _controls_locked:
		return

	_unlock_controls()
	_controls_locked = false

	if _services != null:
		_services.locked = false

	start_requested = false
	stop_requested = false
	step = Step.IDLE
	done = true

	action.disabled = true
	action.text = "Estate review finished"
	return_button.disabled = true

	if cancelled:
		notice.text = "Entry cancelled. Both units are safely outside."
	else:
		notice.text = "Review complete. Both units are safely outside."

	set_physics_process(false)


func _exit_tree() -> void:
	start_requested = false
	stop_requested = false
	set_physics_process(false)

	if not _order.done and _order.phase != ORDER.Phase.IDLE:
		_order.suspend()

	# The review environment belongs to the walkthrough. Never destroy,
	# replace or repair its actors, portal, stock, shell or door objects
	# during panel teardown. Never unlock an unresolved traversal.
	#
	# A clean restart constructs an independent panel and services.
	# A refused start has acquired no ownership and remains retryable.
	super._exit_tree()
