"""Build reusable facade inserts, industrial buildings and low-profile debris."""
import sys,random,math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent))
from field_geometry import start,part,solid,rod,finish,export
random.seed(47)
start()
part('Warehouse')
solid((0,0,2.66),(7.98,7.98,5.32),'80796d')
for side in range(4):
    a=side*math.pi/2
    def face(x,y,z,w,d,h,c):
        solid((x*math.cos(a)-y*math.sin(a),x*math.sin(a)+y*math.cos(a),z),(w,d,h),c,rot=(0,0,a))
    for j in range(33):
        face((j-16)*.246,4,3.43,.055,.055,3.76,'a6a299')
    for j in range(5):
        face((j-2)*1.96,4.023,2.72,.115,.14,5.44,'414a4b')
    for z in (.26,1.58,5.28):
        face(0,4.03,z,8.17,.11,.18,'5d5d57')
    if side%2==0:
        face(0,4.09,1.59,3.55,.09,3.18,'3c4749')
        for i in range(17):
            face(0,4.15,.13+.176*i,3.44,.06,.134,'697573')
        face(0,4.33,3.34,3.98,.87,.13,'474845')
        for s in (-1,1):
            face(s*1.76,4.16,1.55,.107,.13,3.12,'a38745')
    for x in (-2.65,-.9,.9,2.65):
        face(x,4.09,4.24,1.6,.13,1.13,'242e31')
        for i in range(4):
            face(x+(i-1.5)*.38,4.167,4.24,.34,.03,.99,random.choice(['455656','546261','445152']))
        face(x,4.19,4.26,1.6,.04,.038,'232e2a')
for s in (-1,1):
    solid((s*2.06,0,5.64),(4.18,8.48,.21),'515758',rot=(0,s*.15,0))
    for j in range(27):
        solid((s*2.06,j*.313-4.07,5.76),(4.18,.034,.05),'737676',rot=(0,s*.15,0))
    rod((s*2.7,1,5.5),(s*2.7,1,6.26),.238,'545956')
    rod((s*2.7,1,6.26),(s*2.7,1,6.36),.31,'373b39')
finish()
export('buildings/bld_depot_v02')
start()
part('Inserts')
for s in (-1,1):
    solid((0,4.12*s,1.04),(1.32,.19,2.08),'4d453c')
    solid((0,4.224*s,1.16),(1.14,.04,1.83),'303735')
    solid((0,4.26*s,1.53),(.86,.05,.54),'536569')
    solid((0,4.39*s,2.14),(1.75,.95,.12),'65665d')
    solid((0,4.29*s,.096),(1.56,.62,.19),'797673')
    for x,y in [(2.53*s,4.15*s),(4.15*s,0)]:
        w,d=(1.15,.21) if y else (.21,1.15)
        solid((x,y,1.46),(w,d,1.25),'273638')
        solid((x,y,.81),(w+.15,d+.15,.11),'959285')
        solid((x,y,1.74),(w+.02,d+.02,.046),'afa797')
finish()
export('buildings/bld_entries_v02')
start()
part('Rubble')
solid((0,0,.021),(7.95,7.95,.098),'3b3b38')
for i in range(160):
    x,y=random.uniform(-3.72,3.72),random.uniform(-3.72,3.72)
    h=random.uniform(.06,.32)
    solid((x,y,h*.32),(random.uniform(.31,.97),.47,h),random.choice(['61594e','797066','4e4a45','824f3e']),5,.8,rot=(.34,.24,random.random()*6))
for s in [-1,1]:
    for i in range(7):
        h=random.uniform(.23,.91)
        solid((s*3.72,(i-3)*1.06,h*.44),(.33,1.04,h),'675f53')
finish()
export('buildings/bld_ruin_v02')
