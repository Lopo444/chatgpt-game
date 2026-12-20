import bpy,sys,json,struct,hashlib,math
from pathlib import Path
import numpy as np
base,d=map(Path,sys.argv[sys.argv.index('--')+1:])
glb=d/'ter_spruce_mature_fold_study.glb'
src=base.read_bytes()
n=struct.unpack_from('<I',src,12)[0]
j=json.loads(src[20:20+n]); old=src[28+n:]
def read(i):
 a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]
 return np.frombuffer(old, '<f4' if a['componentType']==5126 else '<u2', a['count']*{'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']],v['byteOffset']).reshape(a['count'],-1)
def unit(a): return a/max(np.linalg.norm(a),1e-12)
p,N,uv=map(read,(4,5,6)); i=read(7).reshape(-1,4,3)
lo,hi=p.min(axis=0),p.max(axis=0)
P=[]; Q=[]; U=[]; I=[]; changed=0; tilts=[]
for k,idx in enumerate(i):
 ids=np.unique(idx)
 xy=uv[ids]; pp=p[ids]; nn=N[ids]
 uc=np.unique(xy[:,0]); vc=np.unique(xy[:,1])
 assert len(uc)==3 and len(vc)==2 and len(ids)==8,(k,xy)
 def at(u,v): return pp[np.flatnonzero(np.all(xy==[u,v],axis=1))[0]]
 a0,a1=(at(uc[0],v) for v in vc); b0,b1=(at(uc[2],v) for v in vc)
 L,R=(at(uc[1],v) for v in vc)
 a=(a0+a1)*.5; b=(b0+b1)*.5
 outward=unit(b-a); cross=unit(R-L)
 normal=unit(np.cross(outward,cross))
 up=np.array([0.,1.,0.]); ref=unit(nn.mean(axis=0))
 middle=(L+R)*.5; span=np.linalg.norm(R-L)
 locked=bool(np.any((pp==lo)|(pp==hi)))
 # V crease tapers to the unchanged centerline anchors. Lower wing remains
 # closer to the old branch; random-free variation avoids synchronized folds.
 if locked:
  I.extend(len(P)+np.searchsorted(ids,idx)); P.extend(pp); Q.extend(nn); U.extend(xy); continue
 sag=np.clip((.105+.045*math.sin(k*2.39996))*span,.013,.16)
 # Fold more across broad outward cards, less across naturally upright tufts.
 fold_sign=1 if np.dot(normal,up)>0 else -1
 ridge=middle+normal*fold_sign*sag
 ridge+=outward*(.034*span*math.sin(k*.811))
 centre=float(vc.mean())
 # Original exact stock atlas sample at each of the outer sides and at a central
 # root/tip/crease. The UV polygons join on identical endpoints.
 xynew=np.array([(uc[0],centre),(uc[1],vc[0]),(uc[1],centre),(uc[1],vc[1]),(uc[2],centre)])
 reach=.76+.035*math.sin(k*1.618); Lp=middle+(L-middle)*reach; Rp=middle+(R-middle)*reach
 ppnew=np.clip(np.array([a,Lp,ridge,Rp,b]),lo,hi)
 F=np.array([[0,1,2],[0,2,3],[2,1,4],[2,4,3]])
 gn=np.array([np.cross(ppnew[y]-ppnew[x],ppnew[z]-ppnew[x]) for x,y,z in F])
 if np.dot(gn.sum(axis=0),ref)<0:
  F=F[:,[0,2,1]]; gn=-gn
 vnorm=np.zeros((5,3))
 for f,g in zip(F,gn):
  for v in f:vnorm[v]+=g
 sm=np.array([unit(unit(q)*.33+ref*.67) for q in vnorm])
 I.extend(F+len(P)); P.extend(ppnew); Q.extend(sm); U.extend(xynew);changed+=1
 tilts.append(math.degrees(math.atan2(sag,span*.50)))
P=np.array(P,dtype='<f4'); Q=np.array(Q,dtype='<f4'); U=np.array(U,dtype='<f4'); I=np.array(I,dtype='<u2')
assert len(i)==168 and I.shape==(672,3) and np.array_equal(P.min(0),lo) and np.array_equal(P.max(0),hi)
assert np.all(np.linalg.norm(np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]]),axis=1)>1e-8)
parts=[]; offset=0
for k,v in enumerate(j['bufferViews']):
 b=v['byteOffset']; data=old[b:b+v['byteLength']]
 if 5<=k<=8:
  arr=(P,Q,U,I)[k-5]; data=arr.tobytes()
  j['accessors'][k-1]['count']=arr.size if k==8 else len(arr)
 v['byteOffset']=offset;v['byteLength']=len(data)
 parts.append(data+b'\0'*((-len(data))%4));offset+=len(parts[-1])
j['buffers'][0]['byteLength']=offset
jd=json.dumps(j,separators=(',',':')).encode();jd+=b' '*((-len(jd))%4)
result=struct.pack('<4sII',b'glTF',2,28+len(jd)+offset)+struct.pack('<I4s',len(jd),b'JSON')+jd+struct.pack('<I4s',offset,b'BIN\0')+b''.join(parts)
glb.write_bytes(result)
print('changed',changed,'pinned sprays',168-changed,'half-face angles',np.min(tilts),np.max(tilts),'vertices',len(p),len(P),'bytes',len(src),len(result),'sha256',hashlib.sha256(result).hexdigest(),flush=True)
