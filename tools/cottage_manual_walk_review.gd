extends "res://tests/cottage_grade_c_walk_review.gd"
## Explicit disposable viewer. Existing no-focus proving-ground script is capture-only.

var review_field
var status: Label
var armed := false
var running := true
var headless_witness := false
var passive_native := false
var front_limit := 0.
var shell_yaw := 0.

func run() -> void:
    var args := OS.get_cmdline_user_args()
    if "--cottage-manual-review-v1" not in args:
        print("Cottage manual viewer disabled; no field or input installed.")
        quit(0)
        return
    var headless := DisplayServer.get_name()=="headless"
    headless_witness = "--scripted-os-independent-check" in args and headless
    if not headless_witness and not native_preflight():
        printerr("Manual cottage viewer refused: use the explicit right-display launcher; capture uses the separate proving ground.")
        quit(2)
        return
    passive_native = "--passive-native-smoke" in args
    if "--capture" in args or ("--scripted-os-independent-check" in args and (not headless or passive_native)):
        printerr("Capture and manual cottage review are mutually exclusive.")
        quit(2)
        return
    if not FileAccess.file_exists(ART.GLB) or FileAccess.get_sha256(ART.GLB)!=ART.DIGEST:
        printerr("Pinned Grade C art unavailable; no substitute loaded.")
        quit(2)
        return
    OS.set_environment("FIELD_PORTABLE","1")
    focus_contract()
    if headless_witness:
        guard_contract()
    await campaign_case()
    check(has_art,"Manual review constructed the approved art and solid world")
    if is_instance_valid(review_field):
        review_field.free()
    print("Manual cottage viewer failures: ",int(failed)," scripted=",headless_witness)
    quit(int(failed))

func startup_allowed(is_headless: bool, marked: bool, configured: bool, engine_no_focus: bool,
        native_no_focus: bool, is_focused: bool, bounded_right: bool) -> bool:
    return not is_headless and marked and configured and engine_no_focus and native_no_focus         and not is_focused and bounded_right

func guard_contract() -> void:
    check(startup_allowed(false,true,true,true,true,false,true),"Valid no-focus side window preflight")
    check(not startup_allowed(true,true,true,true,true,false,true)
        and not startup_allowed(false,false,true,true,true,false,true)
        and not startup_allowed(false,true,false,true,true,false,true)
        and not startup_allowed(false,true,true,false,true,false,true)
        and not startup_allowed(false,true,true,true,false,false,true)
        and not startup_allowed(false,true,true,true,true,true,true)
        and not startup_allowed(false,true,true,true,true,false,false),
        "Every missing startup condition denies manual input")
    var right := Rect2i(1920,0,1920,1040)
    var center := Rect2i(0,0,1920,1040)
    var side_window := Rect2i(1980,60,720,480)
    check(verified_right_bounds(1920,right,side_window)
        and not verified_right_bounds(1920,center,side_window)
        and not verified_right_bounds(1920,right,Rect2i(1900,60,720,480))
        and not verified_right_bounds(1920,right,Rect2i(3600,60,720,480))
        and not verified_right_bounds(1920,right,Rect2i(1980,60,900,800))
        and not verified_right_bounds(1920,right,Rect2i(1980,60,0,0)),
        "Verified physical side bounds accept real coordinates and reject straddling, malformed or off-display windows")

func native_preflight() -> bool:
    if DisplayServer.get_name()=="headless" or OS.get_name()!="Windows":
        return false
    var mark := OS.get_environment("MERIDIAN_COTTAGE_REVIEW_USERDATA")
    var appdata := OS.get_environment("APPDATA")
    var marked := not mark.is_empty() and mark==appdata and DirAccess.dir_exists_absolute(mark)         and FileAccess.file_exists(mark.path_join("manual-review.marker"))
    var configured: bool = ProjectSettings.get_setting("display/window/size/no_focus",false)
    var w := root.get_window_id()
    var native := DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,w)
    return startup_allowed(false,marked,configured,root.get_flag(Window.FLAG_NO_FOCUS),
        native,root.has_focus(),within_right_window())

