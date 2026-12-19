extends SceneTree

const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const LEGACY := preload("res://assets/tactical/structures/field_house.tscn")
const REGIONAL := preload("res://assets/tactical/structures/temperate/small_building.tscn")
const STOCK := preload("res://assets/models/buildings/bld_row_house_v01.glb")
const DAMAGE := preload("res://src/tactical/structure_damage.gd")
const NAME := "EstateBrickFieldHouse"
var failures := 0

func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, note: String) -> void:
    if not ok:
        failures += 1
        printerr(note)

func hit_forward(mesh: Mesh, x: float, y: float) -> float:
    var a := mesh.surface_get_arrays(0)
    var verts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
    var indices: PackedInt32Array = a[Mesh.ARRAY_INDEX]
    var closest := -INF
    for i in range(0,indices.size(),3):
        var hit = Geometry3D.ray_intersects_triangle(Vector3(x,y,9.),Vector3.FORWARD,
            verts[indices[i]],verts[indices[i+1]],verts[indices[i+2]])
        if hit != null:
            closest = maxf(closest,(hit as Vector3).z)
    return closest

func check_generated(biome: String, fixture: String, mesh: Mesh, mat: StandardMaterial3D) -> void:
    var field = FIELD.instantiate()
    field.map_size = "large"
    field.map_biome = biome
    field.map_seed = 81214
    field.strategic_region_metadata = ""
    root.add_child(field)
    field.set_process(false)
    field.set_physics_process(false)
    var current: Array = []
    for entry in field.battlefield_generator.obstacles:
        if not entry.has("garrison"):
            continue
        var body := entry.node as StaticBody3D
        var prefab := body.get_node_or_null(fixture) as Node3D
        if not prefab or not prefab.is_visible_in_tree():
            continue
        var detail := prefab.find_child(NAME,true,false) as MeshInstance3D
        check(detail and detail.mesh==mesh and detail.get_active_material(0)==mat,
            "Visible generated fixture must use the same portable material in "+biome)
        var colliders := body.find_children("*","CollisionShape3D",false,false)
        check(colliders.size()==1,"Visual shell cannot add blockers")
        if colliders.size()==1:
            var shape := colliders[0] as CollisionShape3D
            var dim := (shape.shape as BoxShape3D).size
            check(prefab.scale.is_equal_approx(dim/Vector3(8.,5.46,8.))
                and shape.position.is_equal_approx(Vector3.UP*dim.y*.5),"Original scale or collider changed")
        check(entry.garrison.entrances.size()>=2 and entry.garrison.openings.size()>=4
            and entry.garrison.capacity==4,"Existing playable socket contract changed")
        current.append([entry,detail])
    check(current.size()>=2,"No actual generated occurrences of "+fixture+" in "+biome)
    if current.size()>=2:
        var test: Dictionary = current[0][0]
        var item := current[0][1] as MeshInstance3D
        var peer := current[1][1] as MeshInstance3D
        if item and peer:
            test.garrison.damage(45)
            DAMAGE.apply(test,null)
            var paint := item.get_active_material(0) as ShaderMaterial
            check(paint and is_equal_approx(paint.get_shader_parameter("breach"),1.)
                and paint.get_shader_parameter("paint")==mat.albedo_texture and peer.get_active_material(0)==mat,
                "Existing finish shader must preserve the atlas and affect only the selected fixture")
    print("Generated ",current.size()," ",fixture," structures in ",biome)
    field.free()
    await process_frame

func run() -> void:
    var stock := STOCK.instantiate()
    var original := stock.find_child("Masonry",true,false) as MeshInstance3D
    var first := LEGACY.instantiate()
    var second := REGIONAL.instantiate()
    var part := first.find_child(NAME,true,false) as MeshInstance3D
    var shared := second.find_child(NAME,true,false) as MeshInstance3D
    if not original or not part or not shared:
        stock.free()
        first.free()
        second.free()
        printerr("Missing portable or regional authored field house")
        quit(1)
        return
    var mesh := part.mesh
    var old_box := original.mesh.get_aabb()
    var bounds := mesh.get_aabb()
    check(bounds.position.is_equal_approx(old_box.position) and bounds.size.is_equal_approx(old_box.size)
        and part.transform.is_equal_approx(Transform3D.IDENTITY) and shared.mesh==mesh,"House footprint, top or pivot changed")
    var choices := {"Entrances":[Vector3(0,0,5.6),Vector3(0,0,-5.6)],"Openings":[Vector3(2.53,1.46,4.2),
        Vector3(-2.53,1.46,-4.2),Vector3(4.2,1.46,0),Vector3(-4.2,1.46,0)],
        "CoverPoints":[Vector3(4.6,0,3),Vector3(-4.6,0,-3)]}
    for fixture in [first,second]:
        for group in choices:
            var parent := fixture.get_node(group) as Node3D
            check(parent.get_child_count()==choices[group].size(),"Socket count changed")
            for i in choices[group].size():
                check(parent.get_child(i).position==choices[group][i],"Original socket moved: "+group+str(i))
    var tris := (mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size()/3
    check(mesh.get_surface_count()==1 and tris<=2300,"Single-surface house must fit art budget")
    var mat := mesh.surface_get_material(0) as StandardMaterial3D
    if not mat or not mat.albedo_texture:
        printerr("Missing portable house atlas")
        stock.free()
        first.free()
        second.free()
        quit(1)
        return
    var image := mat.albedo_texture.get_image()
    check(image and image.get_size()==Vector2i(1024,1024) and image.has_mipmaps(),"House atlas requires real mips")
    var old_pane := hit_forward(original.mesh,2.72,1.46)
    var new_pane := hit_forward(mesh,2.72,1.46)
    var filled := hit_forward(mesh,-.51,5.75)
    print("Brick house tris=",tris," bounds=",bounds," panes old/new=",old_pane,"/",new_pane," masonry at gable=",filled)
    check(old_pane>4.05 and new_pane>3.72 and new_pane<3.909,"Recess needs actual glazing behind the shell")
    check(is_equal_approx(filled,4.0),"Roof gable must actually be closed with masonry")
    stock.free()
    first.free()
    second.free()
    OS.set_environment("FIELD_PORTABLE","1")
    await check_generated("temperate","temperate_small_building",mesh,mat)
    await check_generated("forest","field_house",mesh,mat)
    print("Brick field house failures: ",failures)
    quit(int(failures>0))
