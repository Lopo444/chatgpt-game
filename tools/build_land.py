"""Run in Blender with --background --factory-startup --disable-autoexec.
The source zips remain untouched. Never add local outputs to the game repo.
"""
from pathlib import Path
import sys,os,zipfile,hashlib,json,shutil
import bpy
work=Path(os.getenv("LAND_STAGE","../land_stage")).resolve()
source=Path(os.getenv("LAND_SOURCES","C:/NEW MODELS"))
out=Path("assets/local_detail/land").resolve()
out.mkdir(exist_ok=True)
plants="grass_medium_01 fern_02 shrub_02 fir_sapling_medium mossy_rock".split()
maps="Grass001 forest_ground_06 brown_mud_03 sand_01 rock_08 snow_02 asphalt_06 brick_gravel concrete roof_tiles brick_wall_04 damaged_plaster exterior_wall_cladding_03".split()

def stage():
    docs={}
    for key in plants+maps:
        f=next(f for d in ["Foliage","More textures"] for f in (source/d).glob(key+"_*.zip"))
        docs[f.name]=hashlib.sha256(f.read_bytes()).hexdigest()
        dest=work/key
        dest.mkdir(parents=True,exist_ok=True)
        with zipfile.ZipFile(f) as z:
            for n in z.namelist():
                if key in plants or any(t in n for t in ("_diff","_nor_gl","_disp","_rough","_Color","_NormalGL","_Roughness","_Displacement")):
                    if not (dest/n).exists(): z.extract(n,dest)
    hdr=source/"More textures"/"snowy_hillside_4k.hdr"
    docs[hdr.name]=hashlib.sha256(hdr.read_bytes()).hexdigest()
    (out/"sources.json").write_text(json.dumps(docs,indent=2))
    (work/"sources.json").write_text(json.dumps(docs,indent=2))
if "--stage" in sys.argv:
    stage()
def convert():
    import numpy as np
    sys.path.insert(0,os.getenv("LAND_PIL","../texlibs"))
    from PIL import Image
    def read(f,size):
        if f.suffix==".exr":
            src=bpy.data.images.load(str(f))
            src.colorspace_settings.name="Non-Color"
            src.scale(size,size)
            data=np.empty(size*size*4,dtype=np.float32)
            src.pixels.foreach_get(data)
            bpy.data.images.remove(src)
            return Image.fromarray((np.clip(data.reshape(size,size,4)[::-1,:,:3],0,1)*255+.5).astype("uint8"))
        with Image.open(f) as img:
            return img.convert("RGB").resize((size,size),Image.Resampling.LANCZOS)
    for key in maps+["mossy_rock"]:
        files=list((work/key).rglob("*.*"))
        size=2048 if key in maps[:3] else 1024
        def channel(tags):
            return next((p for p in files if any(t in p.name for t in tags)),None)
        color=read(channel(["_diff","_Color"]),size)
        color.save(out/(key+".jpg"),quality=92)
        normal=read(channel(["_nor_gl","_NormalGL"]),size)
        h=channel(["_disp","_Displacement"])
        r=channel(["_rough","_Roughness"])
        rough=read(r,size).getchannel(0) if r else Image.new("L",(size,size),222)
        depth=read(h,size).getchannel(0) if h else color.convert("L")
        Image.merge("RGBA",(*normal.split()[:2],rough,depth)).save(out/(key+"_mask.png"),compress_level=1)
        print("MAP",key,flush=True)
    for key in plants[:-1]:
        for file in (work/key).rglob("*_diff_4k.*"):
            if "_dry_" in file.name: continue
            base=file.name.split("_diff")[0]
            alpha=file.with_name(base+"_alpha_4k.png")
            size=1024 if key!="grass_medium_01" else 512
            color=read(file,size)
            if alpha.exists(): color.putalpha(read(alpha,size).getchannel(0))
            color.save(out/(base+".png"))
    shutil.copyfile(source/"More textures"/"snowy_hillside_4k.hdr",out/"winter.hdr")

def models():
    from mathutils import Matrix,Vector
    for key,model in zip(plants,["grass_medium_01_large_a_LOD2","fern_02_a","shrub_02_b_LOD2","fir_sapling_medium_a_LOD2"]):
        bpy.ops.wm.open_mainfile(filepath=str(next((work/key).rglob("*.blend"))),load_ui=False,use_scripts=False)
        obj=bpy.data.objects.get(model)
        if not obj:
            obj=min([o for o in bpy.context.scene.objects if o.type=="MESH" and o.name.startswith(key) and len(o.data.polygons)>50],key=lambda o:abs(len(o.data.polygons)-(2000 if "fir" in key else 300)))
        if "--fir-only" in sys.argv and key!="fir_sapling_medium":
            continue
        mesh=obj.data.copy()
        # This fir stores UVMap as a vector attribute. glTF only exports UV layers.
        if not mesh.uv_layers:
            src=mesh.attributes["UVMap"]
            assert src.domain=="CORNER"
            coords=[tuple(item.vector[:2]) for item in src.data]
            mesh.attributes.remove(src)
            uv=mesh.uv_layers.new(name="UVMap")
            for i,coord in enumerate(coords):
                uv.uv[i].vector=coord
        assert mesh.uv_layers.active is not None
        mesh.transform(obj.matrix_world)
        pts=[v.co for v in mesh.vertices]
        offset=Vector((sum(x.x for x in pts)/len(pts),sum(x.y for x in pts)/len(pts),min(x.z for x in pts)))
        mesh.transform(Matrix.Translation(-offset))
        slots=[m.name if m else key for m in mesh.materials]
        for o in list(bpy.context.scene.objects):
            bpy.data.objects.remove(o,do_unlink=True)
        dest=bpy.data.objects.new("FieldPlant",mesh)
        bpy.context.scene.collection.objects.link(dest)
        for i,label in enumerate(slots):
            mat=bpy.data.materials.new("Plant_"+label)
            mesh.materials[i]=mat
        dest.select_set(True)
        bpy.context.view_layer.objects.active=dest
        print("FIELD",key,len(mesh.polygons),slots,flush=True)
        bpy.ops.export_scene.gltf(filepath=str(out/(key+".glb")),use_selection=True,export_format="GLB",export_animations=False,export_skins=False,export_materials="EXPORT")
if "--maps" in sys.argv: convert()
if "--meshes" in sys.argv: models()
def sampling():
    for f in out.glob("*.import"):
        if f.name.endswith((".jpg.import",".png.import")):
            text=f.read_text().replace("mipmaps/generate=false","mipmaps/generate=true").replace("compress/mode=0","compress/mode=2")
            if "_mask" in f.name:
                text=text.replace("process/fix_alpha_border=true","process/fix_alpha_border=false")
            if text!=f.read_text(): f.write_text(text)
if "--sampling" in sys.argv: sampling()
