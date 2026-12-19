extends "res://tools/kitchen_proving_ground.gd"
## Standalone A/B proof, never a production scene, input mode, or walkable change.
const FLAG := "--kitchen-glazing-review-v1"
const Z_LO := -1.53
const Z_HI := -.39
const Y_LO := DATUM+1.205
const Y_HI := DATUM+2.225
const WALL_OUT := -LOT.x*.5
const WALL_IN := WALL_OUT+FIXTURE.THICKNESS
const PANE_X := WALL_OUT+.106
const EDGE_INSET := .006

func review() -> void:
    var args := OS.get_cmdline_user_args()
    if FLAG not in args:
        print("Kitchen glazing review is opt-in; no world created.")
        quit(0)
        return
    var capture := "--capture" in args
    if capture and not allow_graphical_capture():
        printerr("Capture requires the guarded no-focus right display.")
        quit(2)
        return
    if not FileAccess.file_exists(GLB) or FileAccess.get_sha256(GLB)!=DIGEST:
        printerr("Exact Grade C furnished source is required; no pane or images created.")
        quit(2)
        return
    OS.set_environment("FIELD_PORTABLE","1")
    var pod:=SubViewport.new()
    pod.size=RESOLUTION
    pod.own_world_3d=true
    pod.msaa_3d=root.msaa_3d
    pod.screen_space_aa=root.screen_space_aa
    pod.render_target_update_mode=SubViewport.UPDATE_ALWAYS if capture else SubViewport.UPDATE_DISABLED
    root.add_child(pod)
    var scene_root:=Node3D.new()
    pod.add_child(scene_root)
    var gen:=GENERATOR.new()
    gen.crop_date=SEED
    gen.district_version=5
    var weather: String = "overcast" if "--weather=overcast" in args else "clear"
    gen.saved_weather={"state":weather,"hour":11.8162593841553}
    var field := gen.generate(scene_root,"sector","temperate",SEED,"",LOCATION)
    var terrain: TacticalTerrainServices=field.terrain_services
    var area: Node3D=field.root
    var body := area.get_node_or_null("GeneratedBuilding_70") as StaticBody3D
    if not body or not body.position.is_equal_approx(TARGET) or absf(body.rotation.y-YAW)>.0002:
        check(false,"Exact California building absent")
        quit(1)
        return
    var solid_nodes := body.find_children("*","CollisionShape3D",false,false)
    var solid := solid_nodes[0] as CollisionShape3D if solid_nodes.size()==1 else null
    if not solid or not solid.shape is BoxShape3D or solid.disabled or body.collision_layer!=1 or not solid.shape.size.is_equal_approx(LOT):
        check(false,"Production collider witness failed; refuse glazing")
        quit(1)
        return
    var collision_before := collision_signature(body,solid)
    var plan := FIXTURE.profile(SEED,String(body.name),LOT,0.,.033983)
    var fixture := FIXTURE.make(plan)
    if not fixture:
        check(false,"Approved detached Grade C profile not available")
        quit(1)
        return
    scene_root.add_child(fixture)
    fixture.global_transform=body.global_transform
    fixture.collision_layer=0
    fixture.collision_mask=0
    var survey:=PackedVector3Array()
    for row in FIXTURE.SURVEY_ROWS:
        for col in FIXTURE.SURVEY_COLUMNS:
            var p := Vector3((col-5)*.5,0.,LOT.z*.5+FIXTURE.YARD_START+row*.25)
            p.y=terrain.elevation_at(body.to_global(p))-body.global_position.y
            survey.append(p)
    if not FIXTURE.fit_grade(fixture,plan,survey):
        check(false,"Actual lot Grade C terrain survey rejected")
        quit(1)
        return
    var strip := fixture.get_node_or_null("SurveyApproach") as CollisionShape3D
    if not strip or absf(strip.get_meta("threshold_y",INF)-DATUM)>.0002:
        check(false,"Fitted floor datum changed")
        quit(1)
        return
    var art:=read_art()
    if art.is_empty():
        check(false,"Pinned one-surface furnished artwork failed")
        quit(1)
        return
    var visual:Node3D=art.root
    var model:MeshInstance3D=art.view
    fixture.add_child(visual)
    for part in fixture.get_children():
        if part is MeshInstance3D:
            part.hide()
    for part in body.get_children():
        if part is Node3D and not part is CollisionShape3D:
            part.hide()
    var env := area.find_children("*","WorldEnvironment",false,false)
    var sun := area.find_children("*","DirectionalLight3D",false,false)
    check(env.size()==1 and sun.size()==1,"Existing terrain sky and sun only")
    var proof:=aperture_proof(fixture,model)
    check(proof[0]==50 and proof[1]==40,"Bidirectional clear reveal and solid surrounds")
    var views:=build_views(fixture,model,terrain)
    if views.size()!=2 or failures>0:
        check(false,"Matched camera geometry failed, refusing pane")
        quit(1)
        return
    if "--grazing" in args:
        var oblique:=grazing_view(fixture,model,terrain)
        if oblique.is_empty():
            check(false,"No real aperture-to-interior grazing view")
            quit(1)
            return
        views.append(oblique)
    await physics_frame
    await physics_frame
    var w:=scene_root.get_world_3d().direct_space_state
    var outside:Vector3=views[0][1]
    var inside:Vector3=views[1][1]
    check(solid_ray(w,body,outside,inside),"Original wall collider still blocks crossing the visual aperture")
    if views.size()==3:
        check(solid_ray(w,body,views[2][1],views[2][2]),"Original wall still blocks oblique doorway-independent sightline")
    var pane:=make_pane()
    fixture.add_child(pane)
    check(pane.mesh.get_surface_count()==1 and pane.mesh.surface_get_array_index_len(0)==6 and pane.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"One transparent two-triangle draw, no shadow")
    check(pane.find_children("*","CollisionObject3D",true,false).is_empty() and collision_signature(body,solid)==collision_before,"Pane is collision-free and stock wall data unchanged")
    check(solid_ray(w,body,outside,inside),"Original wall collider remains with glazing")
    print("GLAZING lot=",body.name," room=",model.mesh.surface_get_array_index_len(0)/3," clear/solid rays=",proof,
        " collider unchanged=",collision_signature(body,solid)==collision_before," weather=",weather)
    if capture and failures==0:
        var cam:=Camera3D.new()
        cam.current=true
        cam.near=.055
        cam.far=1200.
        pod.add_child(cam)
        for view in views:
            cam.fov=54. if view[0]=="inside_out" else (47. if view[0]=="outside_grazing" else 48.)
            cam.look_at_from_position(view[1],view[2])
            for glazed in [false,true]:
                pane.visible=glazed
                for _frame in 6:
                    await RenderingServer.frame_post_draw
                var name: String = "user://meridian_kitchen_glazing_"+weather+"_"+view[0]+("_glazed" if glazed else "_open")+"_environment_only.png"
                var img:=pod.get_texture().get_image()
                if img!=null and not img.is_empty() and img.get_size()==RESOLUTION:
                    check(img.save_png(name)==OK,"Exact 1080p output")
                    print(ProjectSettings.globalize_path(name))
                else:
                    check(false,"No valid image")
    print("GLAZING failures=",failures," pixel_capture=",capture)
    pod.free()
    quit(int(failures>0))

