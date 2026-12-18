"""Local build for the owner's three attributed source packs.
Run in Python for textures, then in Blender with --background --factory-startup
--disable-autoexec --python tools/build_field_arms.py from the game directory.
"""
import hashlib
import math
from pathlib import Path
from zipfile import ZipFile
import os
import sys

SOURCE = Path(os.environ.get("FIELD_ARM_SOURCES", "C:/WT MODELS"))
STAGING = Path(os.environ.get("FIELD_ARM_STAGE", "../6cwork")).resolve()
OUTPUT = Path("assets/local_detail/arms").resolve()
EDIT = STAGING / "source"
PACKS = {"rifle":"m4a1-sopmod-block-ii", "pistol":"9mm-pistol-beretta-92x-performance",
         "hands":"m4-fps-weapon-animations-pack-v1"}
OUTPUT.mkdir(exist_ok=True)
EDIT.mkdir(parents=True, exist_ok=True)


def textures():
    from PIL import Image, ImageOps
    for model, filename in PACKS.items():
        archive = SOURCE / (filename+".zip")
        print(filename, hashlib.sha256(archive.read_bytes()).hexdigest())
        with ZipFile(archive) as z:
            for name in z.namelist():
                if name.startswith(("source/","textures/")) and len(name.split("/"))==2 and name.endswith((".png",".jpg",".fbx")):
                    z.extract(name, STAGING / model)
        root = STAGING / model / "textures"
        for path in sorted(root.iterdir()):
            if not path.stem.endswith(("_BaseColor","_D")):
                continue
            key = path.stem.rsplit("_",1)[0]
            if key in ("Bullet","Bullet5.56x45mm","M4"):
                continue
            out = key.replace("Beretta92x_", "92X_")
            size = 2048 if key in ("Main","Main2","Scope","Beretta92x_Frame","Beretta92x_Slide","Glove") else 1024
            def read(p):
                with Image.open(p) as src:
                    src.thumbnail((size,size),Image.Resampling.LANCZOS)
                    return src.convert("RGB")
            base = read(path)
            base.save(OUTPUT / (out+"_color.jpg"), quality=95,subsampling=0)
            suffix = {"rifle":"Normal","pistol":"NormalGL","hands":"N"}[model]
            normal = read(root / (key+"_"+suffix+".png"))
            normal.save(OUTPUT/(out+"_normal.png"),compress_level=2)
            if model!="hands":
                def mask(name):
                    return read(root/(key+"_"+name+".png")).convert("L").resize(base.size)
                ao = mask("AO") if model=="pistol" else Image.new("L",base.size,255)
                Image.merge("RGB",(ao,mask("Roughness"),mask("Metallic"))).save(OUTPUT/(out+"_orm.png"),compress_level=2)


def geometry():
    import bpy, bmesh
    from mathutils import Matrix
    for key in PACKS:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        path = next((STAGING/key).glob("source/*.fbx"))
        bpy.ops.import_scene.fbx(filepath=str(path),use_image_search=False)
        scene = bpy.context.scene
        if key=="hands":
            bpy.data.objects["Armature"].animation_data.action = bpy.data.actions["Armature|Idle|BaseLayer"]
            scene.frame_set(226)
        bpy.ops.wm.save_as_mainfile(filepath=str(EDIT/("inf_"+key+"_v01.blend")))
        dg = bpy.context.evaluated_depsgraph_get()
        # Blender -Y to Godot -Z. Grip at the local origin, bore parallel to Z.
        origin = {"rifle":(.0043,.105,.065),"pistol":(0,.052,.05),"hands":(-.057,-.070,1.466)}[key]
        transform = Matrix.Rotation(math.pi,4,"Z") @ Matrix.Translation(tuple(-x for x in origin))
        result = []
        for obj in list(scene.objects):
            if obj.type!="MESH":
                continue
            name = obj.name
            if key=="pistol" and "." in name or key=="rifle" and name in ("Mag","Bullet"):
                continue
            if key=="hands" and name!="Hand_Mesh":
                continue
            aliases = {"Cylinder.001":"Optic","Cylinder.002":"GlassLens","highpoly":"Suppressor",
                       "Handguard / remake.011":"Handguard","Handguard / remake.001":"HandguardInset",
                       "EmptyMag":"MagazineBody","PEQ15":"Laser","Muzzle_Device":"Crown"}
            for side in (["Left","Right"] if key=="hands" else [""]):
                evaluated = obj.evaluated_get(dg)
                mesh = bpy.data.meshes.new_from_object(evaluated,depsgraph=dg)
                if side:
                    bm = bmesh.new()
                    bm.from_mesh(mesh)
                    bm.verts.ensure_lookup_table()
                    reject = [bm.verts[v.index] for v in mesh.vertices if v.groups and not obj.vertex_groups[max(v.groups,key=lambda g:g.weight).group].name.startswith(side)]
                    bmesh.ops.delete(bm,geom=reject,context="VERTS")
                    bm.to_mesh(mesh)
                    bm.free()
                mesh.transform(transform @ evaluated.matrix_world)
                mesh.update()
                node = bpy.data.objects.new("FP_"+(side or aliases.get(name,name)),mesh)
                scene.collection.objects.link(node)
                result.append(node)
        for m in bpy.data.materials:
            if m.node_tree:
                for node in list(m.node_tree.nodes):
                    if node.type=="TEX_IMAGE":
                        m.node_tree.nodes.remove(node)
        bpy.ops.object.select_all(action="DESELECT")
        for o in result:
            o.select_set(True)
            print("FIELD",o.name,len(o.data.polygons))
        bpy.ops.export_scene.gltf(filepath=str(OUTPUT/(key+".glb")),use_selection=True,
            export_format="GLB",export_yup=True,export_materials="EXPORT",export_skins=False,
            export_animations=False,export_tangents=True,export_cameras=False,export_lights=False)


def import_flags():
    """Apply once after Godot has made the local texture sidecars."""
    files = [p for p in OUTPUT.glob("*.import") if p.name.endswith((".jpg.import",".png.import"))]
    if not files:
        raise RuntimeError("Run a Godot editor import first")
    for path in files:
        text = path.read_text()
        flags = text.replace("mipmaps/generate=false","mipmaps/generate=true").replace("compress/mode=0","compress/mode=2")
        if "_normal" in path.name:
            flags = flags.replace("compress/normal_map=0","compress/normal_map=1")
        if flags != text:
            path.write_text(flags)


if __name__ == "__main__":
    if "--mipmaps" in sys.argv:
        import_flags()
        sys.exit(0)
    try:
        import bpy
    except ImportError:
        textures()
    else:
        geometry()
