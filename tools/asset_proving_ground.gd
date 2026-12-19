extends SceneTree
## Separate scene entrypoint, no TacticalUnit, battle HUD, save or campaign.
const GENERATOR := preload("res://src/tactical/generation/procedural_battlefield.gd")
const VERSION := 1
const RESOLUTION := Vector2i(1920,1080)
const HEIGHT := 1.80
const EYE := 1.67
const PRESETS := {
    "workshop":[86277,"urban","res://tests/urban_region.json"],
    "shed":[81214,"temperate",""],
    "cottage":[442217,"temperate",""],
}
var headless := DisplayServer.get_name()=="headless"
var failures := 0
var operator_scene: PackedScene
var environment_only := false

func _initialize() -> void:
    review.call_deferred()

func check(ok: bool, message: String) -> void:
    if not ok:
        failures += 1
        printerr(message)

func review() -> void:
    var args := OS.get_cmdline_user_args()
    if "--asset-proving-ground-v1" not in args:
        print("Asset proving ground not started: explicit versioned flag required.")
        quit(0)
        return
    environment_only = "--no-scale-figure" in args
    if not environment_only and "--portable-scale" not in args:
        operator_scene = resolved_operator()
    # Only the selected scale figure may use the locally installed variant.
    # All terrain, lighting and reviewed examples stay portable.
    OS.set_environment("FIELD_PORTABLE","1")
    var capture := "--capture" in args
    if capture and (headless or not ProjectSettings.get_setting("display/window/size/no_focus",false)):
        printerr("PNG capture requires a graphical, startup no-focus project isolate; headless can only validate.")
        quit(2)
        return
    var selected := ""
    var landmark_name := ""
    for arg in args:
        if arg.begins_with("--asset="):
            selected = arg.trim_prefix("--asset=")
        elif arg.begins_with("--landmark-name="):
            landmark_name = arg.trim_prefix("--landmark-name=")
    if not selected.is_empty() and not PRESETS.has(selected):
        printerr("Unknown proving-ground profile: "+selected)
        quit(2)
        return
    if not landmark_name.is_empty() and selected.is_empty():
        printerr("--landmark-name requires one --asset profile.")
        quit(2)
        return
    for key: String in PRESETS:
        if selected.is_empty() or key==selected:
            await stage(key,capture,landmark_name)
    print("Meridian proving ground v",VERSION," errors=",failures," pixels=",capture)
    quit(int(failures>0))

