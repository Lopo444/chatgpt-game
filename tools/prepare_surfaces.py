"""Build the private runtime surface library. Python 3.13, numpy, Pillow, opencv-python-headless."""
import os,sys,zipfile,hashlib,json,io
from pathlib import Path
os.environ['OPENCV_IO_ENABLE_OPENEXR']='1'
import numpy as np
import cv2,OpenEXR,tempfile
from PIL import Image
cv2.setNumThreads(4)
out=Path('assets/local_detail/surfaces')
out.mkdir(exist_ok=True,parents=True)
inventory={}
def digest(p):
    with p.open('rb') as f:return hashlib.file_digest(f,'sha256').hexdigest()
def decode(raw,suffix):
    if suffix=='.exr':
        with tempfile.TemporaryDirectory() as tmp:
            p=Path(tmp)/'input.exr'
            p.write_bytes(raw)
            with OpenEXR.File(str(p)) as f:
                return next(iter(f.channels().values())).pixels.astype(np.float32)
    if suffix=='.tga':
        im=Image.open(io.BytesIO(raw))
        return np.asarray(im.convert('RGBA' if 'A' in im.getbands() else 'RGB'))
    img=cv2.imdecode(np.frombuffer(raw,np.uint8),cv2.IMREAD_UNCHANGED)
    if img is None:raise ValueError(suffix)
    if img.ndim==3:return cv2.cvtColor(img,cv2.COLOR_BGRA2RGBA if img.shape[2]==4 else cv2.COLOR_BGR2RGB)
    return img
def build(path):
    category=path.parent.name
    name=path.name.split('_4k')[0] if category!='Blood' else 'blood'
    size=2048 if name in ['grass_ground','asphalt_02','forest_ground_06','brick_wall_02'] else 1024
    tile={'Buildings':3,'Military':2,'Vegetation':2,'Rubble':3,'Blood':.58,'Roads':4,'Terrain':5,'HDRI':None}[category]
    row=dict(source=category+'/'+path.name,sha256=digest(path),maps={},tile_m_assumed=tile,rights='Private transfer only. No license file identified.',category=category)
    inventory[name]=row
    if path.suffix=='.exr':
        sky=decode(path.read_bytes(),'.exr')[:,:,:3][:,:,::-1]
        row['maps']['sky']=dict(size=list(sky.shape),space='linear HDR')
        cv2.imwrite(str(out/'sky.hdr'),cv2.resize(sky,(1024,512),interpolation=cv2.INTER_AREA))
        return
    inputs={}
    with zipfile.ZipFile(path) as z:
        for item in z.namelist():
            ext=Path(item).suffix.lower()
            if ext not in ['.tga','.exr','.jpg','.png']:continue
            kind=Path(item).stem.rsplit('_',1)[-1] if category=='Blood' else Path(item).stem.removeprefix(name+'_').removesuffix('_4k')
            raw=z.read(item)
            if ext=='.exr' and raw[:4]!=bytes.fromhex('762f3101'):
                row['maps'][kind]={'member':item,'error':'not EXR','bytes':len(raw)}
                continue
            im=decode(raw,ext)
            row['maps'][kind]=dict(member=item,size=list(im.shape),dtype=str(im.dtype),space='sRGB' if kind in ('basecolor','diff','col_01') else 'linear',alpha=im.ndim==3 and im.shape[2]==4)
            small=cv2.resize(im,(size,size),interpolation=cv2.INTER_AREA)
            if small.dtype==np.uint16:small=(small/257).astype(np.uint8)
            if small.dtype!=np.uint8:small=np.clip(small*255+.5,0,255).astype(np.uint8)
            inputs[kind]=small
            del im
    def plane(k,default):
        v=inputs.get(k)
        if v is None:return np.full((size,size),default,np.uint8)
        return v if v.ndim==2 else v[:,:,0]
    row['runtime_size']=size
    if name=='blood':
        opacity=plane('opacity',0)
        row['opacity_range']=[int(opacity.min()),int(opacity.max())]
        row['opacity_coverage']=float((opacity>50).mean())
        Image.fromarray(np.dstack([inputs['basecolor'][:,:,:3],opacity])).save(out/'blood.png')
        return
    color=inputs.get('diff',inputs.get('col_01'))
    Image.fromarray(color[:,:,:3]).save(out/(name+'_color.jpg'),quality=92)
    # Two tangent-space normal components, roughness and inverse metallic. Rebuild positive Z in shader.
    if 'nor_gl' not in inputs:
        height=plane('disp',128).astype(np.float32)/255
        dy,dx=np.gradient(height)
        v=np.dstack([-dx*4,dy*4,np.ones_like(dx)])
        inputs['nor_gl']=np.uint8(127.5+127.5*v/np.linalg.norm(v,axis=2,keepdims=True))
        row['repair']='Derived OpenGL normal from displacement'
    normal=inputs['nor_gl']
    packed=np.dstack((normal[:,:,0],normal[:,:,1],plane('rough',200),255-plane('metal',0)))
    Image.fromarray(packed).save(out/(name+'_data.png'),compress_level=2)
    row['normal']='OpenGL +Y'
    row['rough_mean']=float(packed[:,:,2].mean()/255)
    row['metal_mean']=float(1-packed[:,:,3].mean()/255)
for path in sorted(Path(sys.argv[1]).rglob('*')):
    if path.suffix.lower() not in ('.zip','.exr'):continue
    print(path.name,flush=True)
    build(path)
    (out/"inventory.json").write_text(json.dumps(inventory,indent=2))
(out/'inventory.json').write_text(json.dumps(inventory,indent=2))

for file in out.iterdir():
    if file.suffix not in ('.hdr','.jpg','.png'):continue
    options=Path(str(file)+'.import')
    if not options.exists():
        options.write_text('[remap]\nimporter="texture"\ntype="CompressedTexture2D"\n[params]\ncompress/mode=2\ncompress/normal_map=0\ncompress/channel_pack=1\nmipmaps/generate=true\nprocess/fix_alpha_border=false\ndetect_3d/compress_to=0\n')