func collision_signature(body:StaticBody3D, solid:CollisionShape3D)->Array:
    return [body.collision_layer,body.collision_mask,body.transform,solid.transform,solid.shape.size,solid.disabled]

func solid_ray(space:PhysicsDirectSpaceState3D, body:StaticBody3D, from:Vector3, to:Vector3)->bool:
    return space.intersect_ray(PhysicsRayQueryParameters3D.create(from,to,1)).get("collider")==body

func read_art()->Dictionary:
    var doc:=GLTFDocument.new()
    var state:=GLTFState.new()
    if doc.append_from_file(ProjectSettings.globalize_path(GLB),state)!=OK:
        return {}
    var visual:=doc.generate_scene(state) as Node3D
    if not visual:
        return {}
    var model := visual.find_child("ScratchKitchenWindow_California70_VisualOnly",true,false) as MeshInstance3D
    if not model and visual is MeshInstance3D:model=visual
    if not model or not model.mesh is ArrayMesh or model.mesh.get_surface_count()!=1 or \
            model.mesh.surface_get_array_index_len(0)!=2968*3 or \
            not visual.find_children("*","CollisionObject3D",true,false).is_empty():
        visual.free()
        return {}
    return {"root":visual,"view":model}

func first_surface(fixture:Node3D, model:MeshInstance3D, from:Vector3, to:Vector3)->Vector3:
    var a:=model.mesh.surface_get_arrays(0)
    var pp:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
    var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
    var m0:=model.to_local(fixture.to_global(from))
    var m1:=model.to_local(fixture.to_global(to))
    var closest:=Vector3.INF
    var dist:=INF
    for i in range(0,ix.size(),3):
        var hit=Geometry3D.segment_intersects_triangle(m0,m1,pp[ix[i]],pp[ix[i+1]],pp[ix[i+2]])
        if hit is Vector3:
            var length:float=hit.distance_squared_to(m0)
            if length<dist:
                closest=hit
                dist=length
    return fixture.to_local(model.to_global(closest)) if closest.is_finite() else Vector3.INF

