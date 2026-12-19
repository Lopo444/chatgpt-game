extends "res://tools/asset_proving_ground.gd"
## Opt-in California campaign parcel review. Not a playable building.
const FIXTURE := preload("res://src/tactical/generation/cottage_walkin_fixture.gd")
const SEED := 1735689600
const TARGET := Vector3(95.90245056,2.77271199,-47.16191483)
const LOT := Vector3(6.169789,6.783001,7.068204)
const YAW := 1.15120208
const DATUM := .02722299099
const LOCATION := {"adm0":"usa","latitude":38.5800018310547,"longitude":-121.48999786377,
    "name":"California","region_id":"region_usa","road":true,"territory_id":"region_usa_california"}
const GLB := "res://assets/review_fixtures/kitchen/cottage_kitchen_grade_c.glb"
const DIGEST := "ef302079f870a331a96146cdf362d9297e79076935bff352113212ae8233672c"

func review() -> void:
    var args := OS.get_cmdline_user_args()
    if "--kitchen-proving-ground-v1" not in args:
        print("Native kitchen review is opt-in; no project created.")
        quit(0)
        return
    var capture := "--capture" in args
    if capture and not allow_graphical_capture():
        printerr("Requires small right-side graphical startup no-focus isolate; headless never captures.")
        quit(2)
        return
    var detailed_scale := "--detailed-kitchen-scale" in args
    if detailed_scale:
        operator_scene = resolved_operator()
        if not operator_scene:
            printerr("Detailed kitchen scale requested, but the installed operator is unavailable. No substitute.")
            quit(2)
            return
    if not FileAccess.file_exists(GLB) or FileAccess.get_sha256(GLB)!=DIGEST:
        printerr("Only the pinned Grade C visual GLB may load in this diagnostic.")
        quit(2)
        return
    OS.set_environment("FIELD_PORTABLE","1")
    var panel := SubViewport.new()
    panel.size=RESOLUTION
    panel.own_world_3d=true
    panel.msaa_3d=root.msaa_3d
    panel.screen_space_aa=root.screen_space_aa
    panel.render_target_update_mode=SubViewport.UPDATE_ALWAYS if capture else SubViewport.UPDATE_DISABLED
    root.add_child(panel)
    var level := Node3D.new()
    panel.add_child(level)
    var gen := GENERATOR.new()
    gen.crop_date=SEED
    gen.district_version=5
    var weather := "overcast" if "--weather=overcast" in args else "clear"
    gen.saved_weather={"state":weather,"hour":11.8162593841553}
    var field := gen.generate(level,"sector","temperate",SEED,"",LOCATION)
    var terrain: TacticalTerrainServices=field.terrain_services
    var area: Node3D=field.root
    var env := area.find_children("*","WorldEnvironment",false,false).front() as WorldEnvironment
    var sun := area.find_children("*","DirectionalLight3D",false,false).front() as DirectionalLight3D
    check(env!=null and env.environment.sky!=null and sun!=null,"Actual production sky and sun")
    var accepted := {}
    for entry: Dictionary in field.obstacles:
        if not entry.has("garrison") or not entry.position.is_equal_approx(TARGET):
            continue
        accepted=entry
        break
    if accepted.is_empty():
        check(false,"Exact campaign parcel not recovered; no substitutions allowed")
        quit(1)
        return
    var body: StaticBody3D=accepted.node
    var solid := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
    check(body.name=="GeneratedBuilding_70" and absf(body.rotation.y-YAW)<.0002 and
        (solid.shape as BoxShape3D).size.is_equal_approx(LOT),"Exact parcel fixture pose and collider")
    var authored_entrance := false
    for port: Vector3 in accepted.garrison.entrances:
        var p := body.basis.inverse()*port
        if absf(p.x)<.05 and p.z>=LOT.z*.5 and p.z<=LOT.z*.5+2.:
            authored_entrance=true
    check(authored_entrance,"Existing garrison entrance witness matches front axis")
    var plan := FIXTURE.profile(SEED,String(body.name),LOT,0.,.033983)
    var fixture := FIXTURE.make(plan)
    if not fixture or failures>0:
        quit(1)
        return
    level.add_child(fixture)
    fixture.collision_layer=0
    fixture.collision_mask=0
    fixture.global_transform=body.global_transform
    var survey := PackedVector3Array()
    for row in FIXTURE.SURVEY_ROWS:
        for col in FIXTURE.SURVEY_COLUMNS:
            var p := Vector3((col-5)*.5,0.,LOT.z*.5+FIXTURE.YARD_START+row*.25)
            p.y=terrain.elevation_at(body.to_global(p))-body.global_position.y
            survey.append(p)
    if not FIXTURE.fit_grade(fixture,plan,survey):
        check(false,"Fitted yard cannot be reconstructed from actual terrain")
        quit(1)
        return
    var strip := fixture.get_node("SurveyApproach") as CollisionShape3D
    check(absf(strip.get_meta("threshold_y")-DATUM)<.0002,"Surveyed floor matches final mesh datum")
    # Native terrain already renders these surveyed ground triangles. The
    # detached approach remains available as physics data, not a second
    # surface above the native terrain. The GLB has its own flush stone sill.
    for part in fixture.get_children():
        if part is MeshInstance3D:
            part.hide()
    var grade_art := fixture.get_node("SurveyApproachSurface") as MeshInstance3D
    check(grade_art!=null and not grade_art.is_visible_in_tree() and
        not strip.disabled and strip.shape is ConcavePolygonShape3D,
        "Visual duplicate disabled; surveyed approach shape is unchanged")
    for part in body.get_children():
        if part is Node3D and not part is CollisionShape3D:
            part.hide()
    check(not solid.disabled and body.collision_layer==1,"Original generated collision remains")
    var document := GLTFDocument.new()
    var state := GLTFState.new()
    if document.append_from_file(ProjectSettings.globalize_path(GLB),state)!=OK:
        printerr("Approved local GLB not readable.")
        quit(2)
        return
    var visual := document.generate_scene(state) as Node3D
    fixture.add_child(visual)
    check(visual.find_children("*","CollisionObject3D",true,false).is_empty(),"No visual collision objects")
    var mesh := visual.find_child("ScratchKitchenWindow_California70_VisualOnly",true,false) as MeshInstance3D
    if not mesh and visual is MeshInstance3D:
        mesh=visual
    if not mesh:
        check(false,"Vetted mesh node required")
        quit(1)
        return
    var original := mesh.mesh
    var opened := slice_mesh(original)
    check(opened.get_surface_count()>0 and opened.get_aabb().end.y<3.01 and opened.get_aabb().end.y<original.get_aabb().end.y,
        "Second camera uses only visible clipped surfaces, no second asset")
    if detailed_scale:
        var rendered := stage_figure(level,false)
        if rendered.is_empty() or not rendered.detailed:
            printerr("Detailed infantry cannot be posed here. No substitute or image produced.")
            panel.free()
            quit(2)
            return
        var mannequin: Node3D = rendered.node
        var figure := body.to_global(Vector3(-1.68,0.,LOT.z*.5+.76))
        figure.y=terrain.elevation_at(figure)
        mannequin.global_position=figure
        mannequin.rotation.y=body.rotation.y
        check(visible_mesh_count(mannequin)==1 and mannequin.find_children("*","CollisionObject3D",true,false).is_empty(),
            "Native detailed operator body only, no equipment rendered or collision")
    var camera := Camera3D.new()
    panel.add_child(camera)
    camera.current=true
    camera.near=.055
    camera.far=1600.
    var eye := body.to_global(Vector3(.26,0.,LOT.z*.5+1.23))
    eye.y=terrain.elevation_at(eye)+1.7
    var low: Vector3=body.to_global(Vector3(-.07,1.22+DATUM,-.94))
    var angle: Vector3=body.to_global(Vector3(8.8,11.,12.9))
    var high: Vector3=body.to_global(Vector3(0,.98,.27))
    var aperture_hit := body.to_local(eye.lerp(low,(LOT.z*.5-body.to_local(eye).z)/
        (body.to_local(low).z-body.to_local(eye).z)))
    check(absf(aperture_hit.x)<.70 and aperture_hit.y>DATUM and aperture_hit.y<FIXTURE.DOOR.y,
        "Eye centerline travels through the actual doorway aperture")
    print("Native kitchen: lot=",body.name," size=",LOT," threshold=",strip.get_meta("threshold_y"),
        " survey=",survey.size()," views=",panel.size," local_GLTF only=true",
        " environment=",env.environment.background_mode," sun=",sun.light_energy," weather=",weather,
        " scale=",("detailed_user_only" if detailed_scale else "environment_only")," clippedBounds=",opened.get_aabb()," eyeViaDoor=",aperture_hit," eyeY=",eye.y," tacticalY=",angle.y)
    for name in ["eye","cutaway"]:
        if name=="eye":
            camera.projection=Camera3D.PROJECTION_PERSPECTIVE
            camera.fov=49.
            camera.look_at_from_position(eye,low)
        else:
            mesh.mesh=opened
            camera.projection=Camera3D.PROJECTION_ORTHOGONAL
            camera.size=16.8
            camera.keep_aspect=Camera3D.KEEP_WIDTH
            camera.look_at_from_position(angle,high)
        if capture and failures==0:
            for _i in 4:
                await RenderingServer.frame_post_draw
            var image := panel.get_texture().get_image()
            var file: String = "user://meridian_proving_ground_v1_kitchen_"+weather+"_"+name+("_detailed_user_only" if detailed_scale else "_environment_only")+".png"
            if image and not image.is_empty() and image.get_size()==RESOLUTION:
                check(image.save_png(file)==OK,"Write "+file)
                print(ProjectSettings.globalize_path(file))
            else:
                check(false,"Missing exact 1080p samples")
    panel.free()
    print("Native kitchen review failures=",failures," capture=",capture)
    quit(int(failures>0))

