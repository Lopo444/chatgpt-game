import sys,math,struct,zlib,json,hashlib
from pathlib import Path
import numpy as np
src,d=map(Path,sys.argv[sys.argv.index('--')+1:])
blob=src.read_bytes(); n=struct.unpack_from('<I',blob,12)[0]; gltf=json.loads(blob[20:20+n]); binold=blob[28+n:]
def get(i):
 v=gltf['bufferViews'][i]
 return binold[v['byteOffset']:v['byteOffset']+v['byteLength']]
def sha(b):return hashlib.sha256(b).hexdigest()
leaf=next(x for x in gltf['images'] if 'spray_atlas' in x['name']); iv=leaf['bufferView']; old=get(iv)
def paeth(a,b,c):
 q=a+b-c
 pa,pb,pc=abs(q-a),abs(q-b),abs(q-c)
 return a if pa<=pb and pa<=pc else b if pb<=pc else c
def decode(p):
 chunks=[]; k=8
 while k<len(p):
  z,t=struct.unpack_from('>I4s',p,k); raw=p[k+8:k+8+z]; k+=12+z
  if t==b'IHDR':
   w,h,bits,col,_,_,interlaced=struct.unpack('>IIBBBBB',raw);assert (w,h,bits,col,interlaced)==(1024,1024,8,6,0)
  if t==b'IDAT':chunks.append(raw)
 s=zlib.decompress(b''.join(chunks)); width=w*4; rows=[]; above=bytearray(width)
 for y in range(h):
  start=y*(width+1); f=s[start]; cur=bytearray(s[start+1:start+1+width])
  if f==1:
   for x in range(4,width):cur[x]=(cur[x]+cur[x-4])&255
  elif f==2:
   cur=bytearray((v+above[x])&255 for x,v in enumerate(cur))
  elif f==3:
   for x in range(width):cur[x]=(cur[x]+(((cur[x-4] if x>=4 else 0)+above[x])//2))&255
  elif f==4:
   for x in range(width):cur[x]=(cur[x]+paeth(cur[x-4] if x>=4 else 0,above[x],above[x-4] if x>=4 else 0))&255
  else: assert f==0
  rows.append(cur);above=cur
 return np.frombuffer(b''.join(rows),np.uint8).reshape(h,w,4).copy()
def encode(a):
 def chunk(t,s):return struct.pack('>I',len(s))+t+s+struct.pack('>I',zlib.crc32(t+s)&0xffffffff)
 rows=[]; prev=np.zeros(4096,dtype=np.uint8)
 for row in a.reshape(1024,4096):
  left=np.r_[np.zeros(4,dtype=np.uint8),row[:-4]]
  options=(row,row-left,row-prev)
  pick=min(range(3),key=lambda i:int(np.minimum(options[i].astype(np.uint16),256-options[i].astype(np.uint16)).sum()))
  rows.append(bytes([pick])+options[pick].tobytes());prev=row
 return b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',1024,1024,8,6,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(rows),8))+chunk(b'IEND',b'')
a=decode(old); A=a[:,:,3]; c=a[:,:,:3].astype(np.float64); R,G,B=c.transpose(2,0,1)
l=c@np.array([.2126,.7152,.0722])
eligible=(A>=92)&(G-R>=4)&(G-B>=7)
print('Needle count',eligible.sum(),'luma percentiles',np.percentile(l[eligible],[20,50,70,85,95,99,100]),flush=True)
p70,p99=np.percentile(l[eligible],[70,99])
t=np.clip((l-(p70-5))/(p99-p70+5),0,1)
t=t*t*(3-2*t)
g=np.clip((G-R-3)/10,0,1)*np.clip((G-B-6)/13,0,1)
excess=np.maximum(l-(p70-3),0.); w=g*.56*(excess-2.4*(1-np.exp(-excess/2.4)))/np.maximum(l,1.)
# Attenuate yellow-green shoulder, tiny relative blue bias achieved by reducing
# R/G more strongly; no channel or shadow is ever brightened.
factor=1-w[:,:,None]*np.array([1.15,1.03,.51])
b=a.copy()
b[:,:,:3]=np.round(c*factor).astype(np.uint8)
assert np.array_equal(a[:,:,3],b[:,:,3]) and np.all(b[:,:,:3]<=a[:,:,:3])
assert np.array_equal(a[l<=p70-5,:3],b[l<=p70-5,:3])
txt=[]
for ak,bk in [(a[:,:,3],b[:,:,3])]:
 for mip in range(11):
  assert np.array_equal(ak,bk)
  txt.append([mip,len(ak),sha(ak.tobytes()),int((ak>=91.8).sum())])
  if len(ak)>1:
   s=len(ak)//2;ak=ak.reshape(s,2,s,2).mean((1,3));bk=bk.reshape(s,2,s,2).mean((1,3))
png=encode(b); assert np.array_equal(decode(png),b)
tuned=d/'mature_spruce_fold_needle_shoulder.png';tuned.write_bytes(png)
before=l; after=b[:,:,:3].astype(float)@np.array([.2126,.7152,.0722])
stats={'opaque_green_luma_percentiles_20_50_70_85_95_99':{k:[float(v) for v in np.round(np.percentile(values[eligible],[20,50,70,85,95,99]),2)] for k,values in [('before',before),('after',after)]},
 'opaque_green_rgb_changed':int(np.any(a[:,:,:3]!=b[:,:,:3],axis=2)[eligible].sum()),
 'source_rgba_alpha_sha256':sha(A.tobytes()),'candidate_png_sha256':sha(png),'alpha_mips':txt}
mods=[]
for k,v in enumerate(gltf['bufferViews']): mods.append(png if k==iv else get(k))
offset=0; sections=[]
for v,s in zip(gltf['bufferViews'],mods):
 v['byteOffset']=offset;v['byteLength']=len(s);sections.append(s+b'\0'*((-len(s))%4));offset+=len(sections[-1])
body=b''.join(sections);gltf['buffers'][0]['byteLength']=len(body)
j=json.dumps(gltf,separators=(',',':')).encode();j+=b' '*((-len(j))%4)
final=struct.pack('<4sII',b'glTF',2,28+len(j)+len(body))+struct.pack('<I4s',len(j),b'JSON')+j+struct.pack('<I4s',len(body),b'BIN\0')+body
for k,v in enumerate(gltf['bufferViews']):
 i=v['byteOffset']; s=body[i:i+v['byteLength']]
 assert s==(png if k==iv else mods[k])
orig=json.loads(blob[20:20+n])
assert all(orig[k]==gltf[k] for k in orig if k not in ('bufferViews','buffers'))
stats['candidate_glb_sha256']=sha(final)
(d/'ter_spruce_mature_fold_needle_shoulder.glb').write_bytes(final)
(d/'needle_shoulder_proof.json').write_text(json.dumps(stats,indent=2))
print({k:v for k,v in stats.items() if k!='alpha_mips'},flush=True)
