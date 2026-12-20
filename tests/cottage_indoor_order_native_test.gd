extends "res://tests/live_grade_c_cottage_test.gd"

const ORDER := preload("res://src/tactical/generation/indoor_traversal_order.gd")
const SERVICE := preload("res://src/tactical/generation/cottage_indoor_order_service.gd")

func exercise(field, _source: Dictionary) -> void:
	for i in 5:
		await physics_frame
	var trial = field.live_cottage
	check(is_instance_valid(trial) and trial.stock.name==LIVE.NAME and trial.shell.get_meta("grade_c_furniture_collision",false),"Exact furnished cottage is present")
	if not trial:
		return
	for infantry: TacticalUnit in field.units:
		if infantry.team==0 and infantry.deployed() and infantry.kind=="infantry" and infantry.shelter<0:
			actor=infantry
			break
	check(is_instance_valid(actor),"Existing deployed capsule available")
	if not actor:
		return
	var front := LIVE.LOT.z*.5
	var location: Vector3 = trial.stock.to_global(Vector3(0.,0.,front+1.65))
	location.y=field.terrain_height_at(location)+.08
	var original_mask := actor.collision_mask
	actor.global_position=location
	field.hud.select_all(actor)
	toggle(field)
	check(trial.mobility(actor) and trial.request_door(actor),"Normal door action available for closed-door control")
	await physics_frame
	trial.mobility(actor)
	await physics_frame
	field.orders.leave()
	var service := SERVICE.new(field,actor)
	var order := ORDER.new()
	var epoch: int = trial.get_instance_id()
	check(not trial.fitted_leaf.is_open and order.start(service,epoch)==ORDER.Result.REFUSED and not service.binding.owns(actor),
		"Closed cottage door refuses the shared order without binding")
	field.hud.select_all(actor)
	toggle(field)
	check(trial.mobility(actor) and trial.request_door(actor),"Normal door action reopens")
	await physics_frame
	trial.mobility(actor)
	await physics_frame
	field.orders.leave()
	var before := actor.global_position
	var start_result := order.start(service,epoch)
	check(start_result==ORDER.Result.ENTERING,"Shared order admits a real cottage capsule")
	if start_result!=ORDER.Result.ENTERING:
		print("Cottage start refused: result=",start_result," local=",trial.stock.to_local(actor.global_position)," open=",trial.fitted_leaf.is_open)
		return
	var max_step := 0.
	var cancel := "--cottage-order-cancel-test" in OS.get_cmdline_user_args()
	var returned := false
	for i in 1450:
		await physics_frame
		if not returned and ((cancel and trial.overlaps_stock(actor) and order.phase==ORDER.Phase.ENTER)
				or (not cancel and order.phase==ORDER.Phase.HOLD)):
			returned=order.request_return()
		var prev := actor.global_position
		var result := order.tick()
		max_step=maxf(max_step,prev.distance_to(actor.global_position))
		if order.done or order.blocked:
			print("Cottage order terminal result=",result," waypoint=",order.waypoint," local=",trial.stock.to_local(actor.global_position))
			break
	check(returned and order.done and order.cancelled==cancel and max_step<.14 and not trial.overlaps_stock(actor)
		and actor.global_position.distance_to(before)<.26 and actor.collision_mask==original_mask
		and not actor.get_collision_exceptions().has(trial.stock) and service.token==0,
		"Real cottage returns continuously, clears the doorway and restores original collision")
	if not failed:
		print("Cottage indoor order verified: GeneratedBuilding_70, cancelled=",cancel," max_step=",max_step)