func allow_graphical_capture() -> bool:
    if headless:
        print("Native kitchen window guard: headless; no pixel capture.")
        return false
    var id := root.get_window_id()
    var native_rect := Rect2i(DisplayServer.window_get_position(id),DisplayServer.window_get_size(id))
    var current := DisplayServer.window_get_current_screen(id)
    var primary := DisplayServer.get_primary_screen()
    if current<0 or current>=DisplayServer.get_screen_count():
        print("Native kitchen window guard: unknown monitor; refusing capture.")
        return false
    var bounds := DisplayServer.screen_get_usable_rect(current)
    var launcher_edge := OS.get_environment("MERIDIAN_REVIEW_RIGHT_DISPLAY_LEFT")
    var valid_edge := launcher_edge.is_valid_int()
    var right_edge := int(launcher_edge) if valid_edge else -1
    var root_flag := root.get_flag(Window.FLAG_NO_FOCUS)
    var native_flag := DisplayServer.window_get_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS,id)
    var startup_flag: bool = ProjectSettings.get_setting("display/window/size/no_focus",false)
    var bounded := native_rect.size.x>0 and native_rect.size.y>0         and native_rect.size.x<=180 and native_rect.size.y<=140 and bounds.encloses(native_rect)
    var guarded_right := valid_edge and bounds.position.x>=right_edge and native_rect.position.x>=right_edge
    print("Native kitchen window guard: root_content=",root.size," engine_position=",root.position,
        " native_client=",native_rect," screen=",current," primary=",primary," usable=",bounds,
        " start_no_focus=",startup_flag," root_no_focus=",root_flag," native_no_focus=",native_flag,
        " bounded=",bounded," launcher_right_edge=",right_edge," guarded_right=",guarded_right)
    return startup_flag and root_flag and native_flag and bounded and guarded_right

