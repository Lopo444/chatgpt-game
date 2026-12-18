extends RefCounted
## Existing settlement checks now wait for the actual fixed-step exit.
static func complete(game: GameManager, key: String) -> bool:
	if not game.withdraw(key):
		return false
	var field = game.battle_hosts[key].field
	assert(not field.ended and field.operation.retreat[0])
	field.paused = false
	for i in 5400:
		field._step_field(1./60.)
		if field.ended:
			game.finish_engagement(key)
			return true
	for u in field.units:
		if u.team==0 and u.deployed():
			print("Awaiting exit ",u.tactical_id," ",u.position," ",u.task," goal ",u.move_goal)
	return false
