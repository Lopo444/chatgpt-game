extends SceneTree

const ADAPTER := preload("res://src/tactical/generation/indoor_interaction_adapter.gd")
const SLOTS := preload("res://src/tactical/generation/indoor_interaction_slots.gd")
const FIXTURE := preload("res://src/tactical/generation/cottage_walkin_fixture.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()


func check(ok: bool, reason: String) -> void:
    if not ok:
        failures += 1
        printerr(reason)


func run() -> void:
    if not "--indoor-input-diagnostic" in OS.get_cmdline_user_args():
        print("Indoor input diagnostic disabled; no camera, pawn, or marker created.")
        quit(0)
        return
    root.size = Vector2i(960, 540)
    var profile := FIXTURE.profile(42, "input-lot", Vector3(7., 4., 7.), 0., .03)
    profile.layout.props = []
    var west := {"id":"west", "edge":"left", "along":0., "width":1.1, "sill":.82, "head":1.98}
    var east := {"id":"east", "edge":"right", "along":0., "width":1.1, "sill":.82, "head":1.98}
    var rows := SLOTS.build(profile, "input-lot", .04, true, [west, east])
    var west_slot := find_row(rows, "west")
    var east_slot := find_row(rows, "east")
    var wall_slot := closest_wall(rows, Vector3(-2., 0., -1.85))
    if west_slot.is_empty() or east_slot.is_empty() or wall_slot.is_empty():
        printerr("Expected detached slot witnesses")
        quit(1)
        return
    var adapter := ADAPTER.new()
    root.add_child(adapter)
    adapter.position = Vector3(7., 1., -10.)
    adapter.rotation.y = .81
    var pawn := Node3D.new()
    pawn.position = Vector3(0., .04, 1.5)
    adapter.add_child(pawn)
    check(not adapter.track("unit-a", pawn), "Disabled adapter cannot track the pawn")
    adapter.configure(rows, true)
    var other := Node3D.new()
    other.position = Vector3(0., .04, 1.6)
    adapter.add_child(other)
    check(adapter.track("unit-a", pawn) and adapter.track("unit-b", other), "Track two diagnostic pawns")
    check(not adapter.track("unit-a", other), "Do not replace a living pawn's identity")
    var origin := pawn.global_position
    var camera := Camera3D.new()
    root.add_child(camera)
    camera.make_current()
    camera.global_position = adapter.to_global(Vector3(.8, 1.55, .17))
    var pick: Vector3 = adapter.to_global(west_slot.view_target)
    camera.look_at(pick)
    await process_frame
    await physics_frame
    var event := click_at(camera, pick)
    check(root.get_visible_rect().has_point(event.position), "Actual Camera3D projected click inside viewport")
    check(adapter.accept_click("unit-a", camera, event).is_empty(),
        "Stale authored window marker cannot preview until opening state confirms it")
    adapter.apply_site_state(true, {"west": true, "east": true})
    var released_event := click_at(camera, pick)
    released_event.pressed = false
    check(adapter.accept_click("unit-a", camera, released_event).is_empty(), "Button release is ignored")
    var wrong := click_at(camera, pick)
    wrong.button_index = MOUSE_BUTTON_LEFT
    check(adapter.accept_click("unit-a", camera, wrong).is_empty(), "Non-right click ignored")
    check(adapter.accept_click("unit-a", camera, event) == west_slot.id,
        "Right click projected through a rotated camera and building selects the opening")
    var first_token: int = adapter.status("unit-a").get("token", -1)
    check(first_token > 0 and adapter.status("unit-a").get("phase", "") == "pending",
        "Click creates a non-reserving preview")
    var indicator := adapter.marker("unit-a")
    check(indicator != null and indicator.global_position.is_equal_approx(pick)
        and indicator.material_override.albedo_color == ADAPTER.PREVIEW_COLOR,
        "Preview marker appears at the projected physical opening")
    check(adapter.accept_click("unit-a", camera, event) == west_slot.id and
        adapter.status("unit-a").get("token", 0) == first_token and adapter.marker("unit-a") == indicator,
        "Duplicate mouse requests keep token and visual idempotent")
    check(adapter.request("unit-b", west_slot.id), "Agent request uses same preview path without owning")
    var b_preview: int = adapter.status("unit-b").get("token", -1)
    check(adapter.request("unit-a", east_slot.id), "Pending request may be replaced by a different target")
    var new_token: int = adapter.status("unit-a").get("token", -1)
    check(new_token != first_token and not adapter.cancel("unit-a", first_token)
        and not adapter.commit("unit-a", first_token), "Delayed cancel or commit cannot affect newer token")
    check(adapter.commit("unit-a", new_token) and adapter.commit("unit-a", new_token)
        and adapter.status("unit-a").get("phase", "") == "reserved"
        and adapter.marker("unit-a").material_override.albedo_color == ADAPTER.BOOKED_COLOR,
        "Valid explicit claim updates marker and retry is idempotent")
    check(not adapter.request("unit-a", west_slot.id)
        and adapter.status("unit-a").get("slot", "") == east_slot.id,
        "A committed pawn cannot be preempted or moved by another selection request")
    check(not adapter.request("unit-b", east_slot.id), "Other pawn cannot replace a committed owner")
    check(adapter.cancel("unit-b", b_preview) and adapter.status("unit-a").get("phase", "") == "reserved",
        "Cancelling another subject's pending preview keeps committed ownership")
    check(pawn.global_position.is_equal_approx(origin), "Selection and booking never move the pawn")

    check(adapter.cancel("unit-a", new_token) and adapter.marker("unit-a") == null,
        "Explicit matching cancellation releases committed marker")
    # One actual solid body across the optical path. State deliberately still says open.
    var blocker := block(adapter, (camera.global_position + pick) * .5)
    await physics_frame
    await physics_frame
    check(adapter.accept_click("unit-a", camera, event).is_empty(),
        "Physics ray refuses an occluded but still authored and nominally open aperture")
    blocker.free()
    await physics_frame
    check(adapter.accept_click("unit-a", camera, event) == west_slot.id, "Cleared ray can pick again")
    var restored_token: int = adapter.status("unit-a").get("token", -1)
    check(adapter.request("unit-b", west_slot.id), "Two pawns may preview the same available slot")
    var losing_token: int = adapter.status("unit-b").get("token", -1)
    check(adapter.commit("unit-a", restored_token), "First pawn owns west after optical verification")
    check(adapter.status("unit-b").is_empty() and adapter.marker("unit-b") == null
        and not adapter.commit("unit-b", losing_token) and not adapter.cancel("unit-b", losing_token),
        "Commit cancels competing preview without allowing stale cancel or commit")
    check(not adapter.request("unit-b", west_slot.id)
        and adapter.status("unit-a").get("phase", "") == "reserved",
        "Occupied slot cannot receive duplicate claims")
    adapter.apply_site_state(true, {"west":false, "east":true})
    check(adapter.status("unit-a").is_empty() and adapter.marker("unit-a") == null,
        "Closing live aperture invalidates a committed claim")
    check(adapter.accept_click("unit-a", camera, event).is_empty(), "Closed aperture no longer pickable")

    var wall_world: Vector3 = adapter.to_global(wall_slot.hold + Vector3.UP * ADAPTER.PICK_HEIGHT)
    camera.look_at(wall_world)
    await process_frame
    var wall_event := click_at(camera, wall_world)
    check(adapter.accept_click("unit-a", camera, wall_event) == wall_slot.id,
        "Projected right click can select a wall slot")
    check(adapter.request("unit-b", east_slot.id), "Second pawn previews a different valid aperture")
    var pending_token: int = adapter.status("unit-b").get("token", -1)
    other.free()
    check(adapter.status("unit-b").is_empty() and adapter.marker("unit-b") == null
        and not adapter.commit("unit-b", pending_token), "Removed unit cancels its pending request deterministically")
    adapter.apply_site_state(false)
    check(adapter.status("unit-a").is_empty() and adapter.marker("unit-a") == null
        and not adapter.request("unit-a", east_slot.id), "Destroyed building clears previews and disallows new requests")
    check(pawn.global_position.is_equal_approx(origin), "No test path teleports or steers a pawn")
    camera.free()
    adapter.free()
    print("Indoor right-click projection, ray occlusion, idempotent subject-scoped requests, markers, and cancellation: %s failures" % failures)
    quit(1 if failures else 0)


func find_row(rows: Array[Dictionary], opening_id: String) -> Dictionary:
    for row in rows:
        if row.opening == opening_id:
            return row
    return {}


func closest_wall(rows: Array[Dictionary], desired: Vector3) -> Dictionary:
    var registry := SLOTS.new(rows)
    registry.apply_state(true)
    var order := registry.rank(desired, "wall")
    return {} if order.is_empty() else order.front()


func click_at(camera: Camera3D, world: Vector3) -> InputEventMouseButton:
    var event := InputEventMouseButton.new()
    event.button_index = MOUSE_BUTTON_RIGHT
    event.pressed = true
    event.position = camera.unproject_position(world)
    return event


func block(parent: Node3D, position: Vector3) -> StaticBody3D:
    var wall := StaticBody3D.new()
    var collider := CollisionShape3D.new()
    var box := BoxShape3D.new()
    box.size = Vector3(.8, 1., 1.)
    collider.shape = box
    wall.add_child(collider)
    parent.add_child(wall)
    wall.global_position = position
    return wall
