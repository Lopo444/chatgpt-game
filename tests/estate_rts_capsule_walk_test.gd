extends "res://tests/live_estate_native_controller_test.gd"

const STAGING := preload("res://src/tactical/generation/estate_rts_entry_staging.gd")
const ROUTE_POINTS := preload("res://src/tactical/generation/estate_traversal_points.gd")
const ROUTE_CLEAR := preload("res://src/tactical/generation/structure_traversal_clearance.gd")
const PORTAL := preload("res://src/tactical/generation/structure_portal_lease.gd")
const BINDING := preload("res://src/tactical/generation/structure_capsule_binding.gd")

func exercise(field, _source: Dictionary) -> void:
	for i in 5:
		await physics_frame
	var trial = field.live_cottage
	check(is_instance_valid(trial) and is_instance_valid(trial.shell),"Fitted estate exists")
	if not trial:
		return
	for unit: TacticalUnit in field.units:
		if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
			actor = unit
			break
	check(is_instance_valid(actor),"Ordinary infantry exists")
	if not actor:
		return
	var staging := STAGING.new()
	field.hud.select_all(actor)
	check(not staging.stage(field),"Closed door refuses RTS staging")
	var yard: Vector3 = trial.find_yard(actor)
	check(yard.is_finite(),"Real outdoor staging point")
	if not yard.is_finite():
		return
	# Test-only starting placement. There is no teleport during either walk.
	actor.global_position = yard
	field.hud.select_all(actor)
	toggle(field)
	field.orders.yaw = trial.stock.global_rotation.y
	var front: float = trial.profile_size().z*.5
	var near_door := await drive_live(field,trial,Vector2(0.,-1.),front+1.23,110)
	check(near_door.reached and trial.mobility(actor),"Ordinary controls reach the door interaction zone")
	check(trial.request_door(actor),"Normal estate door action accepted at staging")
	await physics_frame
	trial.mobility(actor)
	await physics_frame
	check(trial._leaves[0].is_open and trial._leaves[1].is_open,"Native estate doorway opened")
	field.orders.leave()
	field.hud.select_all(actor)
	var mask_before_staging := actor.collision_mask
	var pose_before_staging := actor.global_transform
	var realized_room := trial.shell.get_node_or_null("GeneratedEstateFurnishings") as MeshInstance3D
	if STAGING.FLAG in OS.get_cmdline_user_args() and realized_room:
		var previous_plan: Variant = realized_room.get_meta("validated_plan")
		realized_room.set_meta("validated_plan","unregistered")
		check(not staging.stage(field),"Refuses a plausible layout if fitted-room proof is missing")
		realized_room.set_meta("validated_plan",previous_plan)
		var blocker: TacticalUnit
		for unit: TacticalUnit in field.units:
			if unit!=actor and unit.team==0 and unit.kind=="infantry" and unit.deployed():
				blocker = unit
				break
		check(is_instance_valid(blocker),"Second real infantry for movement contention")
		if blocker:
			var from := blocker.global_position
			blocker.global_position = actor.global_position.lerp(trial.stock.to_global(Vector3(0.,.342,front+.13)),.5)
			await physics_frame
			await physics_frame
			check(not staging.stage(field),"Second capsule blocks admission across the staging ramp")
			blocker.global_position = from
			await physics_frame
			await physics_frame
	var ui = preload("res://src/tactical/generation/estate_rts_review_button.gd").install(field)
	check((ui!=null)==(STAGING.FLAG in OS.get_cmdline_user_args()),"Review HUD button only exists under explicit flag")
	if ui:
		ui.action.pressed.emit()
		field.hud.select_group([])
		for i in 3:
			await physics_frame
		check(ui.bridge.ticket.is_empty() and ui.notice.text.begins_with("Entry not staged"),
			"Selection changes between press and physics cannot retarget")
		field.hud.select_all(actor)
		ui.action.pressed.emit()
		check(ui.bridge.ticket.is_empty(),"Pressed signal only queues until physics")
		for i in 3:
			await physics_frame
		check(not ui.bridge.ticket.is_empty() and ui.bridge.ticket.actor_id==actor.tactical_id
			and int(ui.bridge.ticket.geometry_fit)>=2 and ui.notice.text.begins_with("Entry ticket ready") and actor.global_transform==pose_before_staging
			and actor.collision_mask==mask_before_staging and not actor.possessed,
			"Actual review button stages one selected real unit without moving or binding")
		if ui.walk:
			field.paused=false
			ui.walk.pressed.emit()
			for i in 3:
				await physics_frame
			check(not ui.running and not field.has_meta(ui.LOCK),"Walk button refuses a running review")
			review_manager.set_paused(true)
			field.paused=true
			ui.walk.pressed.emit()
			for i in 3:
				await physics_frame
			check(ui.running==actor and field.has_meta(ui.LOCK) and not field.is_physics_processing()
				and not review_manager.save_game(3) and not review_manager.load_game(3),
				"Paused walk owns motion exclusively and blocks actual save/load")
			var return_test := "--estate-review-return-test" in OS.get_cmdline_user_args()
			if return_test:
				var reached_threshold := false
				for i in 260:
					await physics_frame
					var p: Vector3 = trial.stock.to_local(actor.global_position)
					if ui.bridge.phase==1 and p.z<front-.18:
						reached_threshold=true
						break
				check(reached_threshold,"Ingress interrupted after crossing actual doorway, before interior hold")
				ui.return_button.pressed.emit()
				for i in 3:
					await physics_frame
				check(ui.returning and ui.running==actor and ui.bridge.phase==1 and ui.bridge.binding.owns(actor)
					and ui.bridge.portal.is_owned(ui.bridge.ticket.token,actor.tactical_id,actor.get_instance_id())
					and field.has_meta(ui.LOCK) and not review_manager.save_game(3),
					"Cancellation retains exclusive lease, capsule and save lock")
			var complete := false
			for i in 650:
				await physics_frame
				if not ui.running:
					complete=true
					break
			check(complete and ui.saw_inside!=return_test and not trial.overlaps_stock(actor)
				and not field.has_meta(ui.LOCK) and actor.collision_mask==mask_before_staging
				and not actor.get_collision_exceptions().has(trial.stock)
				and ui.notice.text==("Review cancelled safely. Unit returned to start." if return_test else "Review walk complete. Unit returned outside.")
				and (not return_test or actor.global_position.distance_to(ui.start)<.20),
				"Actual UI walks into the fitted estate then restores outside")
			print("Estate paused UI round trip=",complete," interior=",ui.saw_inside," returned early=",return_test)
			ui.free()
			return
		var marker: MeshInstance3D = ui.staging_marker
		var local_marker: Vector3 = trial.stock.to_local(marker.global_position) if is_instance_valid(marker) else Vector3.INF
		check(is_instance_valid(marker) and marker.visible and absf(local_marker.x)<.01
			and is_equal_approx(local_marker.z,front+1.24) and marker.get_child_count()==0,
			"Staging hint marks the certified approach center without a collider")
		ui.action.pressed.emit()
		for i in 3:
			await physics_frame
		check(ui.bridge.ticket.is_empty() and ui.notice.text=="Entry ticket cancelled.",
			"Actual review button cancels staged-only ticket on physics")
		ui.free()
	var staged: bool = staging.stage(field)
	check(staged == (STAGING.FLAG in OS.get_cmdline_user_args()),"Real estate staging flag and selected unpossessed actor")
	if staged:
		check(not staging.stage(field) and not staging.portal.is_owned(staging.ticket.token,actor.tactical_id,actor.get_instance_id()),
			"Ticket cannot duplicate or acquire passage before movement owns it")
		check(staging.cancel() and actor.collision_mask==mask_before_staging and actor.global_transform==pose_before_staging,
			"Cancel staged RTS entry without changing actor, collision or pose")
	var exterior := actor.global_position
	check(not trial.overlaps_stock(actor),"Initial actor stands outside structure clearance")
	check(not actor.possessed,"Traversal actor is not player-possessed")
	var top := NAN
	for node in trial.shell.get_children():
		if node is CollisionShape3D and node.get_meta("role","")=="floor":
			top = node.position.y+node.shape.size.y*.5
	var capsule_node: CollisionShape3D
	for node in actor.get_children():
		if node is CollisionShape3D and node.shape is CapsuleShape3D:
			capsule_node = node
			break
	check(capsule_node!=null and is_finite(top),"Native test uses actual capsule and interior floor datum")
	if not capsule_node or not is_finite(top):
		return
	var size: Vector3 = trial.profile_size()
	var lot := Vector2(trial.stock.position.x,trial.stock.position.z)
	var room := ESTATE.ROOM.furnish(Vector2(size.x,size.z),ESTATE.SEED,lot)
	var rows := ROUTE_POINTS.build(room,"estate-69",size,top,true)
	var path := PackedVector3Array()
	var mask: int = 1|2|4|ESTATE.LAYER
	var space: PhysicsDirectSpaceState3D = trial.shell.get_world_3d().direct_space_state
	var omit: Array[RID] = [actor.get_rid(),trial.stock.get_rid()]
	for row in rows:
		var forward := ROUTE_POINTS.world_route(row.local_route,trial.stock.global_transform)
		if ROUTE_CLEAR.can_traverse(space,forward,capsule_node.shape,capsule_node.position,mask,omit):
			path = forward
			break
	check(path.size()>=2,"Admit a shape-swept floor route only")
	if path.size()<2:
		return
	if staged:
		check(staging.stage(field) and staging.consume(field,actor),"Revalidate and consume physical RTS ticket")
		if staging.phase!=1:
			return
		check(not staging.cancel() and not staging.finish_exit(field,actor)
			and staging.binding.owns(actor),"Committed ticket cannot be cancelled or released early")
		var committed_path: PackedVector3Array = staging.ticket.route.duplicate()
		committed_path.insert(0,exterior)
		var entered_opt := await walk_fixture(committed_path)
		check(entered_opt and trial.overlaps_stock(actor) and staging.finish_inside(actor),
			"Committed unit actually crosses inward and clears the portal")
		if "--estate-serial-pair-test" in OS.get_cmdline_user_args():
			await check_serial_pair(field,trial,staging,committed_path,exterior,mask_before_staging)
			return
		check(not staging.cancel() and staging.begin_exit(field,actor) and not staging.finish_exit(field,actor),
			"Indoor cancellation and ghost exit are refused before crossing out")
		committed_path.reverse()
		committed_path.append(exterior)
		var exited_opt := await walk_fixture(committed_path)
		check(exited_opt and staging.finish_exit(field,actor) and staging.ticket.is_empty()
			and actor.collision_mask==mask_before_staging and not actor.get_collision_exceptions().has(trial.stock),
			"Authorized actual exterior crossing permits cleanup and restores collision")
		print("Estate consumed RTS ticket entered=",entered_opt," exited=",exited_opt)
		return
	var door := PORTAL.new()
	var binding := BINDING.new()
	var id := actor.tactical_id
	var instance := actor.get_instance_id()
	var enter := door.enqueue(id,instance,PORTAL.Direction.ENTER)
	var original_mask := actor.collision_mask
	var original_motion := actor.motion_mode
	check(door.try_acquire(enter,id,instance,true,true),"One entrance lease")
	check(binding.attach(actor,trial.stock,ESTATE.LAYER),"Ground capsule temporarily on fitted collision")
	path.insert(0,exterior)
	var entered := await walk_fixture(path)
	check(entered and trial.overlaps_stock(actor),"Unpossessed capsule walks inside to the certified spot")
	check(door.release(enter,id,instance,true),"Interior endpoint clears the portal")
	var leave := door.enqueue(id,instance,PORTAL.Direction.EXIT)
	check(door.try_acquire(leave,id,instance,true,true),"Exit owns the same portal")
	path.reverse()
	var walked_out: bool = await walk_fixture(path)
	var exited: bool = walked_out and not trial.overlaps_stock(actor)
	check(exited and trial.stock.to_local(actor.global_position).z>size.z*.5,
		"Unpossessed capsule returns across the same threshold without a teleport")
	check(door.release(leave,id,instance,exited),"Exterior endpoint clears portal")
	check(binding.release(actor,exited) and actor.collision_mask==original_mask and actor.motion_mode==original_motion
		and not actor.get_collision_exceptions().has(trial.stock),"Release restores normal actor collision")
	print("Estate RTS capsule fixture entered=",entered," exited=",exited)

