extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const ARM := preload("res://src/tactical/arm_view.gd")
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("RIG ",label)

func set_phase(view, u, p: float) -> void:
	u.kit.remaining = 0. if p<=0. else u.kit.rule().reload*(1.-p)
	view.update_pose(u,1./60.)

func run() -> void:
	root.size=Vector2i(1920,1080)
	var f=FIELD.instantiate()
	f.map_seed=81214
	f.map_size="local"
	root.add_child(f)
	f.set_process(false)
	f.set_physics_process(false)
	await physics_frame
	if not ARM.available():
		check(false,"detailed rig unavailable")
		quit(2)
		return
	var u: TacticalUnit=f.units.filter(func(actor): return actor.team==0 and actor.kind=="infantry" and actor.deployed())[0]
	f.hud.select_group([u])
	f.direct.focused=true
	f.orders.toggle()
	var view=f.orders.view
	if not (view is ARM):
		check(false,"normal possession did not select detailed rig")
		quit(2)
		return
	for weapon_slot: int in [0,1]:
		f.direct.select_slot(weapon_slot+1)
		set_phase(view,u,0.)
		var key: String=view.family.magazine[0]
		check(view.family.source==("rifle" if weapon_slot==0 else "pistol"),"wrong model for slot")
		var seated: MeshInstance3D = view.parts[key]
		var spare: MeshInstance3D = view.replacement[key]
		var hand: MeshInstance3D = view.parts.Left
		check(seated.visible and not spare.visible and not view.pouch.visible,"idle ghosts")
		set_phase(view,u,.24)
		check(seated.visible and not spare.visible and seated.position.length()>.035,"initial prop extraction missing")
		set_phase(view,u,.40)
		check(not seated.visible and spare.visible and view.pouch.visible,"spare isn't in pouch before pickup")
		var margin: Rect2 = f.get_viewport().get_visible_rect()
		var camera: Camera3D = f.camera
		set_phase(view,u,.50)
		var bounds := hand.get_aabb()
		var grip := bounds.get_center()
		grip.y += bounds.size.y*.12
		grip.z = bounds.position.z+bounds.size.z*.19
		var palm: Vector3 = hand.to_global(grip)
		var mouth: Vector3 = view.pouch.to_global(Vector3(0.,.020,0.))
		var mesh_center: Vector3=spare.to_global(spare.get_aabb().get_center())
		var screen := camera.unproject_position(mouth)
		check(palm.distance_to(mouth)<.045 and mesh_center.distance_to(mouth)<.004 and not camera.is_position_behind(mouth) and margin.has_point(screen),"hand or pouch isn't in the pickup frame")
		var offset: Vector3=view.global_basis.inverse()*(palm-mesh_center)
		var hold: Vector3=spare.position
		view.update_pose(u,0.)
		check(spare.position.is_equal_approx(hold),"zero-delta view did not freeze pickup")
		var first: Vector3=spare.position
		set_phase(view,u,.64)
		check(not seated.visible and spare.visible and spare.position.distance_to(first)>.08 and (view.global_basis.inverse()*(hand.to_global(grip)-spare.to_global(spare.get_aabb().get_center()))).distance_to(offset)<.004,"fresh prop did not travel with hand")
		set_phase(view,u,.799)
		check(spare.visible and spare.position.length()<.002,"fresh prop does not align before seat")
		set_phase(view,u,.81)
		check(seated.visible and not spare.visible and seated.position.is_zero_approx(),"prop seat did not resolve to original mesh")
		set_phase(view,u,.52)
		set_phase(view,u,0.)
		check(seated.visible and not spare.visible and not view.pouch.visible,"cancel left stale props")
		print("RIG ",view.family.source," pickup_px=",screen)
	f.orders.leave()
	check(f.orders.actor==null,"leaving possession did not release its staged view")
	f.free()
	print("RIG errors=",failures)
	quit(int(failures!=0))