extends SceneTree
## Convert world-space rest deltas to the existing operator's local bone tracks.
func _initialize() -> void:
    var model = load("res://assets/local_detail/operator.glb").instantiate()
    var rig: Skeleton3D = model.find_children("*","Skeleton3D",true,false)[0]
    var data = JSON.parse_string(FileAccess.get_file_as_string(ProjectSettings.globalize_path("res://../motions.json")))
    var library := AnimationLibrary.new()
    for key in data:
        var frames: Array = data[key].frames
        var anim := Animation.new()
        anim.length = (frames.size()-1)/30.0
        if key in ["ready","aim","march","run","dash","low","sneak","flat","crawl"]:
            anim.loop_mode = Animation.LOOP_LINEAR
        var hips := anim.add_track(Animation.TYPE_POSITION_3D)
        anim.track_set_path(hips,"SWAT/Skeleton3D:mixamorig_Hips")
        var tracks := {}
        var names := []
        for i in rig.get_bone_count():
            var bone := rig.get_bone_name(i)
            var label := bone.trim_prefix("mixamorig_")
            names.append(label)
            if frames[0][1].has(label):
                var t := anim.add_track(Animation.TYPE_ROTATION_3D)
                anim.track_set_path(t,"SWAT/Skeleton3D:"+bone)
                tracks[i] = t
        assert(tracks.size()>18)
        for f in frames.size():
            var seconds := f/30.0
            var xy: Vector3 = rig.get_bone_rest(0).origin
            xy.y = maxf(0.105,xy.y*frames[f][0]+0.018)
            anim.position_track_insert_key(hips,seconds,xy)
            var world := {}
            for i in tracks:
                var a = frames[f][1][names[i]]
                var delta := Quaternion(a[0],a[1],a[2],a[3]).normalized()
                var parent := rig.get_bone_parent(i)
                var q := delta*rig.get_bone_global_rest(i).basis.get_rotation_quaternion()
                world[i] = q
                var local: Quaternion = world[parent].inverse()*q if parent>=0 else q
                anim.rotation_track_insert_key(tracks[i],seconds,local.normalized())
        library.add_animation(key,anim)
        print(key," tracks ",tracks.size()," length ",anim.length)
    var path := "res://assets/local_detail/phase4"
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))
    var result := ResourceSaver.save(library,path+"/motions.res",ResourceSaver.FLAG_COMPRESS)
    model.free()
    quit(result)
