"""Read model metadata without executing imported scripts or extracting archive paths."""
import subprocess, tempfile
import hashlib, io, json, re, struct, sys, zipfile, zlib
from pathlib import Path

def rar_member(p,name):
    return subprocess.check_output(["tar","-xOf",str(p),"--",name],timeout=45,stdin=subprocess.DEVNULL)

def read_member(p, name):
    if not zipfile.is_zipfile(p):
        if p.suffix.lower()=='.rar':return rar_member(p,name)
        if p.name!=name: raise ValueError('non-ZIP container')
        return p.read_bytes()
    source=p
    for piece in name.split('!'):
        if isinstance(source,io.BytesIO) and not zipfile.is_zipfile(source):
            with tempfile.NamedTemporaryFile(delete_on_close=False) as f:
                f.write(source.getvalue())
                f.close()
                return rar_member(f.name,piece)
        with zipfile.ZipFile(source) as z:
            if z.getinfo(piece).file_size>750_000_000: raise ValueError('size limit')
            data=z.read(piece)
            source=io.BytesIO(data)
    return data

def fbx(data,row):
    big=struct.unpack_from('<I',data,23)[0]>=7500
    layout=struct.Struct('<QQQB' if big else '<IIIB')
    counts=dict(meshes=0,faces=0,materials=0,animations=0)
    def visit(pos,limit,depth):
        if depth>12:return
        while pos+layout.size<=limit:
            end,number,length,n=layout.unpack_from(data,pos)
            if not end:return
            if end<=pos or end>limit:raise ValueError('invalid FBX offsets')
            start=pos+layout.size
            key=data[start:start+n]
            a=start+n
            if key==b'PolygonVertexIndex' and data[a:a+1]==b'i':
                size,enc,packed=struct.unpack_from('<III',data,a+1)
                payload=data[a+13:a+13+packed]
                if enc:payload=zlib.decompressobj().decompress(payload,256_000_000)
                if len(payload)!=size*4:raise ValueError('index buffer size')
                counts['faces']+=sum(b>=128 for b in payload[3::4])
                counts['meshes']+=1
            if key==b'Material':counts['materials']+=1
            if key==b'AnimationStack':counts['animations']+=1
            if key in (b'Objects',b'Geometry'):visit(a+length,end,depth+1)
            pos=end
    visit(27,len(data),0)
    row.update(counts)

def measure(data,row):
    row['sha256']=hashlib.sha256(data).hexdigest()
    if data.startswith(b'Kaydara FBX Binary'):
        row['format']='binary FBX'
        fbx(data,row)
    elif data.startswith(b'glTF') or data.lstrip().startswith(b'{'):
        if data.startswith(b'glTF'):
            data=data[20:20+int.from_bytes(data[12:16],'little')]
        g=json.loads(data)
        row.update(format='glTF',**{k:len(g.get(k,[])) for k in ['meshes','animations','materials','textures']})
        row['external']=[i['uri'] for i in g.get('buffers',[])+g.get('images',[]) if 'uri' in i and not i['uri'].startswith('data:')]
        row['triangles']=sum(g['accessors'][prim.get('indices',prim['attributes']['POSITION'])]['count']//3 for m in g.get('meshes',[]) for prim in m['primitives'] if prim.get('mode',4)==4)
        row['local_bounds']=[(a['min'],a['max']) for a in g.get('accessors',[]) if a['type']=='VEC3' and 'min' in a][:8]
    elif row['name'].lower().endswith('.obj') and re.search(rb'(?m)^v\s',data):
        row.update(format='OBJ',faces=data.count(b'\nf '),objects=data.count(b'\no '),animations=0,materials=len(set(re.findall(rb'(?m)^usemtl (.+)$',data))))
        lo=[float('inf')]*3;hi=[-float('inf')]*3
        for m in re.finditer(rb'(?m)^v[ \t]+(\S+)\s+(\S+)\s+(\S+)',data):
            for j,x in enumerate(map(float,m.groups())):
                if x<lo[j]:lo[j]=x
                if x>hi[j]:hi[j]=x
        if hi[0]>=lo[0]:row['source_dimensions']=[b-a for a,b in zip(lo,hi)]
    elif b'<COLLADA' in data[:4096]:
        row.update(format='Collada',meshes=data.count(b'<mesh>'),materials=data.count(b'<material '),animations=data.count(b'<animation '))
    else:row['status']='listing only'

rows=json.loads(Path(sys.argv[1]).read_text(encoding='utf-8-sig'))
known={}
cache={}
if len(sys.argv)>3:
    for old in json.loads(Path(sys.argv[3]).read_text()):
        for detail in old.get("details",[]):
            if detail["status"]!="blocked":
                cache[old["sha256"],detail["name"]]=detail

for record in rows:
    if 'models' not in record:continue
    members=record["members"]
    directories={n.rsplit("/",1)[0] for n in members if "/" in n}
    record["models"]=[n for n in members if n not in directories and (n in record["models"] or n.lower().endswith((".wrl",".igs",".sldprt",".jas")))]
    details=record["details"]=[]
    if 'CC-BY-4.0' in str(record['evidence']):record['license']='CC BY 4.0 declared, verify provenance'
    for name in record['models']:
        item=dict(name=name,status='metadata only')
        details.append(item)
        try:
            cached=cache.get((record['sha256'],name))
            if cached:
                item.update(cached)
                item.pop('same_content',None)
            else:measure(read_member(Path(record['path']),name),item)
            key=item['sha256']
            if key in known:item['same_content']=known[key]
            else:known[key]=record['path']+'!'+name
        except (subprocess.SubprocessError,ValueError,KeyError,IndexError,struct.error,RuntimeError,OSError,zipfile.BadZipFile,zlib.error) as err:
            item.update(status='blocked',reason=str(err))
    print(record['identity_hint'],flush=True)
Path(sys.argv[2]).write_text(json.dumps(rows,indent=1))
