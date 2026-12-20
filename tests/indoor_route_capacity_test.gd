extends SceneTree
const Plan := preload("res://src/tactical/generation/indoor_route_capacity.gd")

func row(id: String, points: Array[Vector2]) -> Dictionary:
	return {"id":id,"route":PackedVector2Array(points)}

func _initialize() -> void:
	var plan := Plan.new()
	var a := row("a", [Vector2(0,4),Vector2(0,0),Vector2(-2,0)])
	var b := row("b", [Vector2(0,4),Vector2(0,0),Vector2(2,0)])
	var too_close := row("same_space", [Vector2(0,4),Vector2(0,0),Vector2(-2,.3)])
	var blocks_a := row("blocks_a", [Vector2(0,4),Vector2(0,0),Vector2(-.7,0)])
	var crosses_a := row("crosses_a", [Vector2(0,4),Vector2(0,0),Vector2(-4,0)])
	var checks := [plan.plan(1,[b,a],.55).id=="a", plan.size()==0]
	checks.append(plan.reserve(1,[b,a],.55).id=="a")
	checks.append(plan.plan(1,[b],.55).is_empty())
	checks.append(plan.plan(2,[too_close],.55).is_empty())
	checks.append(plan.plan(2,[blocks_a],.55).is_empty())
	checks.append(plan.plan(2,[crosses_a],.55).is_empty())
	checks.append(plan.reserve(2,[b],.55).id=="b" and plan.size()==2)
	checks.append(plan.reserve(3,[a,b],.55).is_empty())
	checks.append(plan.release(1) and not plan.release(1))
	checks.append(plan.reserve(3,[a,b],.55).id=="a" and plan.size()==2)
	var expanded := Plan.new()
	for i in 36:
		var z := float(i)*2.
		var slot := row(str(i),[Vector2(0,80.),Vector2(0,z),Vector2(2,z)])
		checks.append(not expanded.reserve(i+1,[slot],.55).is_empty())
	checks.append(expanded.size()==36)
	var stable_group := Plan.new()
	var requests: Array[Dictionary] = [
		{"actor_id":12,"radius":.55,"routes":[b,a]},
		{"actor_id":4,"radius":.55,"routes":[a,b]},
		{"actor_id":55,"radius":.55,"routes":[a,b]}]
	var reserved := stable_group.reserve_group(requests)
	checks.append(reserved.assigned.keys()==[4,12] and reserved.waiting==PackedInt64Array([55]))
	checks.append(reserved.assigned[4].id=="a" and reserved.assigned[12].id=="b")
	var reverse_group := Plan.new()
	requests.reverse()
	checks.append(reverse_group.reserve_group(requests)==reserved)
	checks.append(stable_group.reserve_group([requests[0],requests[0]]).is_empty() and stable_group.size()==2)
	checks.append(stable_group.release(4) and stable_group.reserve_group([requests[0]]).assigned.has(55))
	var failures := checks.count(false)
	print("Indoor route capacity checks=",checks.size()," failures=",failures)
	if failures:
		printerr(checks)
	quit(int(failures>0))