func stage(key: String, capture: bool, landmark_name: String) -> void:
    var panel := SubViewport.new()
    panel.name = "MeridianReview_"+key
    panel.size = RESOLUTION
    panel.own_world_3d = true
    panel.msaa_3d = root.msaa_3d
    panel.screen_space_aa = root.screen_space_aa
    panel.render_target_update_mode = SubViewport.UPDATE_ALWAYS if capture else SubViewport.UPDATE_DISABLED
    root.add_child(panel)
    var level := Node3D.new()
    panel.add_child(level)
    var generator := GENERATOR.new()
    var preset: Array = PRESETS[key]
    # Same production weather setup, fixed neutral daylight unless requested.
    var state := "clear"
    var hour := 13.0
    for arg in OS.get_cmdline_user_args():
        if arg in ["--weather=clear","--weather=overcast"]:
            state = arg.get_slice("=",1)
        if arg.begins_with("--hour=") and arg.get_slice("=",1).is_valid_float():
            hour = clampf(float(arg.get_slice("=",1)),7.,18.)
    generator.saved_weather = {"state":state,"hour":hour}
    var generated := generator.generate(level,"local",preset[1],preset[0],preset[2])
    var terrain: TacticalTerrainServices = generated.terrain_services
    var area: Node3D = generated.root
    var environment := area.find_children("*","WorldEnvironment",false,false).front() as WorldEnvironment
    var sun := area.find_children("*","DirectionalLight3D",false,false).front() as DirectionalLight3D
    check(environment!=null and environment.environment!=null and environment.environment.sky!=null and sun!=null,key+" must carry real regional environment")
    var hit := landmark(key,generated.obstacles,landmark_name)
    if hit.is_empty():
        check(false,key+" no accepted prop or fallback present")
        panel.free()
        return
    var body: Node3D = hit.body
    var bounds: Vector3 = hit.size
    var set := arrange(body,bounds,generated.obstacles,terrain,generated.half_extent,key=="shed")
    check(not set.is_empty(),key+" no unobstructed camera approach")
    if set.is_empty():
        panel.free()
        return
    var figure := {}
    var detailed := false
    if not environment_only:
        figure = stage_figure(level)
        var mannequin: Node3D = figure.node
        detailed = figure.detailed
        if not detailed and "--portable-scale" not in OS.get_cmdline_user_args():
            print("FALLBACK: installed detailed operator unavailable; public unarmed scale figure used")
        mannequin.global_position = set.figure
        mannequin.look_at(set.eye*Vector3(1,0,1)+Vector3.UP*mannequin.global_position.y)
        check(absf(mannequin.position.y-terrain.elevation_at(mannequin.position))<.002,
            key+" figure foot is sampled on real terrain")
        check(mannequin.find_children("*","CollisionObject3D",true,false).is_empty(),
            key+" scale figure is visual-only")
        if detailed:
            check(visible_mesh_count(mannequin)==1,key+" only the body mesh is drawn, no equipment")
            check(figure.vertices>1000 and figure.surfaces>=2,key+" actual detailed skinned model data")
            check(absf(figure.bounds.position.y)<.003 and absf(figure.bounds.size.y-HEIGHT)<.003,
                key+" detailed art is uniformly ground-aligned and 1.80m tall")
        else:
            var crown := mannequin.get_node("Helmet") as MeshInstance3D
            check(absf(crown.position.y+crown.mesh.get_aabb().end.y*crown.scale.y-HEIGHT)<.001,
                key+" helmet crown reaches measured 1.80m")
    var camera := Camera3D.new()
    panel.add_child(camera)
    camera.current = true
    camera.near = .1
    camera.far = maxf(700.,float(generated.half_extent)*4.)
    camera.fov = 57.0
    check(absf(set.eye.y-terrain.elevation_at(set.eye)-EYE)<.002,key+" fixed first-person eye height")
    check(set.rts.y-set.eye.y>=18.,key+" distinct tactical camera altitude")
    check(panel.size==RESOLUTION,key+" capture buffer is 1080p")
    print(key," seed=",preset[0]," biome=",generator.biome," lot=",body.name,
        " source=",hit.source," footprint=",bounds," scale_anchor=",set.figure,
        " eye=",set.eye," tactical=",set.rts,
        " lighting=",sun.light_energy," sky=",environment.environment.background_mode,
        " weather=",generator.landscape.sky_state," hour=",generator.landscape.sun_hour,
        " renderer=",ProjectSettings.get_setting("rendering/renderer/rendering_method"),
        " scale=",("environment_only" if environment_only else ("detailed_user_only" if detailed else "portable")),
        " figure_vertices=",figure.get("vertices",0)," pose=",figure.get("pose","none" if environment_only else "public_stand"))
    for view in ["eye","rts"]:
        camera.look_at_from_position(set[view],set.target,Vector3.UP)
        check(camera.position.is_equal_approx(set[view]),key+" camera pose "+view)
        if capture:
            for i in 4:
                await RenderingServer.frame_post_draw
            var frame := panel.get_texture().get_image()
            if not frame or frame.is_empty() or frame.get_size()!=RESOLUTION:
                check(false,key+" missing 1080p pixel readback")
                continue
            var variant: String = "_environment_only" if environment_only else ("_detailed_user_only" if detailed else "_portable")
            var file: String = "user://meridian_proving_ground_v1_"+key+"_"+view+variant+".png"
            check(frame.save_png(file)==OK,"Could not write "+file)
            print(ProjectSettings.globalize_path(file))
    panel.free()

func landmark(key: String, obstacles: Array, landmark_name: String) -> Dictionary:
    var fallback := {}
    for item: Dictionary in obstacles:
        if not item.has("garrison"):
            continue
        var body: Node3D = item.node
        var shape := body.find_children("*","CollisionShape3D",false,false).front() as CollisionShape3D
        if not shape or not shape.shape is BoxShape3D:
            continue
        var result := {"body":body,"size":(shape.shape as BoxShape3D).size,"source":"regional fallback"}
        if fallback.is_empty():
            fallback = result
        for child in body.get_children():
            var matched := (key=="workshop" and child.name=="TownServiceWorksVisual") \
                or (key=="shed" and child.has_meta("implement_shed")) \
                or (key=="cottage" and (child.has_meta("rural_dwelling_fit") or child.has_meta("rural_facade_id")))
            if (matched and landmark_name.is_empty()) or (not landmark_name.is_empty() and child.name==landmark_name):
                result.source = String(child.name)
                return result
    print("FALLBACK: authored ",landmark_name if not landmark_name.is_empty() else key,
        " not present; first accepted regional building shown")
    return fallback