func within_right_window() -> bool:
    if DisplayServer.get_name()=="headless":
        return false
    var edge := OS.get_environment("MERIDIAN_REVIEW_RIGHT_DISPLAY_LEFT")
    if not edge.is_valid_int():
        return false
    var id := root.get_window_id()
    var screen := DisplayServer.window_get_current_screen(id)
    if screen<0 or screen>=DisplayServer.get_screen_count():
        return false
    var bounds := DisplayServer.screen_get_usable_rect(screen)
    var rect := Rect2i(DisplayServer.window_get_position(id),DisplayServer.window_get_size(id))
    return not root.get_flag(Window.FLAG_ALWAYS_ON_TOP) and root.mode==Window.MODE_WINDOWED         and verified_right_bounds(int(edge),bounds,rect)

func verified_right_bounds(edge: int, bounds: Rect2i, rect: Rect2i) -> bool:
    # On Windows, Godot may report the right-display window with the same
    # numeric ID as the primary. Trust only launcher-verified side coordinates
    # plus actual native bounds, never compare those numeric screen IDs.
    return edge>=0 and bounds.position.x>=edge and rect.position.x>=edge         and rect.size.x>0 and rect.size.y>0 and rect.size.x<=760 and rect.size.y<=520         and bounds.encloses(rect)
func exercise(field, source: Dictionary) -> void:
    await physics_frame
    var original: StaticBody3D
    for item: Dictionary in field.obstacles:
        if item.node.name==source.id:
            original = item.node
            break
    var ground_nodes: Array[Node] = field.find_children("HeightfieldTerrain","StaticBody3D",true,false)
    if not original or ground_nodes.is_empty():
        check(false,"Native campaign cottage/support gone; no substitute")
        return
    terrain = ground_nodes[0] as StaticBody3D
    var prepared := SUPPORT.prepare(original,terrain,source.data,true)
    if prepared.is_empty():
        check(false,"Native support declined before switching original collider")
        return
    for unit: TacticalUnit in field.units:
        if unit.team==0 and unit.kind=="infantry" and unit.deployed() and unit.shelter<0:
            actor = unit
            break
    if not actor:
        (prepared.shell as StaticBody3D).free()
        check(false,"Production infantry unavailable")
        return
    review_field = field
    shell = prepared.shell
    field.add_child(shell)
    shell.global_transform = original.global_transform
    floor_origin_y = float(prepared.floor_top)-.1
    if not stage_grade_c():
        check(false,"Approved masonry cannot be fitted; no window interaction installed")
        return
    has_art = true
    original.collision_layer = 0
    original.hide()
    far_edge = source.data.size.z*.5
    front_limit = far_edge+SUPPORT.REACH+.72
    shell_yaw = original.global_basis.get_euler().y
    var neutral_y: float = source.data.door_x
    actor.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
    actor.floor_snap_length = .16
    actor.floor_constant_speed = true
    actor.global_position = shell.to_global(Vector3(neutral_y,.35,front_limit-.10))
    # Keep the production command adapter's pointer and time controls disabled.
    # Its toggle/leave methods still provide their existing camera and actor state.
    field.paused = true
    field.field_control = false
    field.direct.focus(false)
    field.hud.hide()
    for unit: TacticalUnit in field.units:
        if unit.presentation:
            unit.presentation.hide()
    field.camera.look_at_from_position(shell.to_global(Vector3(7.,7.9,11.7)),
        shell.to_global(Vector3(0.,1.25,1.0)))
    field.camera_position = field.camera.global_position
    field.camera_pitch = field.camera.global_rotation.x
    field.camera_yaw = field.camera.global_rotation.y
    await settle(actor)
    if not actor.is_on_floor() or support_body()!=terrain:
        check(false,"Initial station is not supported by native terrain")
        return
    isolate_input_tree(field)
    if headless_witness:
        check(field.host.visible and field.host.viewport_node.gui_disable_input and field.camera.current,
            "Manual review projects the real viewport without the stock input surface")
        await simulate_manual_route()
        return
    if not native_preflight() or Input.mouse_mode!=Input.MOUSE_MODE_VISIBLE:
        check(false,"Right-display/no-focus/pointer guard changed during loading")
        return
    if passive_native:
        await passive_smoke()
        return
    install_overlay()
    auto_accept_quit = false
    root.close_requested.connect(request_stop)
    root.focus_exited.connect(disarm)
    root.focus_entered.connect(disarm)
    root.window_input.connect(review_input)
    # Permit normal manual clicks, but do not request native activation.
    root.set_flag(Window.FLAG_NO_FOCUS,false)
    await process_frame
    if root.has_focus():
        check(false,"Window became active during passive startup; manual entry stopped")
        request_stop()
    if running:
        var marker := FileAccess.open(OS.get_environment("MERIDIAN_COTTAGE_REVIEW_USERDATA")
            .path_join("manual-review-ready.marker"),FileAccess.WRITE)
        if not marker:
            check(false,"Cannot write isolated passive readiness marker")
            request_stop()
        else:
            marker.store_string("Waiting for a deliberate focus click")
            marker.close()
    while running:
        await physics_frame
        if not running:
            break
        if not within_right_window() or Input.mouse_mode!=Input.MOUSE_MODE_VISIBLE:
            check(false,"Safe right-display/pointer condition changed during review")
            request_stop()
            break
        if not root.has_focus():
            if armed:
                disarm()
            continue
        if armed:
            viewer_step()
    disarm()

