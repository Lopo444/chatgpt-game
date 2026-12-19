extends "res://tests/terrain_walkin_preview_test.gd"
## Test-only, no project/menu hooks, actual Campaign field and pinned art.

const INPUT_GATE := preload("res://tests/cottage_review_walk_input.gd")
const ART := preload("res://tools/kitchen_proving_ground.gd")
var walking := INPUT_GATE.new()
var has_art := false

func run() -> void:
    if "--cottage-review-walk-v1" not in OS.get_cmdline_user_args():
        print("Cottage walking review disabled; no field, visuals, or movement activated.")
        quit(0)
        return
    # A separate interactive window/monitor ownership path must be verified
    # before permitting this grounded visual fixture to accept real input.
    if DisplayServer.get_name()!="headless" or "--interactive" in OS.get_cmdline_user_args():
        printerr("Cottage review input is limited to hidden headless simulation.")
        quit(2)
        return
    if not FileAccess.file_exists(ART.GLB) or FileAccess.get_sha256(ART.GLB)!=ART.DIGEST:
        printerr("Pinned Grade C art unavailable; no replacement loaded.")
        quit(2)
        return
    OS.set_environment("FIELD_PORTABLE","1")
    focus_contract()
    await campaign_case()
    check(has_art,"A verified Grade C model was staged for movement")
    print("Grade C cottage walking review failures: ",int(failed))
    quit(int(failed))

func focus_contract() -> void:
    check(not walking.accept_key(KEY_W,true) and walking.axis()==Vector2.ZERO,"Default input rejected")
    walking.context(true,true,true)
    check(not walking.accept_key(KEY_SPACE,true),"Only W/A/S/D accepted")
    check(walking.accept_key(KEY_W,true) and walking.accept_key(KEY_D,true)
        and is_equal_approx(walking.axis().length(),1.),"Diagonal walk normalized")
    walking.context(true,false,true)
    check(walking.axis()==Vector2.ZERO and not walking.accept_key(KEY_W,true),
        "Focus loss clears held inputs and rejects queued input")
    walking.context(true,true,true)
    check(walking.accept_key(KEY_W,true,true) and walking.axis()==Vector2.ZERO,
        "Key autorepeat after focus return cannot restart movement")
    walking.accept_key(KEY_W,true)
    walking.context(true,true,false)
    check(walking.axis()==Vector2.ZERO and not walking.accept_key(KEY_S,true),
        "RTS owns no walking input; leaving FPS clears held inputs")
    walking.context(false,false,false)

func stage_grade_c() -> bool:
    # The native apron does not render a second layer over the original
    # terrain; its collision remains the proof terrain support.
    var document := GLTFDocument.new()
    var state := GLTFState.new()
    if document.append_from_file(ProjectSettings.globalize_path(ART.GLB),state)!=OK:
        return false
    var visual := document.generate_scene(state) as Node3D
    if not visual:
        return false
    var meshes: Array[Node] = visual.find_children("*","MeshInstance3D",true,false)
    if visual is MeshInstance3D:
        meshes.push_front(visual)
    if meshes.size()!=1 or not visual.find_children("*","CollisionObject3D",true,false).is_empty():
        visual.free()
        return false
    var model := meshes[0] as MeshInstance3D
    var floor_top := floor_origin_y+.10
    var fit_offset := floor_top-ART.DATUM
    if model.mesh==null or model.mesh.get_surface_count()!=1 or absf(fit_offset)>.02:
        visual.free()
        return false
    var arrays := model.mesh.surface_get_arrays(0)
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    if indices.size()!=2968*3:
        visual.free()
        return false
    var placeholder_count := 0
    for part in shell.get_children():
        if part is MeshInstance3D:
            part.hide()
            placeholder_count += 1
    visual.position.y += fit_offset
    shell.add_child(visual)
    if placeholder_count!=8 or not model.is_visible_in_tree():
        return false
    print("Grade C staged: pinned mesh, triangles=",indices.size()/3,
        " visual-only datum fit=",fit_offset," hidden placeholders=",placeholder_count)
    return true

func walk(field, axis: Vector2, target_z: float) -> Dictionary:
    if not has_art:
        has_art = stage_grade_c()
        if not has_art:
            check(false,"Masonry GLB, physical floor datum, or aperture integration refused")
            return {"crossings":0,"reached":false,"saw_native":false,"saw_fixture":false,"max_step":0.,"max_dy":0.}
        var before := actor.global_transform
        walking.context(true,false,true)
        preview_step(field,axis)
        check(actor.global_transform.is_equal_approx(before),"Focused field actor physically does not move on unfocused input")
    walking.context(true,true,true)
    var result: Dictionary = await super.walk(field,axis,target_z)
    walking.context(false,false,false)
    return result

func preview_step(field, axis: Vector2) -> void:
    if not walking.enabled or not walking.focused or not walking.possessed or axis.is_zero_approx():
        return
    var keys: Array[Key] = []
    if axis.x<0:
        keys.append(KEY_A)
    elif axis.x>0:
        keys.append(KEY_D)
    if axis.y<0:
        keys.append(KEY_W)
    elif axis.y>0:
        keys.append(KEY_S)
    for key in keys:
        walking.accept_key(key,true)
    super.preview_step(field,walking.axis())
    for key in keys:
        walking.accept_key(key,false)
