extends RefCounted
## Test-only unordered signature of triangles including authored render attributes.
## Retains winding, tolerates the tiny float noise of a hinge coordinate change.

static func triangle_keys(mesh: Mesh, transform := Transform3D.IDENTITY) -> PackedStringArray:
    var result := PackedStringArray()
    for surface in mesh.get_surface_count():
        if mesh.surface_get_primitive_type(surface)!=Mesh.PRIMITIVE_TRIANGLES:
            continue
        var a := mesh.surface_get_arrays(surface)
        var vertices: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
        var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
        var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL]!=null else PackedVector3Array()
        var uvs: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV]!=null else PackedVector2Array()
        var colors: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR]!=null else PackedColorArray()
        var count := indices.size() if not indices.is_empty() else vertices.size()
        for i in range(0,count,3):
            var keys: Array[String] = []
            for j in 3:
                var k := indices[i+j] if not indices.is_empty() else i+j
                var v := transform*vertices[k]
                var n := transform.basis*normals[k] if k<normals.size() else Vector3.ZERO
                var uv := uvs[k] if k<uvs.size() else Vector2.ZERO
                var col := colors[k] if k<colors.size() else Color()
                var key := vector_key(v)+":"+vector_key(n)+":%d,%d:%d,%d,%d,%d" % [
                    roundi(uv.x*10000.),roundi(uv.y*10000.),roundi(col.r*255.),
                    roundi(col.g*255.),roundi(col.b*255.),roundi(col.a*255.)]
                keys.append(key)
            # Cycle only; reversing would hide flipped faces.
            var cyclic := [
                keys[0]+"|"+keys[1]+"|"+keys[2],
                keys[1]+"|"+keys[2]+"|"+keys[0],
                keys[2]+"|"+keys[0]+"|"+keys[1],
            ]
            cyclic.sort()
            result.append(cyclic[0])
    result.sort()
    return result

static func vector_key(v: Vector3) -> String:
    return "%d,%d,%d" % [roundi(v.x*10000.),roundi(v.y*10000.),roundi(v.z*10000.)]