func passive_smoke() -> void:
    # Same field, art and camera as manual mode, but flag remains set,
    # no input handlers/overlay are installed, and actor stays unpossessed.
    for i in 2:
        await RenderingServer.frame_post_draw
        if not native_preflight() or actor.possessed or review_field.orders.actor             or not review_field.camera.current:
            check(false,"Passive review lost its native placement or no-focus/ownership guard")
            return
    var path := OS.get_environment("MERIDIAN_COTTAGE_REVIEW_USERDATA").path_join("passive-review-two-frames.marker")
    var marker := FileAccess.open(path,FileAccess.WRITE)
    if not marker:
        check(false,"Passive review could not record its isolated frame witness")
        return
    marker.store_string("Two rendered frames; no focus or review input installed.")
    marker.close()
    print("Passive native cottage review: two frames; window remained no-focus, no possession.")

func isolate_input_tree(field) -> void:
    var host = field.host
    mute_game_input(root)
    host.set_physics_process(false)
    host.visible = true
    host.viewport_node.gui_disable_input = true
    host.viewport_node.render_target_update_mode = SubViewport.UPDATE_ALWAYS
    for item in host.get_children():
        if item is Control and item!=host.screen:
            item.hide()
    field.camera.current = true

func mute_game_input(node: Node) -> void:
    if node is Control:
        node.mouse_filter = Control.MOUSE_FILTER_IGNORE
        node.focus_mode = Control.FOCUS_NONE
    node.set_process_input(false)
    node.set_process_unhandled_input(false)
    node.set_process_unhandled_key_input(false)
    node.set_process_shortcut_input(false)
    for child in node.get_children():
        mute_game_input(child)

func install_overlay() -> void:
    var layer := CanvasLayer.new()
    layer.layer = 80
    root.add_child(layer)
    var bar := ColorRect.new()
    bar.color = Color(0.05,0.06,0.07,.92)
    bar.size = Vector2(700,55)
    bar.position = Vector2(12,12)
    bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
    layer.add_child(bar)
    status = Label.new()
    status.position = Vector2(12,6)
    status.mouse_filter = Control.MOUSE_FILTER_IGNORE
    bar.add_child(status)
    refresh_status()