func aperture_proof(fixture:Node3D,model:MeshInstance3D)->Vector2i:
    var clear_hits:=0
    var solid_hits:=0
    for flip:bool in [false,true]:
        var x0:=WALL_OUT-.12 if not flip else WALL_IN+.12
        var x1:=WALL_IN+.12 if not flip else WALL_OUT-.12
        for i in 5:
            for j in 5:
                var y:=lerpf(Y_LO+.032,Y_HI-.032,float(i)/4.)
                var z:=lerpf(Z_LO+.032,Z_HI-.032,float(j)/4.)
                if not first_surface(fixture,model,Vector3(x0,y,z),Vector3(x1,y,z)).is_finite():
                    clear_hits+=1
            var center_y:=lerpf(Y_LO+.12,Y_HI-.12,float(i)/4.)
            var center_z:=lerpf(Z_LO+.12,Z_HI-.12,float(i)/4.)
            for yz:Vector2 in [Vector2(center_y,Z_LO-.024),Vector2(center_y,Z_HI+.024),
                    Vector2(Y_LO-.024,center_z),Vector2(Y_HI+.024,center_z)]:
                if first_surface(fixture,model,Vector3(x0,yz.x,yz.y),Vector3(x1,yz.x,yz.y)).is_finite():
                    solid_hits+=1
    return Vector2i(clear_hits,solid_hits)

func build_views(fixture:Node3D,model:MeshInstance3D,terrain:TacticalTerrainServices)->Array:
    var eye_out:=fixture.to_global(Vector3(WALL_OUT-1.60,0.,-.98))
    eye_out.y=terrain.surface_height(eye_out)+EYE
    var p:=fixture.to_local(eye_out)
    var toward:=Vector3(1.97,DATUM+.73,.87)
    var eye_in:=Vector3(-1.73,DATUM+EYE,-1.20)
    var out_target:=Vector3(WALL_OUT-4.0,DATUM+1.52,-.38)
    var near_hit:=first_surface(fixture,model,p,toward)
    var reverse_hit:=first_surface(fixture,model,eye_in,out_target)
    var glass_in:=p.lerp(toward,(PANE_X-p.x)/(toward.x-p.x))
    var glass_out:=eye_in.lerp(out_target,(PANE_X-eye_in.x)/(out_target.x-eye_in.x))
    print("GLAZING camera local outside=",p," ray enters ",glass_in," first interior triangle=",near_hit,
        " inside=",eye_in," ray exits ",glass_out," first exterior triangle=",reverse_hit)
    if not inside_pane(glass_in) or not inside_pane(glass_out):
        return []
    if not near_hit.is_finite() or near_hit.x<=WALL_IN+.14 or near_hit.x>=LOT.x*.5-.30 or absf(near_hit.y-(DATUM+.81))>.18:
        return []
    if reverse_hit.is_finite() and reverse_hit.x>=WALL_OUT-.03:
        return []
    var center:=fixture.to_global(Vector3(PANE_X,DATUM+1.695,-.96))
    return [["outside_in",eye_out,center],["inside_out",fixture.to_global(eye_in),center]]

func inside_pane(p:Vector3)->bool:
    return p.y>Y_LO+EDGE_INSET and p.y<Y_HI-EDGE_INSET and p.z>Z_LO+EDGE_INSET and p.z<Z_HI-EDGE_INSET

