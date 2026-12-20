extends SceneTree

const Portal = preload("res://src/tactical/generation/structure_portal_lease.gd")

func _initialize() -> void:
	var door := Portal.new()
	var a := door.enqueue(1,11,Portal.Direction.ENTER)
	var b := door.enqueue(2,22,Portal.Direction.ENTER)
	var e := door.enqueue(3,33,Portal.Direction.EXIT)
	var checks := [
		a>0 and b>a and e>b,
		door.enqueue(1,11,Portal.Direction.ENTER)==a,
		door.enqueue(1,111,Portal.Direction.ENTER)==0,
		not door.try_acquire(a,1,11,true,true),
		not door.try_acquire(e,3,33,true,false),
		door.try_acquire(e,3,33,true,true),
		door.is_owned(e,3,33),
		not door.release(e,3,33,false),
		not door.release(e,3,330,true),
		not door.try_acquire(a,1,11,true,true),
		door.release(e,3,33,true),
		not door.try_acquire(b,2,22,true,true),
		door.try_acquire(a,1,11,true,true),
		door.release(a,1,11,true),
		door.try_acquire(b,2,22,true,true),
		not door.release(a,1,11,true)]
	var waiting: Array[int] = []
	for actor in range(4,43):
		waiting.append(door.enqueue(actor,actor+40,Portal.Direction.ENTER))
	checks.append(waiting.all(func(token: int) -> bool: return token>0))
	door.retire()
	checks.append(door.is_owned(b,2,22))
	checks.append(not door.try_acquire(waiting[0],4,44,true,true))
	checks.append(not door.release(waiting[0],4,44,true))
	checks.append(door.release(b,2,22,true))
	checks.append(door.enqueue(4,44,Portal.Direction.ENTER)==0)
	var failures := checks.count(false)
	print("Structure portal lease checks=",checks.size()," failures=",failures)
	if failures:
		printerr(checks)
	quit(int(failures>0))