func arrange(body: Node3D,size: Vector3,obstacles: Array,terrain: TacticalTerrainServices,
        half: float, shed: bool) -> Dictionary:
    var axis_x := body.global_basis.x.normalized()
    var axis_z := body.global_basis.z.normalized()
    var center := body.global_position
    for front in [1.,-1.]:
        for flank in [1.,-1.]:
            var stands := [10.,12.,14.,16.] if shed else [6.,8.,10.,12.]
            for stand in stands:
                var eye: Vector3 = center+axis_z*front*(size.z*.5+stand)+axis_x*flank*size.x*.60
                var figure: Vector3 = center+axis_z*front*(size.z*.5+2.15)+axis_x*flank*size.x*.29
                if not clear_point(eye,obstacles,body,half) or not clear_point(figure,obstacles,body,half):
                    continue
                if flatness(figure,terrain)>.12:
                    continue
                eye.y = terrain.elevation_at(eye)+EYE
                figure.y = terrain.elevation_at(figure)
                var target := center+Vector3.UP*clampf(size.y*(.50 if shed else .41),1.45,3.35)
                var rts: Vector3 = eye+Vector3.UP*(20.+size.y)+axis_z*front*5.
                return {"eye":eye,"rts":rts,"target":target,"figure":figure}
    return {}

func clear_point(p: Vector3,obstacles: Array,ignore: Node3D,half: float) -> bool:
    if maxf(absf(p.x),absf(p.z))>=half-1.0:
        return false
    for item: Dictionary in obstacles:
        if item.get("node")==ignore:
            continue
        var c: Vector3 = item.position
        if Vector2(p.x-c.x,p.z-c.z).length()<minf(item.radius+.45,18.):
            return false
    return true

func flatness(p:Vector3,terrain:TacticalTerrainServices) -> float:
    var mid := terrain.elevation_at(p)
    var span := 0.0
    for offset in [Vector3(.21,0,.18),Vector3(-.21,0,.18),Vector3(.21,0,-.18),Vector3(-.21,0,-.18)]:
        span = maxf(span,absf(terrain.elevation_at(p+offset)-mid))
    return span

func resolved_operator() -> PackedScene:
    var registry := AssetRegistry.new()
    if not registry.load_manifest().is_empty():
        return null
    # Allow normal production visual resolution for this one lookup.
    # Do not expose the private local asset registry to region generation.
    var old := OS.get_environment("FIELD_PORTABLE")
    var had_flag := OS.has_environment("FIELD_PORTABLE")
    OS.unset_environment("FIELD_PORTABLE")
    var variant := registry.resolve_scene("rifle_squad")
    if had_flag:
        OS.set_environment("FIELD_PORTABLE",old)
    if variant and variant.resource_path.begins_with("res://assets/local_detail/"):
        return variant
    print("Production detailed lookup did not resolve local variant; default asset present: ",variant!=null)
    return null

func stage_figure(level: Node3D, allow_fallback := true) -> Dictionary:
    if operator_scene:
        var anchor := Node3D.new()
        anchor.name = "UnarmedDetailedScaleSoldier"
        var visual := operator_scene.instantiate() as Node3D
        anchor.add_child(visual)
        level.add_child(anchor)
        # This is only the production visual wrapper, never TacticalUnit.
        # The carbine is a separate mesh; omit it, rather than using the
        # portable soldier with a weapon fused into its baked geometry.
        var body := visual.find_child("sol_8_low",true,false) as MeshInstance3D
        var rig := visual.find_children("*","Skeleton3D",true,false)
        var animation := visual.find_children("*","AnimationPlayer",true,false)
        if body and body.mesh and body.skin and not rig.is_empty() and not animation.is_empty():
            var player := animation.front() as AnimationPlayer
            if player.has_animation("idle"):
                player.play("idle")
                player.seek(.25,true)
                player.pause()
                player.active = false
                for mesh_node in visual.find_children("*","MeshInstance3D",true,false):
                    if mesh_node!=body:
                        mesh_node.hide()
                (rig.front() as Skeleton3D).force_update_all_bone_transforms()
                var bounds := body.get_global_transform() * body.mesh.get_aabb()
                var count := 0
                for i in body.mesh.get_surface_count():
                    count += body.mesh.surface_get_array_len(i)

                if bounds.size.y>=1.5 and bounds.size.y<=2.25 and count>1000:
                    var ratio := HEIGHT/bounds.size.y
                    visual.scale *= ratio
                    visual.position.y -= bounds.position.y*ratio
                    var final_bounds := body.get_global_transform() * body.mesh.get_aabb()
                    return {"node":anchor,"detailed":true,"vertices":count,
                        "surfaces":body.mesh.get_surface_count(),"bounds":final_bounds,"pose":"idle@0.25s"}
        anchor.free()
    if not allow_fallback:
        return {}
    var fallback := scale_soldier()
    level.add_child(fallback)
    return {"node":fallback,"detailed":false}