func refresh_status() -> void:
    if not is_instance_valid(status):
        return
    status.text = ("Click this window to enable walking" if not armed else
        ("WASD: walk  |  V: RTS view" if review_field.orders.actor else "RTS view  |  V: continue walking"))
    status.text += "\nEsc: close  |  Narrow test path  |  Mouse stays free"

func activate(do_focus: bool, clicked: bool) -> void:
    if not do_focus or not clicked:
        return
    armed = true
    if not review_field.orders.actor:
        flip_view()
    else:
        walking.context(true,true,true)
        refresh_status()

func flip_view() -> void:
    actor.velocity = Vector3.ZERO
    if review_field.orders.actor:
        review_field.orders.leave()
    else:
        review_field.hud.select_all(actor)
        toggle(review_field)
        review_field.orders.yaw = shell_yaw
        review_field.orders.camera_step(0.)
    walking.context(armed,armed,review_field.orders.actor==actor)
    refresh_status()

func disarm() -> void:
    armed = false
    walking.context(false,false,false)
    if is_instance_valid(actor):
        actor.velocity = Vector3.ZERO
    refresh_status()

func request_stop() -> void:
    running = false
    disarm()
    if is_instance_valid(review_field) and review_field.orders.actor:
        review_field.orders.leave()

func review_input(event: InputEvent) -> void:
    if not running or not root.has_focus():
        return
    if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
        activate(true,true)
    elif event is InputEventKey:
        if event.pressed and not event.echo and event.keycode==KEY_ESCAPE:
            request_stop()
        elif armed and event.pressed and not event.echo and event.keycode==KEY_V:
            flip_view()
        elif armed:
            walking.accept_key(event.physical_keycode,event.pressed,event.echo)
    root.set_input_as_handled()

func viewer_step() -> void:
    if not armed or review_field.orders.actor!=actor:
        return
    var axis := walking.axis()
    var at := shell.to_local(actor.global_position)
    var delta := axis*2.65/Engine.physics_ticks_per_second
    # The validated center aisle is 0.38 m wide for foot center, not free roam
    # through the authored but visual-only counters and furniture.
    if absf(at.x+delta.x)>.19:
        axis.x = 0.
    if at.z+delta.y<far_edge-1.22 or at.z+delta.y>front_limit:
        axis.y = 0.
    var planar := Vector3(axis.x,0.,axis.y).rotated(Vector3.UP,shell_yaw)*2.65
    actor.velocity = Vector3(planar.x,maxf(-1.5,actor.velocity.y-9.8/Engine.physics_ticks_per_second),planar.z)
    actor.move_and_slide()
    review_field.orders.camera_step(0.)

func simulate_manual_route() -> void:
    var p := actor.global_transform
    activate(false,true)
    activate(true,false)
    viewer_step()
    check(not armed and actor.global_transform.is_equal_approx(p),"Focus and fresh click are both required")
    activate(true,true)
    walking.accept_key(KEY_W,true)
    var count := 0
    while count<180 and shell.to_local(actor.global_position).z>far_edge-.8:
        count += 1
        await physics_frame
        viewer_step()
    check(actor.is_on_floor() and support_body()==shell and shell.to_local(actor.global_position).z<far_edge,
        "User-equivalent synthetic walking crosses onto the native-joined interior")
    var inside := actor.global_transform
    disarm()
    viewer_step()
    check(walking.axis()==Vector2.ZERO and actor.global_transform.is_equal_approx(inside),
        "Blur clears movement and safely stops actor while inside")
    activate(true,true)
    flip_view()
    check(not review_field.orders.actor and walking.axis()==Vector2.ZERO
        and actor.global_transform.is_equal_approx(inside),"RTS view preserves actor and clears held keys")
    flip_view()
    verify_pose(review_field,"Manual review reacquire")
    request_stop()
    check(not armed and not review_field.orders.actor,"Close releases review input and camera ownership")
