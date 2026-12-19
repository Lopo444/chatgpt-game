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
	assert(not HQ.attach(s,"usa",[a,"formation_fra_line"],y) and s.formations[a].hq==x)
	assert(not HQ.attach(s,"usa",[army],x) and not HQ.attach(s,"usa",[x],x))
	assert(HQ.attach(s,"usa",[a],army)) # Omitted echelons are legal.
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
	# Pre-extension format 8 has no reserve or objective fields.
	assert(not HQ.reserved(restored,a) and HQ.authority(restored,a)=="")
	var theater := HQ.create(s,"usa",7)
	var group := HQ.create(s,"usa",6)
	var corps := HQ.create(s,"usa",5)
	var brigade := HQ.create(s,"usa",4)
	assert(HQ.attach(s,"usa",[brigade,group],theater))
	assert(HQ.attach(s,"usa",[army],group) and HQ.attach(s,"usa",[corps],army))
	assert(HQ.attach(s,"usa",[d],corps) and HQ.attach(s,"usa",[x],brigade))
	assert(not HQ.attach(s,"usa",[theater],brigade))
	var line := "formation_usa_line"
	var mobile := "formation_usa_mobile"
	var home := Vector2(-121.49,38.58)
	var goal := Vector2(-121.1,38.6)
	assert(game.order_formation(line,home) and game.order_formation(mobile,home))
	assert(HQ.attach(s,"usa",[line,mobile],brigade))
	var original := HQ.strength(s,[a,line,mobile])
	assert(HQ.strength(s,[theater,brigade,line])==original)
	assert(HQ.set_reserve(s,[mobile],true) and HQ.attach(s,"usa",[mobile],theater))
	assert(not HQ.set_reserve(s,[mobile,"formation_fra_line"],false))
	assert(HQ.reserved(s,mobile) and HQ.strength(s,[theater]).ready==1)
	assert(HQ.assign(game,theater,"Move",goal))
	assert(not HQ.assign(game,theater,"Move",Vector2.ZERO))
	assert(HQ.assign(game,brigade,"Hold") and HQ.dispatch(game,theater)==0)
	assert(HQ.assign(game,brigade,"Inherit") and HQ.dispatch(game,theater)==1)
	assert(s.formations[line].target and not s.formations[mobile].target and not s.formations[a].origin)
	var route: Dictionary = s.formations[line].duplicate(true)
	assert(HQ.assign(game,theater,"Move",home) and HQ.dispatch(game,theater)==0)
	assert(s.formations[line]==route and HQ.strength(s,[theater]).equipment==original.equipment)
	assert(HQ.assign(game,army,"Reserve") and HQ.reserved(s,a))
	assert(HQ.assign(game,brigade,"Defend",goal))
	assert(restored.from_dictionary(s.to_dictionary(),8))
	assert(restored.commands[brigade].objective.point.territory_id=="region_usa_california")
	assert(HQ.reserved(restored,mobile) and restored.formations[mobile].hq==theater)
	assert(HQ.strength(restored,[theater]).people==original.people)
	for mutation in [{"hq":"missing"},{"reserve":1},{"hq":theater}]:
		bad = s.to_dictionary()
		if mutation.get("hq")==theater:
			bad.formations.formation_fra_line.hq = theater
		else:
			bad.formations[mobile].merge(mutation,true)
		assert(not GameState.is_valid_state_dictionary(bad,8))
	bad = s.to_dictionary()
	bad.commands[brigade].objective.point.territory_id = "missing"
	assert(not GameState.is_valid_state_dictionary(bad,8))
	game.free()
	print("Command tests passed.")
	quit()
