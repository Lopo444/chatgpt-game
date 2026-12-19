extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const DEPOT := preload("res://assets/tactical/structures/field_depot.tscn")
const OLD := preload("res://assets/models/buildings/bld_depot_v02.glb")
const DAMAGE := preload("res://src/tactical/structure_damage.gd")
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        printerr(note)

func front_hit(mesh: Mesh, x: float, y: float, side: float) -> float:
    var nearest := -INF
    var arrays := mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    for i in range(0,indices.size(),3):
        var hit = Geometry3D.ray_intersects_triangle(Vector3(x,y,side*6.),Vector3.FORWARD*side,
            vertices[indices[i]],vertices[indices[i+1]],vertices[indices[i+2]])
        if hit != null:
            nearest = maxf(nearest,(hit as Vector3).z*side)
    return nearest

func front_lane(mesh: Mesh, x: float, y: float) -> int:
    var depth := -INF
    var lane := -1
    var arrays := mesh.surface_get_arrays(0)
    var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
    var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
    for i in range(0,indices.size(),3):
        var a := vertices[indices[i]]
        var b := vertices[indices[i+1]]
        var c := vertices[indices[i+2]]
        var hit = Geometry3D.ray_intersects_triangle(Vector3(x,y,6.),Vector3.FORWARD,a,b,c)
        if hit == null or (hit as Vector3).z <= depth:
            continue
        depth = (hit as Vector3).z
        var mapped := (uv[indices[i]] + uv[indices[i+1]] + uv[indices[i+2]]) / 3.0
        lane = floori(mapped.x*4.0) + (4 if mapped.y>.5 else 0)
    return lane


func run() -> void:
    var warehouse := DEPOT.instantiate()
    var baseline := OLD.instantiate()
    var source := warehouse.find_child("RuralDepot",true,false) as MeshInstance3D
    var old := baseline.find_child("Warehouse",true,false) as MeshInstance3D
    if not source or not old:
        printerr("Expected standalone before and after depot meshes")
        quit(1)
        return
    var mesh := source.mesh
    var before := old.mesh.get_aabb()
    var bounds := mesh.get_aabb()
    check(mesh.get_surface_count()==1 and source.transform.is_equal_approx(Transform3D.IDENTITY),
        "Authored depot should preserve a single surface and stock pivot")
    check(bounds.position.x>=before.position.x-.012 and bounds.end.x<=before.end.x+.012
          and bounds.position.z>=before.position.z-.012 and bounds.end.z<=before.end.z+.012
          and bounds.position.y>=before.position.y-.015 and bounds.end.y<=before.end.y+.012,
        "Target depot must stay inside the previous exterior bounds")
    var data := mesh.surface_get_arrays(0)
    var tris := (data[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
    check(tris<=5300,"The full depot exceeded its mesh budget")
    var material := mesh.surface_get_material(0) as StandardMaterial3D
    check(material and material.albedo_texture and material.albedo_texture.get_width()==1024,
        "Depot requires one portable 1024 px atlas")
    for side in [-1.0,1.0]:
        var after := front_hit(mesh,.5,1.26,side)
        var old_hit := front_hit(old.mesh,.5,1.26,side)
        check(after>3.5 and after<3.98 and old_hit>4.0,
            "Bay must be closed but truly recessed, not an opening or flat overlay "+str([old_hit,after]))
        print("Depot recess side=",side," old=",old_hit," new=",after)
    var pane_lane := front_lane(mesh,2.844,4.44)
    var frame_lane := front_lane(mesh,3.423,4.44)
    check(pane_lane>=0 and frame_lane>=0 and pane_lane!=frame_lane,
        "Clerestory pane and frame must use distinct shared-atlas finish lanes "+str([pane_lane,frame_lane]))
    print("Depot clerestory pane/frame atlas lanes: ",pane_lane,"/",frame_lane)
    var original_counts := [2,4,2]
    for ix in range(3):
        var socket: String = ["Entrances","Openings","CoverPoints"][ix]
        check(warehouse.get_node(socket).get_child_count()==original_counts[ix],
            "Original prefab sockets lost: "+socket)
    check((warehouse.get_node("Entrances/Point0") as Node3D).position.is_equal_approx(Vector3(0,0,5.6)),
        "Existing front entrance moved")
    print("Depot tris=",tris," bounds=",bounds," previous bounds=",before)
    warehouse.free()
    baseline.free()
    OS.set_environment("FIELD_PORTABLE","1")
    var field = FIELD.instantiate()
    field.map_size = "large"
    field.map_biome = "temperate"
    field.map_seed = 81214
    field.strategic_region_metadata = ""
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    var candidates: Array = []
    for entry in field.battlefield_generator.obstacles:
        if entry.kind!="building":
            continue
        var body := entry.node as StaticBody3D
        var kit := body.get_node_or_null("field_depot") as Node3D
        if kit and kit.is_visible_in_tree():
            var active := kit.find_child("RuralDepot",true,false) as MeshInstance3D
            var colliders := body.find_children("*","CollisionShape3D",false,false)
            check(active and active.mesh==mesh,"Generated depot did not reuse authored mesh resource")
            check(colliders.size()==1,"Depot artwork must not add collision")
            if colliders.size()==1:
                var hitbox := colliders[0] as CollisionShape3D
                var size := (hitbox.shape as BoxShape3D).size
                check(kit.scale.is_equal_approx(size/Vector3(8.,5.46,8.)),
                    "Reference scaling of generated depot changed")
                check(hitbox.position.is_equal_approx(Vector3.UP*size.y*.5),"Collider center moved")
            check(entry.garrison.entrances.size()>=2 and entry.garrison.openings.size()>=4
                  and entry.garrison.capacity==4,"Generated garrison logic lost its socket/capacity contract")
            candidates.append([entry,active])
    check(candidates.size()>1,"Expected two unchanged procedural depot instances")
    if candidates.size()>1:
        var first: Dictionary = candidates[0][0]
        var first_mesh := candidates[0][1] as MeshInstance3D
        var second_mesh := candidates[1][1] as MeshInstance3D
        first.garrison.damage(47)
        DAMAGE.apply(first,null)
        var finish := first_mesh.get_active_material(0) as ShaderMaterial
        var original := second_mesh.get_active_material(0) as StandardMaterial3D
        check(finish and is_equal_approx(finish.get_shader_parameter("breach"),1.)
            and finish.get_shader_parameter("paint")==material.albedo_texture
            and original==material,"Existing fracture path must keep UV paint and damage isolated")
    print("Generated ",candidates.size()," authored loading depots")
    field.free()
    await process_frame
    print("Rural loading depot failures: ",failures)
    quit(int(failures>0))