func visible_mesh_count(node: Node3D) -> int:
    var count := 0
    for candidate in node.find_children("*","MeshInstance3D",true,false):
        if candidate.is_visible_in_tree():
            count += 1
    return count

func scale_soldier() -> Node3D:
    var model := Node3D.new()
    model.name = "UnarmedScaleSoldier"
    var fabric := swatch(Color("696b56"))
    var dark := swatch(Color("41433b"))
    var skin := swatch(Color("aa886b"))
    var canvas := swatch(Color("777761"))
    var boot := swatch(Color("383832"))
    oval(model,"FieldJacket",Vector3(0,1.195,.015),Vector3(.44,.51,.26),fabric)
    oval(model,"WebVest",Vector3(0,1.249,-.112),Vector3(.337,.36,.15),dark)
    oval(model,"Pack",Vector3(0,1.23,.149),Vector3(.32,.41,.20),canvas)
    oval(model,"Belt",Vector3(0,.989,.004),Vector3(.38,.094,.28),dark)
    oval(model,"Collar",Vector3(0,1.437,-.006),Vector3(.177,.12,.151),dark)
    oval(model,"Head",Vector3(0,1.605,-.023),Vector3(.164,.226,.169),skin)
    oval(model,"Helmet",Vector3(0,HEIGHT-.093,0),Vector3(.234,.186,.236),dark)
    for side: float in [-1.,1.]:
        var suffix := "L" if side<0. else "R"
        var ankle := Vector3(side*.124,.108,.025)
        var knee := Vector3(side*.109,.493,-.013)
        var hip := Vector3(side*.097,.944,.02)
        oval(model,"Boot"+suffix,Vector3(side*.124,.085,-.049),Vector3(.159,.170,.25),boot)
        limb(model,"TrouserShin"+suffix,ankle,knee,.136,fabric)
        limb(model,"TrouserThigh"+suffix,knee,hip,.177,fabric)
        var shoulder := Vector3(side*.205,1.399,.018)
        var elbow := Vector3(side*.267,1.182,-.033)
        var wrist := Vector3(side*.287,.972,-.085)
        limb(model,"UpperSleeve"+suffix,elbow,shoulder,.143,fabric)
        limb(model,"LowerSleeve"+suffix,wrist,elbow,.111,fabric)
        oval(model,"EmptyHand"+suffix,wrist-Vector3.UP*.041,Vector3(.075,.124,.073),skin)
    return model

func swatch(color: Color) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = .91
    return material

func oval(owner:Node3D,label:String,p:Vector3,size:Vector3,material:Material) -> void:
    var mesh := SphereMesh.new()
    mesh.radius = .5
    mesh.height = 1.
    mesh.radial_segments = 14
    mesh.rings = 7
    var node := part(owner,label,p,mesh,material)
    node.scale = size

func limb(owner:Node3D,label:String,a:Vector3,b:Vector3,width:float,material:Material) -> void:
    var mesh := CapsuleMesh.new()
    mesh.radius = width*.5
    mesh.height = a.distance_to(b)+width*.68
    mesh.radial_segments = 12
    mesh.rings = 5
    var node := part(owner,label,(a+b)*.5,mesh,material)
    node.quaternion = Quaternion(Vector3.UP,(b-a).normalized())

func part(owner:Node3D,label:String,p:Vector3,mesh:Mesh,material:Material) -> MeshInstance3D:
    var mesh_node := MeshInstance3D.new()
    mesh_node.name = label
    mesh_node.mesh = mesh
    mesh_node.position = p
    mesh_node.material_override = material
    owner.add_child(mesh_node)
    return mesh_node
