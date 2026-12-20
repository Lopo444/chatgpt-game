"""Rebuild the regular timber-barn exterior from its previous editable source.
blender -b --threads 2 --python tools/refine_timber_barn.py -- STOCK.blend OUTPUT_DIR
"""
import sys
from pathlib import Path
import bpy
from mathutils import Vector

source, output = map(Path, sys.argv[sys.argv.index("--") + 1:])
assert source.resolve() != (output / "bld_barn_timber_v01.blend").resolve(), "Keep the original source separate"
output.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.open_mainfile(filepath=str(source))
barn = bpy.data.objects["TimberBarn"]
old = barn.data
assert len(old.polygons) == 2538 and old.uv_layers[0].name == "Measured metres"
verts = [tuple(v.co) for v in old.vertices]
faces = [tuple(p.vertices) for p in old.polygons]
uv = [[tuple(old.uv_layers[0].data[i].uv) for i in p.loop_indices] for p in old.polygons]
colors = [[tuple(old.color_attributes[0].data[i].color) for i in p.loop_indices] for p in old.polygons]
for p in old.polygons:
    x,y,z = p.center
    if colors[p.index][0][3] < .70 or abs(y) < 3.97 or abs(x) > 1.74 or not .38 < z < 3.40:
        continue
    # A lower door apron takes mud and damp; diagonals and horizontal battens
    # have separate wear from the inset upright boards. Never change mask alpha.
    pverts = [old.vertices[i].co for i in p.vertices]
    max_y = max(abs(v.y) for v in pverts)
    brace = max_y > 4.043 and max_y < 4.050
    rail = max_y > 4.052 and max_y < 4.060
    for j,(r,g,b,a) in enumerate(colors[p.index]):
        v = pverts[j]
        vwear = min(1,max(0,(v.z-.40)/1.1))
        strength = (.73+.23*vwear) if not (brace or rail) else (1.13+.10*vwear)
        # A restrained warm gray timber treatment, not artificial green.
        rgb = [max(0,min(1,c*strength)) for c in (r*1.05,g,b*.95)]
        colors[p.index][j] = (*rgb,a)

def sheet(points, uvs, rgb, lane, outward):
    start = len(verts)
    vecs = list(map(Vector,points))
    if (vecs[1]-vecs[0]).cross(vecs[2]-vecs[0]).dot(Vector(outward)) < 0:
        points=list(reversed(points)); uvs=list(reversed(uvs))
    verts.extend(points)
    for ids in ((0,1,2),(0,2,3)):
        faces.append(tuple(start+i for i in ids))
        uv.append([uvs[i] for i in ids])
        colors.append([(*rgb,lane)]*3)

# Shallow folded rain flashings above the doors, tucked under the eaves.
# Profiles remain well inside roof extrema and do not touch door/garrison axis.
for side in (-1,1):
    profile = [(4.037,3.978),(4.308,3.925),(4.311,3.862),(4.272,3.856)]
    for i,((a,za),(b,zb)) in enumerate(zip(profile,profile[1:])):
        uvs=[(.19,.38),(2.31,.38),(2.31,.38+(b-a)*.70+abs(zb-za)*.70),(.19,.38+(b-a)*.70+abs(zb-za)*.70)]
        shade=[(.63,.62,.59),(.22,.23,.22),(.12,.13,.13)][i]
        sheet([(-2.08,side*a,za),(2.08,side*a,za),(2.08,side*b,zb),(-2.08,side*b,zb)],uvs,shade,(.5 if i==0 else .12), (0,side,1 if i==0 else -1))
    for sign in (-1,1):
        # End returns: one folded contact under the eave, not a floating foil edge.
        points=[(sign*2.08,side*a,z) for a,z in profile]
        sheet(points,[(0,0),(.10,0),(.10,.05),(.06,.06)],(.22,.22,.20),.12,(sign,0,0))

# Readable straight zinc weather rails at the gable/boards boundary with
# a separate narrow shadow return. Signed X stays inside existing verge.
for sign in (-1,1):
    profile = [(4.035,4.335),(4.238,4.294),(4.233,4.235)]
    for i,((x0,z0),(x1,z1)) in enumerate(zip(profile,profile[1:])):
        sheet([(sign*x0,-3.68,z0),(sign*x0,3.68,z0),(sign*x1,3.68,z1),(sign*x1,-3.68,z1)],
            [(0,.41),(3.78,.41),(3.78,.50),(0,.50)],(.57,.55,.53) if i==0 else (.18,.19,.19),.5 if i==0 else .12,(sign,0,1 if i==0 else 0))

mesh = bpy.data.meshes.new(old.name+" | working details")
mesh.from_pydata(verts, [], faces)
mesh.update()
for m in old.materials:
    mesh.materials.append(m)
uv_out=mesh.uv_layers.new(name=old.uv_layers[0].name)
c_out=mesh.color_attributes.new(name=old.color_attributes[0].name,type="FLOAT_COLOR",domain="CORNER")
for p in mesh.polygons:
    if p.index < len(old.polygons):
        p.use_smooth = old.polygons[p.index].use_smooth
    for i,uv_value,c in zip(p.loop_indices,uv[p.index],colors[p.index]):
        uv_out.data[i].uv=uv_value
        c_out.data[i].color=c
if old.has_custom_normals:
    custom=[tuple(n.vector) for n in old.corner_normals]
    custom.extend((0,0,0) for _ in range(len(mesh.loops)-len(custom)))
    mesh.normals_split_custom_set(custom)
barn.data=mesh
bpy.data.meshes.remove(old)
assert len(mesh.polygons)==2566
assert all(len(p.vertices)==3 for p in mesh.polygons)
bpy.context.view_layer.objects.active=barn
bpy.ops.object.select_all(action="DESELECT")
barn.select_set(True)
bpy.ops.wm.save_as_mainfile(filepath=str(output / "bld_barn_timber_v01.blend"))
# The authored Blender preview has packed display maps; Godot binds its existing six weather maps.
# Export as the same lightweight vertex-color-only placeholder material as stock.
for m in mesh.materials:
    node = next(n for n in m.node_tree.nodes if n.type=="BSDF_PRINCIPLED")
    for link in list(node.inputs["Base Color"].links):
        m.node_tree.links.remove(link)
    node.inputs["Base Color"].default_value = (1,1,1,1)
bpy.ops.export_scene.gltf(filepath=str(output / "bld_barn_timber_v01.glb"),export_format="GLB",
                         use_selection=True,export_tangents=True,export_vertex_color="ACTIVE",
                         export_materials="EXPORT",export_animations=False)
