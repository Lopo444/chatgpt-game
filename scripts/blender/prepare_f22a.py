"""Run from project root on f22a_work.blend; see reports/f22a_pipeline.md."""
import math
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

SOURCE = Path("assets/source/blender/aircraft")
GLB = Path("assets/models/aircraft/f22a_game.glb").resolve()
objects = bpy.data.objects


def group(name, parent=None):
    obj = objects.new(name, None)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = parent
    return obj


def bounds(meshes):
    axes = list(zip(*(o.matrix_world @ v.co for o in meshes for v in o.data.vertices)))
    return Vector(map(min, axes)), Vector(map(max, axes))


def cockpit_visible(meshes):
    # Probe vertices and face centers against opaque surrounding geometry.
    points, faces = [], []
    cockpit = objects['cockpit']
    for obj in meshes:
        if obj == cockpit:
            continue
        offset = len(points)
        points.extend(obj.matrix_world @ v.co for v in obj.data.vertices)
        faces.extend([offset + i for i in p.vertices] for p in obj.data.polygons)
    tree = BVHTree.FromPolygons(points, faces)
    samples = [v.co for v in cockpit.data.vertices] + [p.center for p in cockpit.data.polygons]
    for angle in range(0, 360, 15):
        a = math.radians(angle)
        for elevation in (30, 45, 60, 75, 90):
            direction = Vector((math.cos(a), math.sin(a), math.tan(math.radians(elevation)))).normalized()
            for sample in samples:
                if tree.ray_cast(cockpit.matrix_world @ sample, direction)[0] is None:
                    return True
    return False


def collision(body, root):
    # Convex envelope of directional extrema, not the render mesh.
    points = [body.matrix_world @ v.co for v in body.data.vertices]
    support = set()
    for i in range(16):
        a = math.tau * i / 16
        for z in (-5, -1, 0, 1, 5):
            axis = Vector((math.cos(a), math.sin(a), z))
            support.add(tuple(max(points, key=axis.dot)))
    mesh = bpy.data.meshes.new('collision')
    bm = bmesh.new()
    for point in sorted(support):
        bm.verts.new(point)
    bmesh.ops.convex_hull(bm, input=list(bm.verts))
    bm.to_mesh(mesh)
    bm.free()
    obj = objects.new('collision', mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.parent = root
    obj.display_type = 'WIRE'
    obj.hide_render = True
    print('Collision:', len(mesh.vertices), len(mesh.loop_triangles))


def prepare():
    assert Path(bpy.data.filepath).resolve() == (SOURCE / 'f22a_work.blend').resolve()
    meshes = [o for o in objects if o.type == 'MESH']
    assert len(meshes) == 19 and not bpy.data.actions and not bpy.data.armatures
    assert all(not o.animation_data and not o.modifiers and o.data.users == 1 for o in meshes)
    original = {o: o.matrix_world.copy() for o in meshes}
    # Cockpit is at +X. Blender +Y exports to Godot -Z.
    align = Matrix.Rotation(math.pi / 2, 4, 'Z') @ objects['Chassis'].matrix_world.inverted()
    for obj in list(objects):
        if obj.type != 'MESH':
            objects.remove(obj, do_unlink=True)
    root = group('f22a')
    controls = group('control_surfaces', root)
    tail = group('tail_surfaces', controls)
    panels = group('panels', root)
    mapping = {'Chassis': 'fuselage', 'Landing': 'landing_gear', 'Cockpiy': 'cockpit',
               'Window': 'canopy', 'Inst': 'detail'}
    for obj, world in original.items():
        name = obj.name
        transform = align @ world
        obj.parent = root
        obj.matrix_parent_inverse.identity()
        obj.matrix_basis = transform
        if name in mapping:
            obj.name = mapping[name]
        elif name.startswith('Trappe'):
            obj.parent = panels
            obj.name = name.lower().replace('trappe', 'panel')
        else:
            part = name.split('_')[0].lower()
            obj.parent = tail if part in ('rudder', 'elevator') else controls
            side = 'right' if transform.translation.x > 0 else 'left'
            obj.name = part.replace('elevator', 'stabilator') + '_' + side
        obj.data.name = obj.name
    bpy.context.view_layer.update()
    low, high = bounds(meshes)
    print('Aligned dimensions:', high - low)
    assert abs((high-low).y - 18.9) < 1 and abs((high-low).x - 13.6) < .5
    center = (low + high) / 2
    for obj in meshes:
        obj.location -= center
        if obj.parent == root:
            # Bake static transforms only. Keep authored moving axes and origins.
            obj.data.transform(obj.matrix_basis)
            obj.matrix_basis = Matrix.Identity(4)
    bpy.context.view_layer.update()
    for old, new in [('Raptor.004', 'airframe'), ('Vitre.060', 'glass')]:
        mat = bpy.data.materials[old]
        mat.name = new
        tree = mat.node_tree
        alpha = tree.nodes['Principled BSDF'].inputs['Alpha']
        for link in list(alpha.links):
            image = link.from_node.image
            assert min(image.pixels[3::4]) == 1
            tree.links.remove(link)
        alpha.default_value = 1
        for node in tree.nodes:
            if node.type == 'TEX_IMAGE':
                role = {'Image Texture': 'albedo', 'Image Texture.001': 'metal_rough',
                        'Image Texture.002': 'normal'}[node.name]
                node.image.name = new + '_' + role
    if not cockpit_visible(meshes):
        cockpit = objects['cockpit']
        meshes.remove(cockpit)
        objects.remove(cockpit, do_unlink=True)
    print('Visual triangles:', sum(len(o.data.loop_triangles) for o in meshes))
    collision(objects['fuselage'], root)
    bpy.data.orphans_purge(do_recursive=True)
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=str((SOURCE / 'f22a_game.blend').resolve()), compress=True)
    assert 'FINISHED' in bpy.ops.export_scene.gltf(
        filepath=str(GLB), export_format='GLB', export_yup=True, export_tangents=True,
        export_cameras=False, export_lights=False, export_animations=False)


if __name__ == '__main__':
    prepare()