func grazing_view(fixture:Node3D,model:MeshInstance3D,terrain:TacticalTerrainServices)->Array:
    var best:Array=[]
    var best_score:float=-INF
    for side:float in [-1.,1.]:
        for degrees:float in [55.,58.,62.,66.,69.]:
            for z:float in [-.80,-.96,-1.12]:
                var target:=Vector3(PANE_X,DATUM+1.68,z)
                var local_eye:=Vector3(WALL_OUT-1.32,0.,z-side*tan(deg_to_rad(degrees))*(PANE_X-(WALL_OUT-1.32)))
                var world_eye:=fixture.to_global(local_eye)
                world_eye.y=terrain.surface_height(world_eye)+EYE
                local_eye=fixture.to_local(world_eye)
                var axis:Vector3=(target-local_eye).normalized()
                var angle:=rad_to_deg(acos(clampf(absf(axis.x),0.,1.)))
                if angle<61. or angle>70. or absf(axis.x)<.15:
                    continue
                var inner_point:=target+axis*((WALL_IN+.16-target.x)/axis.x)
                var outer_cut:=target+axis*((WALL_OUT-target.x)/axis.x)
                var inner_cut:=target+axis*((WALL_IN-target.x)/axis.x)
                if not inside_pane(outer_cut) or not inside_pane(inner_cut):
                    continue
                if first_surface(fixture,model,local_eye,inner_point).is_finite():
                    continue
                var hit:=first_surface(fixture,model,inner_point,target+axis*5.)
                var is_room:bool=hit.is_finite() and absf(hit.z)<LOT.z*.5+.11 and hit.y>DATUM+.25 and hit.y<DATUM+2.7
                if not is_room:
                    continue
                var edge_distance:=minf(minf(outer_cut.z-Z_LO,Z_HI-outer_cut.z),minf(inner_cut.z-Z_LO,Z_HI-inner_cut.z))
                var score:float=edge_distance*.38 - absf(angle-67.)*.10
                if score<=best_score:
                    continue
                best_score=score
                best=["outside_grazing",world_eye,fixture.to_global(target),angle,local_eye,hit,outer_cut,inner_cut]
    if not best.is_empty():
        print("GLAZING grazing angle_deg=",best[3]," local_eye=",best[4]," interior_triangle=",best[5],
            " exterior/inner jamb cuts=",best[6],"/",best[7]," angular target=",fixture.to_local(best[2]))
    return best


func make_pane()->MeshInstance3D:
    var corners: Array[Vector3]=[Vector3(PANE_X,Y_LO+EDGE_INSET,Z_LO+EDGE_INSET),
        Vector3(PANE_X,Y_HI-EDGE_INSET,Z_LO+EDGE_INSET),Vector3(PANE_X,Y_HI-EDGE_INSET,Z_HI-EDGE_INSET),
        Vector3(PANE_X,Y_LO+EDGE_INSET,Z_HI-EDGE_INSET)]
    var st:=SurfaceTool.new()
    st.begin(Mesh.PRIMITIVE_TRIANGLES)
    for corner in corners:
        st.set_normal(Vector3.RIGHT)
        st.add_vertex(corner)
    for i in [0,1,2,0,2,3]:
        st.add_index(i)
    var plane:=MeshInstance3D.new()
    plane.name="GradeCReviewWindowPane"
    plane.mesh=st.commit()
    plane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    var mat:=ShaderMaterial.new()
    var shader:=Shader.new()
    shader.code= """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
void fragment() {
    float facing = clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.);
    // The stronger cue is reserved for the shallow view, not a gray veil front-on.
    float oblique = 1. - smoothstep(.342, .574, facing);
    vec3 direction = normalize(mat3(INV_VIEW_MATRIX)*reflect(-normalize(VIEW), normalize(NORMAL)));
    float sky = smoothstep(-.45,.65,direction.y);
    vec3 tint = mix(vec3(.33,.37,.39),mix(vec3(.44,.49,.53),vec3(.62,.68,.72),sky),oblique*.82);
    ALBEDO = OUTPUT_IS_SRGB ? tint : tint*tint;
    ALPHA = min(.41,.12 + .29 * oblique);
}
"""
    mat.shader=shader
    plane.material_override=mat
    return plane
