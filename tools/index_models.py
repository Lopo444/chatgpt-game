"""Read-only collection index. Run python tools/index_models.py ROOT > inventory.json"""
import hashlib, json, re, subprocess, sys, zipfile
from pathlib import Path
import tempfile
seen={}
def inspect_zip(z,names,evidence,prefix="",depth=0):
    for i in z.infolist():
        name=prefix+i.filename
        names.append(name)
        if i.flag_bits&1:
            evidence.append("Encrypted: "+name)
            continue
        if re.search("licen[cs]e|readme|attribution|copyright",i.filename,re.I):
            with z.open(i) as f:
                evidence.append(f.read(1200).decode("utf8","replace"))
        if i.filename.lower().endswith((".zip",".rar",".7z")) and depth<3 and i.file_size<1024**3:
            try:
                with tempfile.NamedTemporaryFile(delete_on_close=False) as tmp:
                    import shutil
                    with z.open(i) as src: shutil.copyfileobj(src,tmp)
                    tmp.close()
                    if zipfile.is_zipfile(tmp.name):
                        with zipfile.ZipFile(tmp.name) as child:
                            inspect_zip(child,names,evidence,name+"!",depth+1)
                    else:
                        names.extend(name+"!"+n for n in subprocess.check_output(["tar","-tf",tmp.name],timeout=40).decode(errors="replace").splitlines())
            except (OSError,RuntimeError,zipfile.BadZipFile,subprocess.SubprocessError) as err:
                evidence.append(name+" "+str(err))

groups={'air':'apache|ah-|mig|su-|jet|aircraft|helicopter|f-\\d|plane|hawk','infantry':'soldier|infantry|marine|uniform|animat|operator','weapon':'ak|rifle|pistol|gun|ar-','environment':'tree|house|building|city|school|grass|town|road|forest|apartment','naval':'ship|boat|carrier','armor':'mbt|tank|t-?\\d|bmp|bradley|abrams|leopard|btr'}
def index(p):
    with p.open('rb') as f:
        head=f.read(12)
        f.seek(0)
        digest=hashlib.file_digest(f,'sha256').hexdigest()
    kind=next((v for k,v in [(b'PK','zip'),(b'Rar!','rar'),(b'glTF','glb'),(b'Kaydara','fbx'),(b'BLENDER','blend')] if head.startswith(k)),p.suffix.lower()[1:])
    names=[p.name]
    evidence=[]
    if kind=='zip':
        with zipfile.ZipFile(p) as z:
            names=[]
            inspect_zip(z,names,evidence)
    elif kind=='rar':
        names=subprocess.check_output(['tar','-tf',str(p)]).decode(errors='replace').splitlines()
    cat=next((k for k,v in groups.items() if re.search(v,str(p).lower())),'review')
    def select(pat):
        return [n for n in names if re.search(pat,n,re.I)]
    return dict(path=str(p),identity_hint=p.stem,format_hint=kind,sha256=digest,duplicate=seen.setdefault(digest,str(p)) if digest in seen else remember(digest,p),
        use_hint=cat,priority='review' if evidence else 'hold',license='unverified',evidence=evidence,
        models=select(r'\.(obj|blend\d*|fbx|glb|gltf|dae|max|3ds|stl|usd\w*|abc|ply|xps|ma|mb|bvh)$'),
        textures=select(r'\.(jpg|jpeg|png|tga|dds|webp|tiff?|exr|bmp)$'),materials=select(r'\.mtl$'),
        nested=select(r'\.(zip|7z|rar)$'),members=names,status='inspected listing',meshes=None,faces=None,dimensions=None,animations=None,dependencies=None,compatibility=None)
def remember(digest,p):
    seen[digest]=str(p)
rows=[]
for p in sorted(Path(sys.argv[1]).rglob('*')):
    if p.is_file():
        try: rows.append(index(p))
        except (OSError,zipfile.BadZipFile,subprocess.CalledProcessError,RuntimeError) as e:
            rows.append(dict(path=str(p),status='blocked',error=str(e)))
print(json.dumps(rows,indent=1))
