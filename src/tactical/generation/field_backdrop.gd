extends RefCounted

## Scenery only. Copy the playable mesh's border positions and lighting normals
## so the renderer cannot expose the boundary as a different strip of terrain.
static func build(root: Node3D, extent: float, resolution: int, terrain: TacticalTerrainServices, material: Material, inner_normals: PackedVector3Array) -> void:
    var builder := SurfaceTool.new()
    builder.begin(Mesh.PRIMITIVE_TRIANGLES)
    var count := resolution * 4
    var edge := PackedVector3Array()
    var edge_normals := {}
    edge.resize(count)
    for i in count:
        var index := edge_index(i,resolution)
        edge[i] = terrain.surface_vertices[index]
        edge_normals[edge[i]] = inner_normals[index]
    for ring in 13:
        var distance := ring * 24.0
        if terrain.region:
            distance += maxf(0.,ring-4.)**2*18.
        for i in count:
            var point := edge[i]
            var scale := 1.+distance/extent
            var v := Vector3(point.x*scale,point.y,point.z*scale)
            if ring:
                var hill := 0.52 + 0.26*sin(v.x*0.043+v.z*0.028) + 0.22*cos(v.z*0.063-v.x*0.032)
                if terrain.region:
                    var far_height := terrain.region.natural(Vector2(v.x,v.z))
                    var ridge := smoothstep(120.,960.,distance)*terrain.region.height*(1.35+hill*3.2)
                    v.y = lerpf(point.y,far_height,smoothstep(0.,110.,distance))+ridge
                else:
                    v.y += smoothstep(12,240,distance)*hill*53.0 - minf(distance*0.12,4.0)
            builder.set_uv(Vector2(v.x,v.z)/30.0)
            builder.add_vertex(v)
            if ring:
                var a := (ring-1)*count+i
                var b := (ring-1)*count+((i+1)%count)
                for index in [a,a+count,b,b,a+count,b+count]:
                    builder.add_index(index)
    builder.generate_normals()
    var arrays := builder.commit_to_arrays()
    var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    for i in positions.size():
        if edge_normals.has(positions[i]):
            normals[i] = edge_normals[positions[i]]
    arrays[Mesh.ARRAY_NORMAL] = normals
    var mesh := ArrayMesh.new()
    mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
    var hills := MeshInstance3D.new()
    hills.name = "OuterHills"
    hills.mesh = mesh
    hills.material_override = material
    hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(hills)

static func edge_index(i: int, resolution: int) -> int:
    var step := i % resolution
    var stride := resolution+1
    match floori(float(i)/resolution):
        0: return step
        1: return step*stride+resolution
        2: return resolution*stride+resolution-step
        _: return (resolution-step)*stride