## Physical test only. The UI still deliberately moves a single actor.
func check_serial_pair(field, trial, first, first_route: PackedVector3Array,
		exterior: Vector3, original_first_mask: int) -> void:
	var second: TacticalUnit
	for unit: TacticalUnit in field.units:
		if unit!=actor and unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
			second=unit
			break
	check(is_instance_valid(second),"A second real actor is available for serial passage")
	if not second:
		return
	var first_hold: Vector3 = actor.global_position
	var second_mask := second.collision_mask
	# Fixture placement outside before the second ingress. No relocation
	# after either actor starts a ticketed crossing.
	second.global_position=exterior
	await physics_frame
	await physics_frame
	field.hud.select_all(second)
	var following := STAGING.new()
	following.portal=first.portal
	following.protected_holds.append(first.ticket.protected_hold)
	check(following.stage(field) and following.consume(field,second),
		"Second actor acquires the same doorway only after the first is inside")
	if following.phase!=1:
		return
	check(not first.begin_exit(field,actor),"Only one actor can traverse the doorway during second ingress")
	var path: PackedVector3Array = following.ticket.route.duplicate()
	path.insert(0,exterior)
	var entered := await walk_fixture(path,second)
	print("Serial pair ingress diagnostic: entered=",entered," point=",trial.stock.to_local(second.global_position),
		" first_hold=",trial.stock.to_local(first_hold)," route_goal=",trial.stock.to_local(path[-1])," phase=",following.phase)
	check(entered and trial.overlaps_stock(second) and following.finish_inside(second),
		"Second actor walks fully in and releases the shared ingress lease")
	check(actor.global_position.is_equal_approx(first_hold) and trial.overlaps_stock(actor)
		and actor.global_position.distance_to(second.global_position)>1.12,
		"Two actual capsules occupy distinct verified holds simultaneously")
	var yard: Vector3 = trial.find_yard(actor,PackedVector3Array([exterior]),true)
	check(yard.is_finite(),"First exit can clear the doorway to an exterior waiting place")
	if not yard.is_finite() or not first.begin_exit(field,actor):
		check(false,"First actor can leave without routing through the second hold")
		return
	first_route.reverse()
	first_route.append(yard)
	var first_walked := await walk_fixture(first_route)
	check(first_walked and first.finish_exit(field,actor)
		and actor.collision_mask==original_first_mask and not trial.overlaps_stock(actor),
		"First actor walks clear and restores its movement state")
	if not first_walked or not following.begin_exit(field,second):
		check(false,"Second actor can leave after first clears the portal")
		return
	path.reverse()
	var second_walked := await walk_fixture(path,second)
	check(second_walked and following.finish_exit(field,second)
		and second.collision_mask==second_mask and not trial.overlaps_stock(second),
		"Second actor safely exits and restores its original mask")
	print("Estate serial pair: shared lease, two holds, first out=",first_walked," second out=",second_walked)