func slice_mesh(mesh: Mesh) -> ArrayMesh:
    # The original eye mesh is untouched. Only omit upper wall and ceiling
    # triangles for the isolated tactical view; no collision or source edit.
    var out := ArrayMesh.new()
    for s in mesh.get_surface_count():
        var arrays := mesh.surface_get_arrays(s)
        var v: PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
        var indices: PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
        var keep := PackedInt32Array()
        var st := SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        st.set_material(mesh.surface_get_material(s))
        var uv: PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV] if arrays[Mesh.ARRAY_TEX_UV] else PackedVector2Array()
        var norm: PackedVector3Array=arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] else PackedVector3Array()
        var color: PackedColorArray=arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] else PackedColorArray()
        for i in range(0,indices.size(),3):
            var a := v[indices[i]]
            var b := v[indices[i+1]]
            var c := v[indices[i+2]]
            var p := (a+b+c)/3.
            if (p.y>2.67 and maxf(absf(p.x)/(LOT.x*.5-.26),absf(p.z)/(LOT.z*.5-.28))<1.)                     or (p.y>.35 and (p.x>LOT.x*.5-.255 or p.z>LOT.z*.5-.258)):
                continue
            for j in [indices[i],indices[i+1],indices[i+2]]:
                if not uv.is_empty(): st.set_uv(uv[j])
                if not norm.is_empty(): st.set_normal(norm[j])
                if not color.is_empty(): st.set_color(color[j])
                st.add_vertex(v[j])
            keep.append(i)
        if not keep.is_empty():
            st.commit(out)
    return out
