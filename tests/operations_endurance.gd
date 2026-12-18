extends SceneTree
## Optional long-duration campaign check, independent of rendering throughput.
## Hold fire to isolate clocks, objective ownership and the persistence boundary.
const HOUR := 3600 * 60

func _initialize() -> void:
	run.call_deferred()

func open_field(snapshot: Dictionary):
	var field = load("res://scenes/tactical/rts_demo.tscn").instantiate()
	var rifle := {"item":"rifle_squad","amount":4,"kind":"infantry"}
	field.campaign = {"snapshot":snapshot,"participants":["a","b"],"waves":{},
		"blue_count":1,"counters":[rifle,rifle.duplicate()]}
	field.map_size = "small"
	field.map_seed = 486
	root.add_child(field)
	field.set_process(false)
	field.set_physics_process(false)
	field.field_control = false
	field.paused = false
	return field

func run() -> void:
	var field = open_field({})
	for u in field.units:
		u.stance = 0
		u.identity = str(u.tactical_id)
	field.units[0].autonomy = 0
	field.objectives.tickets = [0.,0.]
	field.damage.crater(field,Vector3.ZERO)
	var stock: int = field.units[0].kit.rounds()[0]
	for hour in 2:
		for i in HOUR:
			field._step_field(1./60.)
		var snapshot: Dictionary = JSON.parse_string(JSON.stringify(field.snapshot_field()))
		assert(not field.ended and snapshot.step==(hour+1)*HOUR)
		assert(field.ballistics.launched==0 and field.units[0].kit.rounds()[0]==stock)
		print("seconds=",field.time_elapsed," ticks=",field.field_step," ",field.objectives.summary()," save bytes=",JSON.stringify(snapshot).length())
		field.free()
		field = open_field(snapshot)
		assert(field.damage.craters.size()==1 and field.units[0].identity=="1")
	assert(absf(field.time_elapsed-7200.)<.01)
	field.free()
	print("Campaign endurance tests passed.")
	quit()
