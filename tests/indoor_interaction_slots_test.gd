extends "res://tests/cottage_walkin_fixture_test.gd"

const SLOTS := preload("res://src/tactical/generation/indoor_interaction_slots.gd")

func run() -> void:
    if "--indoor-slot-diagnostic" not in OS.get_cmdline_user_args():
        print("Indoor slots disabled; no world or slots created.")
        quit(0)
        return
    if "--cottage-walkin-fixture" not in OS.get_cmdline_user_args():
        printerr("Indoor slots require the explicit --cottage-walkin-fixture flag.")
        quit(1)
        return
    slot_contract()
    await super.run()


## Override only the detached end of the accepted-lot test. No live markers,
## navigation, saves or gameplay collider are replaced.
func traverse(source: Dictionary, label: String) -> void:
    await process_frame
    check(not source.is_empty(), "%s accepted source found" % label)
    if source.is_empty():
        return
    var pos_version: Dictionary = source.data
    var fixture := FIXTURE.make(pos_version)
    check(fixture != null, "%s accepts its detached profile" % label)
    if not fixture:
        return
    root.add_child(fixture)
    var fit := FIXTURE.fit_grade(fixture, pos_version, source.survey)
    check(fit, "%s reuses the surveyed floor fit" % label)
    if not fit:
        fixture.free()
        return
    var floor_y: float = fixture.get_node("SurveyApproach").get_meta("threshold_y")
    fixture.free()
    var rows := SLOTS.build(pos_version, String(source.id), floor_y, true)
    check(not rows.is_empty(), "%s real floor plan admits wall interactions" % label)
    check(rows == SLOTS.build(pos_version.duplicate(true), String(source.id), floor_y, true),
        "%s regenerates identical anchors and IDs" % label)
    check(SLOTS.build(pos_version, String(source.id), floor_y).is_empty(),
        "%s ordinary path requires no data" % label)
    var local_room: Rect2 = pos_version.layout.room
    var aisle: Rect2 = pos_version.layout.aisle
    var world_pose := Transform3D(source.basis, Vector3(41., 6., -28.))
    for row in rows:
        check(row.kind == "wall", "%s no synthetic windows from legacy garrison" % label)
        check_slot(row, local_room, aisle, pos_version.layout.props)
        var mapped := SLOTS.to_world(row, world_pose)
        check((world_pose.affine_inverse() * mapped.hold).is_equal_approx(row.hold),
            "%s accepted building rotation preserves local anchors" % label)
        check(mapped.facing.is_equal_approx((source.basis * row.facing).normalized()),
            "%s accepted building yaw rotates the facing vector" % label)
    var state := SLOTS.new(rows)
    state.apply_state(true)
    check(state.rank(Vector3.ZERO, "window").is_empty(),
        "%s no window if not authored" % label)
    print("%s %s: %s clear wall slots, no inferred windows" % [label, source.id, rows.size()])


func check_slot(row: Dictionary, room: Rect2, aisle: Rect2, furniture: Array) -> void:
    var hold := Vector2(row.hold.x, row.hold.z)
    var approach := Vector2(row.approach.x, row.approach.z)
    check(room.grow(-SLOTS.INSET).has_point(hold) and room.grow(-SLOTS.INSET).has_point(approach),
        "Capsule-clear anchors stay in the room")
    check(not aisle.grow(SLOTS.INSET).has_point(hold), "Hold leaves the central entry aisle open")
    for step in 9:
        var point := approach.lerp(hold, float(step) / 8.)
        for item in furniture:
            var rect: Rect2 = item.bounds
            check(not rect.grow(SLOTS.INSET).has_point(point), "No furniture on final approach")


