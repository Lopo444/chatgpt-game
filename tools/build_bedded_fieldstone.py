"""Rebuild a bedded fieldstone from the reviewed public Rock 08 bake/mesh.

Run Blender in background (numpy is bundled): blender -b --threads 2
 --python-exit-code 1 --python thisfile -- STOCK.glb CANDIDATE.glb
Only positions and their normal/tangent frame are changed. No external inputs.
"""
import json,struct,sys,hashlib
from pathlib import Path
import numpy as np
stock,target=map(Path,sys.argv[sys.argv.index('--')+1:])
raw=stock.read_bytes()
size=struct.unpack_from('<I',raw,12)[0]
meta=json.loads(raw[20:20+size]); offsets=meta['bufferViews']; data=raw[28+size:]
def field(i,width,dtype='<f4'):
 v=offsets[i]
 return np.frombuffer(data,dtype,v['byteLength']//np.dtype(dtype).itemsize,v['byteOffset']).reshape(-1,width)
P,N,U,T=map(lambda args:field(*args),[(0,3),(1,3),(2,2),(3,4)])
F=field(4,3,'<u2')
assert P.shape==(494,3) and len(F)==638 and len(meta['images'])==2
p=P.astype(np.float64); lo=p.min(axis=0);hi=p.max(axis=0)
assert np.allclose(lo,[-.5356003,-.6871723,-.499959],atol=1e-6)
assert np.allclose(hi,[.5922225,.61636984,.52675647],atol=1e-6)
def sm(v):
 v=np.clip(v,0,1)
 return v*v*(3-2*v)
def deform(q):
 x,y,z=q.T
 # A slanting stack of two local bedding planes. The higher side is near
 # positive X; the jagged flank naturally steps down toward its opposite.
 a=.88*x+.475*z
 b=-.475*x+.88*z
 cap=sm((y-.105)/.245)
 foot=sm((y-.08)/.21)
 uplift=.091*np.tanh((a+.115)/.135)-.035*np.sin(7.1*b+2.7*a)
 cleft=-.060*np.exp(-((a-.12-.16*b)/.12)**2)*sm((y-.22)/.24)
 dy=cap*(uplift+cleft)
 # Differential wear expands the lower cap lip more than the crown. The
 # erosion phase shifts in depth, so it reads as rock rather than a ring.
 phase=y-.29-.112*a+.057*np.sin(b*5.)
 thin=np.exp(-((phase+.016)/.072)**2)
 wear=np.exp(-((phase-.091)/.096)**2)
 dx=foot*((.119*thin-.046*wear)*np.tanh(a*4.3)+.070*cap*np.tanh((b+.052)/.145))
 dz=foot*((.125*thin-.036*wear)*np.tanh((b-.020)*4.65)-.055*cap*np.tanh((a-.19)/.13))
 d=np.stack((dx,dy,dz),axis=1)
 distance=np.where(d>=0,hi-q,q-lo)
 # Smoothly extinguish any outward displacement at an existing extremum.
 # Limit also removes shared boundary-axis perturbations on exact extrema.
 d *= .80*sm(np.clip(np.minimum(q-lo,hi-q)/.19,0,1))
 d=np.copysign(np.minimum(np.abs(d),np.maximum(distance,0)*.90),d)
 return q+d
Q=deform(p).astype('<f4')
assert np.array_equal(Q.min(axis=0),P.min(axis=0)) and np.array_equal(Q.max(axis=0),P.max(axis=0))
assert np.array_equal(Q[P[:,1]<=.08],P[P[:,1]<=.08])
D=np.eye(3)*.00013
J=np.stack([(deform(p+v)-deform(p-v))/(2*.00013) for v in D],axis=2)
print("Jacobian min",np.linalg.det(J).min(),"at",p[np.argmin(np.linalg.det(J))],flush=True); assert np.linalg.det(J).min()>.15
norms=np.linalg.solve(J.transpose(0,2,1),N.astype(float)[...,None])[...,0]
norms/=np.linalg.norm(norms,axis=1)[:,None]
tang=np.einsum('nij,nj->ni',J,T[:,:3])
tang-=norms*np.einsum('ij,ij->i',tang,norms)[:,None]
tang/=np.linalg.norm(tang,axis=1)[:,None]
new_t=np.c_[tang,T[:,3]].astype('<f4')
norms=norms.astype('<f4')
unchanged=(P[:,1]<=.07985)
norms[unchanged]=N[unchanged];new_t[unchanged]=T[unchanged]
def cross(v):return np.cross(v[F[:,1]]-v[F[:,0]],v[F[:,2]]-v[F[:,0]])
o,c=cross(P),cross(Q)
winding=np.einsum('ij,ij->i',o,c)/(np.linalg.norm(o,axis=1)*np.linalg.norm(c,axis=1))
print("winding",winding.min(),"min area",np.linalg.norm(c,axis=1).min(),"max displacement",np.linalg.norm(Q-P,axis=1).max(),flush=True); assert winding.min()>.55 and np.linalg.norm(c,axis=1).min()>1e-7
change=np.linalg.norm(Q-P,axis=1)
assert change.max()>.075 and np.count_nonzero(change>.023)>=55
out=bytearray(raw)
for i,a in [(0,Q),(1,norms),(3,new_t)]:
 at=28+size+offsets[i]['byteOffset']; k=offsets[i]['byteLength']
 assert a.nbytes==k
 out[at:at+k]=a.tobytes()
target.write_bytes(out)
print('triangles',len(F),'vertices',len(Q),'fixed foot',int(unchanged.sum()),'max displacement',float(change.max()),
 'n>23mm',int((change>.023).sum()),'min face cosine',float(winding.min()),'output SHA256',hashlib.sha256(out).hexdigest(),flush=True)
