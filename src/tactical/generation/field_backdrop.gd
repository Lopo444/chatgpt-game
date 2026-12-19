extends RefCounted

const RING_COUNT := 13
const NEAR_RINGS := 4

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
    # One band-limited, deterministic profile shared by the whole outer mesh.
    # Long ridges cross the ring grid instead of repeating at every interval.
    var profile := FastNoiseLite.new()
    profile.seed = int(terrain.noise.seed) ^ 719
    profile.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
    profile.frequency = 1. / clampf(extent * 1.35,150.,1450.)
    profile.fractal_octaves = 2
    profile.fractal_gain = .27
    var axis := Vector2.from_angle(fposmod(float(profile.seed % 4093) * .149,TAU))
    var flank := axis.orthogonal()
    var near_step := clampf(extent * .15,18.,48.)
    var near_distance := near_step * NEAR_RINGS
    var limit := maxf(760.,extent * 4.12)
    var relief := horizon_relief(terrain)
    for ring in RING_COUNT:
        var outward := clampf(float(ring - NEAR_RINGS) / float(RING_COUNT - 1 - NEAR_RINGS),0.,1.)
        var distance := near_step * mini(ring,NEAR_RINGS) + (limit - near_distance) * pow(outward,1.65)
        var scale := 1. + distance / extent
        var join := smoothstep(0.,near_distance * 1.45,distance)
        var regional_mix := 1. - smoothstep(near_distance * 1.25,near_distance * 3.6,distance)
        var rise := smoothstep(near_distance * .25,near_distance * 2.6,distance)
        var far_drop := smoothstep(.72,1.,distance / limit) * (9. + relief * .36)
        for i in count:
            var point := edge[i]
            var v := Vector3(point.x*scale,point.y,point.z*scale)
            if ring:
                var p := Vector2(v.x,v.z)
                var sample := profile.get_noise_2d(p.dot(axis) * .53,p.dot(flank) * .91)
                var crest := smoothstep(-.36,.57,sample)
                var grade := (crest - .25) * relief * rise - far_drop
                if terrain.region and regional_mix > .001:
                    grade += terrain.region.natural(p) * regional_mix
                v.y = lerpf(point.y,grade,join)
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

static func horizon_relief(terrain: TacticalTerrainServices) -> float:
    if not terrain.region:
        return clampf(terrain.elevation_scale * 2.7,7.,36.)
    var profile_scale := 1.0
    match terrain.region.name:
        "bavaria": profile_scale = 1.30
        "forest": profile_scale = 1.14
        "ukraine": profile_scale = .47
        "urban": profile_scale = .53
        "desert": profile_scale = .82
    return (14. + clampf(terrain.region.height,0.,16.) * 1.5) * profile_scale


static func edge_index(i: int, resolution: int) -> int:
    var step := i % resolution
    var stride := resolution+1
    match floori(float(i)/resolution):
        0: return step
        1: return step*stride+resolution
        2: return resolution*stride+resolution-step
        _: return (resolution-step)*stride