func walk_fixture(path: PackedVector3Array, pawn: TacticalUnit = null) -> bool:
	var walker := pawn if pawn else actor
	for i in range(1,path.size()):
		var reached := false
		var leg := Vector2(path[i].x-walker.global_position.x,path[i].z-walker.global_position.z).length()
		var frame_budget := clampi(ceili(leg/.04)+25,25,300)
		for step in frame_budget:
			await physics_frame
			var direction := path[i]-walker.global_position
			direction.y = 0.
			if direction.length()<.015:
				reached = true
				break
			var before := walker.global_position
			walker.velocity = direction.limit_length(.04)*60.+Vector3.DOWN*1.5
			walker.move_and_slide()
			if before.distance_to(walker.global_position)>.13:
				return false
		if not reached:
			if walker.get_slide_collision_count()>0:
				var impact := walker.get_slide_collision(0)
				var hit := impact.get_collider() as CollisionObject3D
				var shape := hit.shape_owner_get_owner(hit.shape_find_owner(impact.get_collider_shape_index())) as Node if hit else null
				print("Estate fixture blocked: collider=",hit.name if hit else "(none)",
					" shape=",shape.name if shape else "(none)"," role=",shape.get_meta("role","") if shape else "", " normal=",impact.get_normal(), " waypoint=",i," from=",walker.global_position," to=",path[i])
			return false
	walker.velocity = Vector3.ZERO
	return true
