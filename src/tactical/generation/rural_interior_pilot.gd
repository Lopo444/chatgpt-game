extends Node
## Explicit display-only cutaway for a few actual generated houses.
const Room := preload("res://src/tactical/generation/rural_room_layout.gd")
const Catalog := preload("res://src/tactical/generation/rural_facade_catalog.gd")
const ROOT_SLOTS := &"rural_cutaway_slots"
const RANGE := 44.
const CHECK_INTERVAL := .16
static var requested := "--rural-interior-cutaway" in OS.get_cmdline_user_args()
static var paint: StandardMaterial3D
var facade: MeshInstance3D
var building: StaticBody3D
var generated: Node3D
var room: MeshInstance3D
var plan: Dictionary
var timer := 0.
var former_layers := 0
var showing := false

static func allowed(id: String) -> bool:
    return requested and id in [Catalog.identifier(0),Catalog.identifier(1),Catalog.identifier(2)]

func _ready() -> void:
    facade = get_parent() as MeshInstance3D
    building = facade.get_parent() as StaticBody3D
    if not building:
        queue_free()
        return
    generated = building.get_parent() as Node3D
    if not generated or not is_instance_valid(generated.get_parent()) or not generated.get_parent().has_method("terrain_height_at"):
        queue_free()
        return
    var slots: Dictionary = generated.get_meta(ROOT_SLOTS,{})
    var id: String = facade.get_meta("rural_facade_id","")
    if slots.has(id) or slots.size()>=3:
        queue_free()
        return
    # The procedural shell uses this reference footprint; cancel its scale
    # by building the independent room directly in battlefield metres.
    var footprint := Vector2(facade.scale.x,facade.scale.z).abs()*8.
    var field_seed := int(generated.get_parent().get("map_seed"))
    var lot := Vector2(building.position.x,building.position.z)
    plan = Room.furnish(footprint,field_seed,lot)
    if plan.is_empty():
        queue_free()
        return
    slots[id] = self
    generated.set_meta(ROOT_SLOTS,slots)
    set_process(DisplayServer.get_name()!="headless")

func _process(dt: float) -> void:
    timer -= dt
    if timer>0.:
        return
    timer = CHECK_INTERVAL
    var viewport := get_viewport()
    var camera := viewport.get_camera_3d()
    var active: bool = not (viewport is SubViewport and viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED)
    var near: bool = camera != null and camera.global_position.distance_squared_to(building.global_position)<=RANGE*RANGE
    show_cutaway(bool(near and active))

func show_cutaway(active: bool) -> void:
    active = active and not plan.is_empty() and facade.is_visible_in_tree() and not building.has_meta("broken_stage")
    if active==showing:
        return
    if active and not is_instance_valid(room):
        room = MeshInstance3D.new()
        room.name = "InteriorPreview"
        room.mesh = Room.mesh_for(plan)
        if not paint:
            paint = StandardMaterial3D.new()
            paint.vertex_color_use_as_albedo = true
            paint.roughness = .89
        room.material_override = paint
        room.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
        room.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
        # Keep the preview out of gameplay and structure_damage.gd's
        # recursive search for materials under the existing building.
        generated.add_child(room,true)
    if active:
        former_layers = facade.layers
        room.global_transform = building.global_transform.orthonormalized()
        room.layers = former_layers
        room.show()
        facade.layers = 0
    else:
        facade.layers = former_layers
        room.hide()
    showing = active

func _exit_tree() -> void:
    if showing and is_instance_valid(facade):
        facade.layers = former_layers
    if is_instance_valid(room) and not room.is_queued_for_deletion():
        room.queue_free()