func slot_contract() -> void:
    var plan := FIXTURE.profile(12, "fixture lot", Vector3(7., 4., 7.), 0., .01)
    plan.layout.props = []
    var west := {"id": "west one", "edge": "left", "along": 0., "width": 1.1, "sill": .85, "head": 1.9}
    var east := {"id": "east two", "edge": "right", "along": 0., "width": 1.1, "sill": .82, "head": 1.9}
    var cross_door := {"id": "front", "edge": "front", "along": 0., "width": 1.1, "sill": .85, "head": 1.9}
    var bad := {"id": "bad", "edge": "left", "along": INF, "width": 1.1, "sill": .85, "head": 1.9}
    var rows := SLOTS.build(plan, "lot/012", .04, true, [west, east, cross_door, bad])
    var swapped := SLOTS.build(plan.duplicate(true), "lot/012", .04, true, [bad, cross_door, east, west])
    check(rows == swapped, "Reordering inputs never changes generated IDs or row order")
    var window_rows := rows.filter(func(row: Dictionary) -> bool: return row.kind == "window")
    check(window_rows.size() == 2, "Two explicit openings only; exclude doorway overlap and non-finite data")
    if window_rows.size() != 2:
        return
    check(SLOTS.build(plan, "lot/012", .04, true, [west, west]).filter(
        func(row: Dictionary) -> bool: return row.kind == "window").is_empty(), "Reject duplicate opening IDs")
    var blocked_plan := plan.duplicate(true)
    blocked_plan.layout.props = [{"bounds": Rect2(-2.76, -.25, .36, .5)}]
    var clear_rows := SLOTS.build(blocked_plan, "lot/012", .04, true, [west, east])
    check(clear_rows.filter(func(row: Dictionary) -> bool: return row.opening == west.id).is_empty(),
        "An obstructed furniture approach excludes the west slot before ranking")
    check(clear_rows.filter(func(row: Dictionary) -> bool: return row.opening == east.id).size() == 1,
        "A local obstruction cannot invalidate the opposite aperture")
    var bad_layout := plan.duplicate(true)
    bad_layout.layout.props = [{"bounds": Rect2(30., 0., 1., 1.)}]
    check(SLOTS.build(bad_layout, "lot/012", .04, true).is_empty(), "Reject out-of-room furniture geometry")
    var state := SLOTS.new(rows)
    check(state.rank(Vector3.ZERO).is_empty(), "Fail closed before synchronized state")
    state.apply_state(true)
    check(state.rank(Vector3.ZERO, "window").is_empty(),
        "Explicit physical opening still unavailable without current availability")
    state.apply_state(true, {west.id: true, east.id: true})
    var central := state.rank(Vector3.ZERO, "window")
    check(central.size() == 2 and central[0].id < central[1].id, "Tie broken deterministically by stable ID")
    var clicked := state.rank(Vector3(-3.5, 1.5, 0.), "window")
    check(clicked.size() == 2 and clicked[0].opening == west.id, "Nearest local opening selected")
    if clicked.size() != 2:
        return
    var w: Dictionary = clicked[0]
    var e: Dictionary = clicked[1]
    check(state.reserve(w.id, "unit-a") and not state.reserve(w.id, "unit-b"),
        "One unit per slot, no silent steal")
    check(state.rank(Vector3.ZERO, "window", "unit-b").size() == 1, "Busy slot hidden to other units")
    check(state.reserve(e.id, "unit-a") and state.claimed(w.id).is_empty(),
        "Adjacent interaction change releases earlier claim")
    state.apply_state(true, {west.id: true, east.id: false})
    check(state.claimed(e.id).is_empty() and not state.reserve(e.id, "unit-a"),
        "Closing a window revokes its claim, even for the previous owner")
    check(state.reserve(w.id, "unit-a"), "Unaffected opening remains available")
    state.apply_state(false)
    check(state.rank(Vector3.ZERO).is_empty() and state.claimed(w.id).is_empty(), "Destroyed site revokes all claims")
    var proof_pose := Transform3D(Basis(Vector3.UP, .79), Vector3(8., 3., -12.))
    var mapped := SLOTS.to_world(w, proof_pose)
    check((proof_pose.affine_inverse() * mapped.approach).is_equal_approx(w.approach)
        and (proof_pose.affine_inverse() * mapped.view_target).is_equal_approx(w.view_target),
        "Approach and non-traversal view marker both rotate correctly")
    var near_wall := {"id": "west overlap", "edge": "left", "along": -1.847, "width": .85, "sill": .85, "head": 1.9}
    var overlap_rows := SLOTS.build(plan, "lot/012", .04, true, [near_wall])
    var overlap_state := SLOTS.new(overlap_rows)
    overlap_state.apply_state(true, {near_wall.id: true})
    var overlap_windows := overlap_state.rank(Vector3.ZERO, "window")
    var wall_candidates := overlap_state.rank(Vector3(-3.5, .04, -1.847), "wall")
    check(not overlap_windows.is_empty() and not wall_candidates.is_empty(), "Wall/opening overlap witness available")
    if not overlap_windows.is_empty() and not wall_candidates.is_empty():
        check(overlap_state.reserve(overlap_windows[0].id, "unit-a")
            and not overlap_state.reserve(wall_candidates[0].id, "unit-b"),
            "A different slot ID still cannot book overlapping capsule space")
        overlap_state.release("unit-a")
        check(overlap_state.reserve(wall_candidates[0].id, "unit-b"),
            "Releasing the reserved volume allows a different slot")

    print("Explicit aperture, clearance, ranking, rotation and reservation contract checked.")
