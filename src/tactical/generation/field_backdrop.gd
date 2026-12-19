extends RefCounted

## The first ring shares the exact edge samples of the playable terrain.
## Outer rings are scenery and never enter terrain queries or navigation.
static func build(root: Node3D, extent: float, resolution: int, terrain: TacticalTerrainServices, material: Material) -> void:
    var builder := SurfaceTool.new()
    builder.begin(Mesh.PRIMITIVE_TRIANGLES)
    var count := resolution * 4
    for ring in 13:
        var distance := ring * 24.0
        if terrain.region:
            distance += maxf(0.,ring-4.)**2*18.
        for i in count:
            var u := float(i % resolution)/resolution
            var dir := Vector2(lerpf(-1,1,u),-1).rotated(PI/2*floori(float(i)/resolution))
            var p := Vector3(dir.x,0,dir.y)
            var edge := terrain.elevation_at(p*extent)
            var v := p*(extent+distance)
            var hill := 0.52 + 0.26*sin(v.x*0.043+v.z*0.028) + 0.22*cos(v.z*0.063-v.x*0.032)
            if terrain.region:
                var far_height := terrain.region.natural(Vector2(v.x,v.z))
                var ridge := smoothstep(120.,960.,distance)*terrain.region.height*(1.35+hill*3.2)
                v.y = lerpf(edge,far_height,smoothstep(0.,110.,distance))+ridge
            else:
                v.y = edge + smoothstep(12,240,distance)*hill*53.0 - minf(distance*0.12,4.0)
            builder.set_uv(Vector2(v.x,v.z)/30.0)
            builder.add_vertex(v)
            if ring:
                var a := (ring-1)*count+i
                var b := (ring-1)*count+((i+1)%count)
                for index in [a,a+count,b,b,a+count,b+count]:
                    builder.add_index(index)
    builder.generate_normals()
    var hills := MeshInstance3D.new()
    hills.name = "OuterHills"
    hills.mesh = builder.commit()
    hills.material_override = material
    hills.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(hills)
