"""Run Blender with --background --disable-autoexec --python-exit-code 1
COPY.blend --python scripts/blender/inspect_aircraft.py -- NEW_REPORT.json.
Reads original datablocks, not evaluated geometry. Never saves the blend.
"""
import json
import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector


def names(items):
    return [item.name for item in items if item]


def vector(values):
    return [round(x, 6) for x in values]


def animation(item):
    data = item.animation_data
    if not data:
        return None
    return dict(action=data.action.name if data.action else None,
                drivers=[curve.data_path for curve in data.drivers],
                tracks={t.name: names(s.action for s in t.strips) for t in data.nla_tracks})


def inspect_object(obj):
    matrix = obj.matrix_world
    rotation = vector(map(math.degrees, obj.matrix_basis.to_euler()))
    flags = []
    if any(abs(x - 1) > 1e-5 for x in obj.scale):
        flags.append("non-unit local scale")
    if any(abs(x) > .01 for x in rotation):
        flags.append("nonzero local rotation; check intended axes")
    if matrix.determinant() <= 0:
        flags.append("mirrored or singular world transform")
    row = dict(name=obj.name, type=obj.type, parent=obj.parent.name if obj.parent else None,
               children=names(obj.children), collections=names(obj.users_collection),
               dimensions=vector(obj.dimensions), local_xyz_degrees=rotation,
               scale=vector(obj.scale), world_origin=vector(matrix.translation),
               world_xyz_degrees=vector(map(math.degrees, matrix.to_euler())),
               modifiers=[m.type for m in obj.modifiers], flags=flags,
               constraints=[c.type for c in obj.constraints], animation=animation(obj))
    if obj.type == 'ARMATURE':
        row['bones'] = {b.name: b.parent.name if b.parent else None for b in obj.data.bones}
    if obj.type == 'MESH':
        mesh = obj.data
        row.update(mesh=mesh.name, vertices=len(mesh.vertices), triangles=len(mesh.loop_triangles),
                   materials=[s.material.name if s.material else None for s in obj.material_slots],
                   uv=names(mesh.uv_layers), vertex_groups=names(obj.vertex_groups),
                   shape_keys=names(mesh.shape_keys.key_blocks) if mesh.shape_keys else [])
        if mesh.vertices:
            corners = [Vector(p) for p in obj.bound_box]
            row['world_center_minus_origin'] = vector(matrix.to_3x3() @ (sum(corners, Vector()) / 8))
            if any(min(axis) > .00001 or max(axis) < -.00001 for axis in zip(*corners)):
                flags.append("origin outside local bounds; verify pivot")
            if not mesh.uv_layers:
                flags.append("no UV map")
    return row


def material_info(material):
    nodes = material.node_tree.nodes if material.node_tree else []
    common = {'BSDF_PRINCIPLED', 'OUTPUT_MATERIAL', 'TEX_IMAGE', 'NORMAL_MAP',
              'UVMAP', 'SEPARATE_COLOR', 'MAPPING', 'TEX_COORD', 'REROUTE'}
    return dict(nodes=[n.type for n in nodes],
                review_for_gltf=sorted({n.type for n in nodes} - common),
                images=names(n.image for n in nodes if hasattr(n, 'image')),
                links=[[link.from_node.name, link.from_socket.name, link.to_node.name,
                        link.to_socket.name] for n in nodes for socket in n.inputs for link in socket.links])


def main():
    output = Path(sys.argv[sys.argv.index('--') + 1])
    data = bpy.data
    if not data.filepath:
        raise ValueError("Load a working .blend first")
    rows = [inspect_object(o) for o in data.objects]
    paths = sorted(set(bpy.utils.blend_paths(absolute=True, packed=False, local=False)) - {''})
    scene = bpy.context.scene
    report = dict(blender=bpy.app.version_string, working_copy=Path(data.filepath).name,
                  units=scene.unit_settings.system, meters_per_unit=scene.unit_settings.scale_length,
                  frame=scene.frame_current, objects=rows,
                  scope="All object datablocks, base meshes counted per object, before modifiers",
                  totals={k: sum(r.get(k, 0) for r in rows) for k in ('vertices', 'triangles')},
                  materials={m.name: material_info(m) for m in data.materials},
                  images={i.name: dict(path=i.filepath, source=i.source, packed=bool(i.packed_files),
                                       size=list(i.size), users=i.users) for i in data.images},
                  external_paths=paths, missing_paths=[p for p in paths if not Path(p).exists()],
                  actions={a.name: list(a.frame_range) for a in data.actions},
                  armatures={a.name: names(a.bones) for a in data.armatures})
    with output.open('x', encoding='utf8') as stream:
        json.dump(report, stream, indent=2)
        stream.write('\n')


if __name__ == '__main__':
    main()
