extends SceneTree
const HQ = GameState.Command
const M = GameState.Mobilization

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var game := GameManager.new()
	root.add_child(game)
	game.start_new_game("usa")
	var s := game.game_state
	var a := M.create(s,"platoon")
	var b := M.create(s,"platoon")
	var x := HQ.create(s,"usa",1)
	var y := HQ.create(s,"usa",1)
	var d := HQ.create(s,"usa",2)
	var army := HQ.create(s,"usa",3)
	assert(HQ.attach(s,"usa",[a,b],x))
	assert(HQ.attach(s,"usa",[x,y],d) and HQ.attach(s,"usa",[d],army))
	assert(HQ.rename(s,army,"West") and HQ.leaves(s,army)==[a,b])
	assert(not HQ.attach(s,"usa",[a,"formation_fra_line"],y) and not HQ.attach(s,"usa",[a],army))
	assert(HQ.attach(s,"usa",[a],y) and HQ.attach(s,"usa",[b],""))
	var before: Dictionary = s.formations[a].duplicate(true)
	assert(M.reorganize(s,a,"split"))
	var other: String = s.formations.keys().back()
	assert(s.formations[other].hq==y and M.reorganize(s,a,"merge",other))
	assert(s.formations[a]==before)
	var restored := GameState.new()
	assert(restored.from_dictionary(s.to_dictionary(),8) and HQ.leaves(restored,army)==[a])
	var bad := s.to_dictionary()
	bad.commands[d].hq = x
	assert(not GameState.is_valid_state_dictionary(bad,8))
	game.free()
	print("Command tests passed.")
	quit()
