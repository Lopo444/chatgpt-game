"""Blender -b -P tools/motion_source.py -- <Mixamo folder> <temporary JSON>"""
import bpy, sys, json, hashlib
from pathlib import Path
from mathutils import Matrix
folder, out = map(Path, sys.argv[-2:])
clips = dict(ready="Rifle Idle",aim="Rifle Aiming Idle",march="Walk With Rifle",
    run="Rifle Run",dash="Sprint Forward",low="Idle Crouching Aiming",
    sneak="Rifle Crouch Walk",flat="Prone Idle",crawl="Prone Forward",
    down="Crouch To Prone",up="Prone To Crouch Transition",
    fire="Firing Rifle",flat_fire="Prone Firing Rifle",reload="Reloading",
    low_reload="Reload crouched",flat_reload="Prone Reloading",
    walk_reload="Reload walking",run_reload="Reload running",
    hit="Hit Reaction",die="Rifle Death",back="Death From The Back",
    right="Death From Right",low_die="Crouch Death",flat_die="Prone Death")
data = {}
for key, label in clips.items():
    path = folder/(label+".fbx")
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.fps = 30
    bpy.ops.import_scene.fbx(filepath=str(path), use_anim=True)
    arm = next(o for o in scene.objects if o.type=="ARMATURE")
    first,last = map(round, arm.animation_data.action.frame_range)
    # FBX rest coordinates are already Y up. Remove the FBX importer axis conversion.
    bones = {b.name.split(":")[-1]: b for b in arm.pose.bones
             if "Hand" not in b.name or b.name.endswith("Hand")}
    hips = bones["Hips"]
    scale = hips.bone.head_local.y
    inv = {k:b.bone.matrix_local.to_quaternion().inverted() for k,b in bones.items()}
    frames = []
    for frame in range(first,last+1):
        scene.frame_set(frame)
        pose = {}
        for name,b in bones.items():
            q = b.matrix.to_quaternion() @ inv[name]
            pose[name] = [round(v,6) for v in (q.x,q.y,q.z,q.w)]
        frames.append([hips.head.y/scale,pose])
    data[key] = dict(frames=frames, file=path.name,sha256=hashlib.sha256(path.read_bytes()).hexdigest())
    print(key,len(frames),frames[0][0],flush=True)
out.write_text(json.dumps(data))
out.with_suffix(".sources.json").write_text(json.dumps({k:{a:b for a,b in v.items() if a!="frames"} for k,v in data.items()},indent=2))
