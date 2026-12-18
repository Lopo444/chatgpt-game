extends SceneTree
## Local conversion only. Preserve all original vertices, UVs, tangents and materials.
const DIR := "res://assets/local_detail/mechanics/"
const SHAPES := {
    "abrams":[1.425,.417,.316,[-1.9,-1.03,-.27,.48,1.2,1.94,2.69],[-1.727,-.869,-.077,.666,1.417,2.173,2.887],[-2.89,.878,.317],[3.505,.912,.406]],
    "leopard":[1.356,.425,.349,[-2.30,-1.45,-.66,.11,.96,1.8,2.64],[-2.531,-1.694,-.875,-.122,.726,1.576,2.423],[-3.187,.895,.271],[3.194,.895,.355]],
    "dragoon":[1.24,.589,.603,[-2.045,-.765,.764,2.044],[-2.045,-.765,.764,2.044]]
}
var key := ""
var centers := []
var radii := []
var hinge := Vector3.ZERO
var failed := false

func _initialize() -> void:
    DirAccess.make_dir_recursive_absolute(DIR)
    for name in SHAPES:
        key = name
        bake()
    quit(int(failed))

func bake() -> void:
    var path := DIR.path_join(key+".res")
    var source := "res://assets/local_detail/".path_join(key+".glb")
    if FileAccess.file_exists(path) and not "replace" in OS.get_cmdline_user_args():
        print("Preserved existing ",path)
        return
    var scene = load(source).instantiate()
    var result := Resource.new()
    result.set_meta("source_sha256",FileAccess.get_sha256(source))
    var shape: Array = SHAPES[key]
    centers = []
    radii = []
    for side in [-1,1]:
        for z in shape[3 if side<0 else 4]:
            centers.append(Vector3(shape[0]*side,shape[1],z))
            radii.append(shape[2])
        for end in shape.slice(5):
            centers.append(Vector3(shape[0]*side,end[1],end[0]))
            radii.append(end[2])
    result.set_meta("centers",centers)
    result.set_meta("radii",radii)
    hinge = Vector3(-.418,.87,.578) if key=="abrams" else Vector3(-.583,1.05,-.02)
    result.set_meta("hinge",hinge)
    for label in (["Hull"] if key=="dragoon" else ["Hull","Turret"]):
        var part = scene.find_child(label,true,false)
        var pieces := split(part.mesh,label=="Turret")
        print(key," ",label," ",pieces.size()," surfaces ",part.mesh.get_surface_count())
        if pieces.size()!=(2 if label=="Turret" else centers.size()+1):
            push_error("Incomplete split "+key)
            failed = true
        result.set_meta(label,pieces)
    scene.free()
    if not failed and ResourceSaver.save(result,path,ResourceSaver.FLAG_COMPRESS)!=OK:
        failed = true

func find_root(parent: PackedInt32Array,i: int) -> int:
    while parent[i]!=i:
        parent[i] = parent[parent[i]]
        i = parent[i]
    return i

func identify(box: AABB, roof: bool) -> int:
    var c := box.get_center()
    var size := box.size
    if roof:
        if key=="leopard":
            if Vector2(c.x+.583,c.z+.279).length()<.236 and c.y>1.049 and size.x<.56:
                return 1
        elif Vector2(c.x+.418,c.z-.275).length()<.16 and c.y>.846 and size.x<.676 and size.z<.68:
            return 1
        return 0
    if absf(c.x)<1.025 or c.y>1.2 or size.x>.85:
        return 0
    for i in centers.size():
        var d: Vector3 = c-centers[i]
        var radial := Vector2(d.y,d.z).length()+maxf(size.y,size.z)*.5
        if absf(d.x)<(.25 if key=="dragoon" else .353) and radial<radii[i]+.025:
            return i+1
    return 0

func split(mesh: Mesh, roof: bool) -> Dictionary:
    var parts := {0:ArrayMesh.new()}
    var total := 0
    var moved := {}
    for slot in mesh.get_surface_count():
        var arrays := mesh.surface_get_arrays(slot)
        var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
        total += indices.size()
        var parent := PackedInt32Array()
        var weld := {}
        for i in vertices.size():
            var point := Vector3i((vertices[i]*10000.).round())
            if not weld.has(point):
                weld[point] = i
            parent.append(weld[point])
        for k in range(0,indices.size(),3):
            var a := find_root(parent,indices[k])
            for j in [1,2]:
                parent[find_root(parent,indices[k+j])] = a
        var boxes := {}
        for i in vertices.size():
            var root_id := find_root(parent,i)
            if boxes.has(root_id):
                boxes[root_id] = boxes[root_id].expand(vertices[i])
            else:
                boxes[root_id] = AABB(vertices[i],Vector3.ZERO)
        var lookup := {}
        for group in boxes:
            lookup[group] = identify(boxes[group],roof)
        var groups := {}
        for k in range(0,indices.size(),3):
            var id: int = lookup[find_root(parent,indices[k])]
            if not groups.has(id):
                groups[id] = []
            for j in 3:
                groups[id].append(indices[k+j])
        for id in groups:
            var selected: Array = groups[id]
            if not parts.has(id):
                parts[id] = ArrayMesh.new()
            var offset: Vector3 = Vector3.ZERO if id==0 else (hinge if roof else centers[id-1])
            var output := arrays.duplicate()
            if id:
                moved[id] = moved.get(id,0)+selected.size()/3
            var remap := {}
            var order := []
            var packed := PackedInt32Array()
            for index in selected:
                if not remap.has(index):
                    remap[index] = order.size()
                    order.append(index)
                packed.append(remap[index])
            for s in Mesh.ARRAY_INDEX:
                if arrays[s]==null:
                    continue
                var input = arrays[s]
                var data = input.slice(0,0)
                var stride := int(input.size()/vertices.size())
                for i in order:
                    for j in stride:
                        data.append(input[i*stride+j])
                output[s] = data
            output[Mesh.ARRAY_INDEX] = packed
            for i in order.size():
                output[Mesh.ARRAY_VERTEX][i] -= offset
            var piece: ArrayMesh = parts[id]
            var surface := piece.get_surface_count()
            piece.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,output)
            piece.surface_set_name(surface,str(slot))
    for obj in parts.values():
        for i in obj.get_surface_count():
            total -= obj.surface_get_array_index_len(i)
    print("Triangle split ",moved," unaccounted indices ",total)
    if total!=0 or parts[0].get_surface_count()!=mesh.get_surface_count():
        failed = true
    return parts
