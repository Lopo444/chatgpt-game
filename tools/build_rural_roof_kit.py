"""Create the original, vertex-lane rural roof templates (no image dependencies)."""
import bpy
import math
import os
import sys
from mathutils import Vector

ROOT=sys.argv[sys.argv.index('--')+1]
bpy.ops.wm.read_factory_settings(use_empty=True)

# Exact horizontal extents of the previous cottage roof assembly.
EX=4.38
EY=4.337587
WALL=4.
EAVE=3.64
PEAK=5.987
CHANNELS={
    'wall':(.72,.64,.52,1.),
    'tile':(.40,.27,.19,.50),
    'fascia':(.32,.22,.14,.12),
}
material=bpy.data.materials.new('Rural roof lanes (procedural finish in Godot)')
material.diffuse_color=(1.,1.,1.,1.)
material.use_nodes=True
nt=material.node_tree
vtx=nt.nodes.new('ShaderNodeVertexColor');vtx.layer_name='RoofLane'
nt.links.new(vtx.outputs['Color'],nt.nodes.get('Principled BSDF').inputs['Base Color'])

class Roof:
    def __init__(self):
        self.vertices=[];self.faces=[];self.lanes=[]
    def face(self,ring,lane,normal):
        points=[Vector((min(EX,max(-EX,p[0])),min(EY,max(-EY,p[1])),p[2])) for p in ring]
        if len(points)<3:return
        cross=(points[1]-points[0]).cross(points[2]-points[0])
        if cross.dot(Vector(normal))<0:points.reverse()
        if cross.length_squared<1.e-12:return
        i=len(self.vertices);self.vertices.extend(points)
        self.faces.append(tuple(range(i,i+len(points))));self.lanes.append(lane)
    def band(self,a,b,az,bz,normal):
        self.face((a,b,(b[0],b[1],bz),(a[0],a[1],az)),'fascia',normal)
    def trim_fold(self,a,b,width=.092,height=.027):
        # Fold caps bridge the planes with short thin seams, not a black ridge box.
        p,q=map(Vector,(a,b))
        pv=(q-p);perp=Vector((-pv.y,pv.x,0)).normalized()*width
        lift=Vector((0,0,height))
        for side in (-1,1):
            ar=p+perp*side;br=q+perp*side
            ar.z-=.024;br.z-=.024
            self.face((ar,br,q+lift,p+lift),'tile',(0,0,1))
    def side_finish(self,side):
        a=(-EX,side*EY,EAVE);b=(EX,side*EY,EAVE)
        self.band(a,b,EAVE-.125,EAVE-.125,(0,side,0))
        self.face(((-EX,side*EY,EAVE-.125),(EX,side*EY,EAVE-.125),
                   (WALL,side*WALL,EAVE+.002),(-WALL,side*WALL,EAVE+.002)),'fascia',(0,0,-1))
    def export_object(self,name):
        mesh=bpy.data.meshes.new(name);mesh.from_pydata(self.vertices,[],self.faces);mesh.update()
        cols=mesh.color_attributes.new(name='RoofLane',type='FLOAT_COLOR',domain='CORNER')
        uv=mesh.uv_layers.new(name='PlanarRoof')
        for p,lane in zip(mesh.polygons,self.lanes):
            for i in p.loop_indices:
                q=mesh.vertices[mesh.loops[i].vertex_index].co
                uv.data[i].uv=(.5+q.x/9.,.5+q.y/9.)
                # Keep data tags exact: glTF's alpha is a semantic lane, not blend.
                cols.data[i].color=CHANNELS[lane]
        mesh.materials.append(material)
        ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob)
        mesh.calc_loop_triangles()
        print(name,len(mesh.loop_triangles),'triangles and one shared vertex-lane material',flush=True)
        return ob

def full_hip():
    r=Roof()
    peak_x=1.275
    left=(-peak_x,0,PEAK);right=(peak_x,0,PEAK)
    for side in (-1,1):
        lo=(-EX,side*EY,EAVE);hi=(EX,side*EY,EAVE)
        r.face((lo,hi,right,left),'tile',(0,0,1));r.side_finish(side)
    for e in (-1,1):
        point=(e*peak_x,0,PEAK)
        a=(e*EX,-EY,EAVE);b=(e*EX,EY,EAVE)
        r.face((a,b,point),'tile',(0,0,1))
        r.band(a,b,EAVE-.125,EAVE-.125,(e,0,0))
        r.face(((e*EX,-EY,EAVE-.125),(e*EX,EY,EAVE-.125),
                (e*WALL,WALL,EAVE+.002),(e*WALL,-WALL,EAVE+.002)),'fascia',(0,0,-1))
        for s in (-1,1):
            # Ridge and hip trim covers only the overlap edges, not the entire surface.
            p=Vector((e*EX,s*EY,EAVE))
            p=p.lerp(Vector(point),.018)
            r.trim_fold(p,point,.074)
    r.trim_fold(left,right)
    return r.export_object('RuralRoofHip')

def clipped_hip():
    r=Roof()
    ridge=3.045
    cut=1.68
    slope=(PEAK-EAVE)/EY
    clip_y=PEAK-slope*cut
    for s in (-1,1):
        r.face(((-EX,s*EY,EAVE),(EX,s*EY,EAVE),(EX,s*cut,clip_y),
                (ridge,0,PEAK),(-ridge,0,PEAK),(-EX,s*cut,clip_y)),'tile',(0,0,1))
        r.side_finish(s)
    for e in (-1,1):
        at=(e*ridge,0,PEAK)
        a=(e*EX,-cut,clip_y);b=(e*EX,cut,clip_y)
        r.face((a,b,at),'tile',(0,0,1))
        # Actual wall end is tied under all three sloping sections.
        wall_cut=cut*(WALL-ridge)/(EX-ridge)
        y_wall=PEAK-slope*wall_cut
        def edge(x):
            return [(x,-EY,EAVE),(x,-cut,clip_y),(x,cut,clip_y),(x,EY,EAVE)]
        rim=edge(e*EX)
        inner=[(e*WALL,-WALL,PEAK-slope*WALL),(e*WALL,-wall_cut,y_wall),
               (e*WALL,wall_cut,y_wall),(e*WALL,WALL,PEAK-slope*WALL)]
        for i in range(3):
            j=i+1; a,b=rim[i],rim[j];c,d=inner[i],inner[j]
            roof_drop=.113
            r.band(a,b,a[2]-roof_drop,b[2]-roof_drop,(e,0,0))
            ar=(a[0],a[1],a[2]-roof_drop); br=(b[0],b[1],b[2]-roof_drop)
            cr=(c[0],c[1],c[2]-roof_drop); dr=(d[0],d[1],d[2]-roof_drop)
            r.face((ar,br,dr,cr),'fascia',(0,0,-1))
            r.face(((e*WALL,c[1],3.654),(e*WALL,d[1],3.654),dr,cr),'wall',(e,0,0))
        for s in (-1,1):
            r.trim_fold((e*EX,s*cut,clip_y),at,.066)
    r.trim_fold((-ridge,0,PEAK),(ridge,0,PEAK))
    return r.export_object('RuralRoofHalfHip')

full_hip()
clipped_hip()
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=os.path.join(ROOT,'assets','source','blender','buildings','bld_rural_roof_kit_v01.blend'),compress=True)
bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT,'assets','models','buildings','bld_rural_roof_kit_v01.glb'),
    export_yup=True,export_format='GLB',export_vertex_color='ACTIVE',export_active_vertex_color_when_no_material=True)
