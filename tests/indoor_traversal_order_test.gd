extends SceneTree
const ORDER := preload("res://src/tactical/generation/indoor_traversal_order.gd")

class Site extends ORDER.Services:
	var epoch: int
	var count: int
	var valid := true
	var writer := -1
	var state: Array[int] = []
	var ledger: Array[String] = []
	var moves := 0
	var refuse_slot := -1

	func _init(site_epoch: int, occupants: int):
		epoch=site_epoch
		count=occupants
		state.resize(count)
		state.fill(0)

	func slot_count() -> int:
		return count

	func epoch_valid(candidate: int) -> bool:
		return valid and candidate==epoch

	func actor_valid(slot: int) -> bool:
		return slot>=0 and slot<count

	func origin(slot: int) -> Vector3:
		return Vector3(slot,0.,0.)

	func begin_move(slot: int, phase: ORDER.Phase) -> ORDER.Admission:
		if writer!=-1:
			return ORDER.Admission.FAULT
		if phase==ORDER.Phase.ENTER and state[slot]==0:
			if slot==refuse_slot:
				return ORDER.Admission.REFUSED
			state[slot]=1
		elif phase==ORDER.Phase.LEAVE and state[slot]==2:
			state[slot]=3
		else:
			return ORDER.Admission.FAULT
		writer=slot
		return ORDER.Admission.CLAIMED

	func owns_move(slot: int, phase: ORDER.Phase) -> bool:
		return writer==slot and state[slot]==(3 if phase==ORDER.Phase.LEAVE else 1)

	func route(slot: int) -> PackedVector3Array:
		return PackedVector3Array([Vector3(slot,0.,1.),Vector3(slot,0.,2.)])

	func finish_move(slot: int, phase: ORDER.Phase) -> bool:
		if not owns_move(slot,phase):
			return false
		state[slot]=2 if phase==ORDER.Phase.ENTER else 0
		ledger.append(("%d in" if phase==ORDER.Phase.ENTER else "%d out") % slot)
		writer=-1
		return true

	func move_step(slot: int,_target: Vector3,_distance: float,_tolerance: float) -> ORDER.Motion:
		if writer!=slot:
			return ORDER.Motion.BLOCKED
		moves+=1
		return ORDER.Motion.REACHED

func _initialize() -> void:
	var a := Site.new(-71,3)
	var b := Site.new(72,1)
	var group := ORDER.new()
	var other := ORDER.new()
	if group.start(a,a.epoch)!=ORDER.Result.ENTERING or other.start(b,b.epoch)!=ORDER.Result.ENTERING:
		fail("Two distinct site orders could not claim their own movement simultaneously.")
		return
	for tick in 30:
		var before := a.moves
		group.tick()
		other.tick()
		if a.moves>before+1:
			fail("One order wrote more than one movement in a tick.")
			return
	if group.phase!=ORDER.Phase.HOLD or other.phase!=ORDER.Phase.HOLD or a.ledger!=["0 in","1 in","2 in"] or b.ledger!=["0 in"]:
		fail("Supplied slot count was not preserved for both fake sites.")
		return
	a.valid=false
	var before := a.moves
	if not group.request_return() or group.tick()!=ORDER.Result.UNSAFE or a.moves!=before or a.state!=[2,2,2] or not group.retry():
		fail("Invalidation did not hold the existing occupancy without moving or releasing.")
		return
	a.valid=true
	for tick in 50:
		group.tick()
	if not group.done or group.cancelled or a.ledger!=["0 in","1 in","2 in","2 out","1 out","0 out"] or other.done or b.state!=[2]:
		fail("Restored site did not return in reverse without changing a separate site.")
		return
	var denied := Site.new(73,3)
	var rollback := ORDER.new()
	denied.refuse_slot=1
	rollback.start(denied,denied.epoch)
	for tick in 50:
		rollback.tick()
	if not rollback.done or not rollback.cancelled or denied.state!=[0,0,0] or denied.ledger!=["0 in","0 out"]:
		fail("A refused later slot did not cleanly return the accepted actor.")
		return
	print("Indoor traversal contract verified: independent sites, three slots, blocked epoch, rollback.")
	quit(0)

func fail(message: String) -> void:
	printerr(message)
	quit(1)