extends RefCounted
class_name ProceduralBattlefieldGenerator

const MetadataScript = preload("res://src/tactical/generation/battlefield_metadata.gd")
const TerrainServicesScript = preload("res://src/tactical/generation/terrain_services.gd")
const ReportScript = preload("res://src/tactical/generation/generation_report.gd")
const SIZE_HALF := {"small":70.0,"medium":100.0,"large":160.0,"huge":240.0}
var rng:=RandomNumberGenerator.new()
var root:Node3D
var obstacles:Array=[]
var strategic_points:Array[Dictionary]=[]
var objective_positions:Array[Vector3]=[]
var terrain_services:TacticalTerrainServices
var metadata:BattlefieldMetadata
var report:BattlefieldGenerationReport
var half_extent:=100.0
var biome:="temperate"
var seed_value:=1
var legacy_layout := false
var registry := AssetRegistry.new()
var structure_scenes := {}
var asset_root:="res://assets/tactical/"

func generate(parent:Node3D,size_name:String,biome_name:String,map_seed:int,metadata_path:String = "res://data/tactical/strategic_region.json", location:Dictionary = {})->Dictionary:
    var started:=Time.get_ticks_msec()
    root=Node3D.new();root.name="GeneratedBattlefield";parent.add_child(root)
    half_extent=float(SIZE_HALF.get(size_name,100.0));biome=biome_name;seed_value=map_seed;rng.seed=map_seed
    if location.is_empty():
        metadata = MetadataScript.load_file(metadata_path)
    else:
        # Campaign points must not inherit the demo's Central Europe attributes.
        metadata = MetadataScript.new()
        metadata.longitude = location.longitude
        metadata.latitude = location.latitude
        metadata.region_id = location.get("territory_id", location.region_id)
        metadata.display_name = metadata.region_id
        metadata.climate = biome_name
    if metadata.climate!="":biome=metadata.climate
    terrain_services=TerrainServicesScript.new() as TacticalTerrainServices;root.add_child(terrain_services);terrain_services.configure(map_seed,half_extent,metadata.elevation_scale)
    report=ReportScript.new() as BattlefieldGenerationReport;report.seed=map_seed;report.size_name=size_name;report.biome=biome;report.region_id=metadata.region_id
    obstacles.clear();strategic_points.clear();objective_positions.clear()
    structure_scenes.clear()
    if registry.load_manifest().is_empty():
        for entry in registry.manifest.structures:
            var scene := registry.resolve_scene(entry.id)
            if scene and registry.valid_sockets(scene,entry):
                structure_scenes[entry.id] = scene
    _create_environment();_create_heightfield();_create_roads();_create_water_and_bridges();_create_structure_kits();_create_forest_multimesh();_create_rocks();_place_objectives()
    report.validate(half_extent,obstacles,objective_positions,terrain_services.bridge_features);report.elapsed_ms=Time.get_ticks_msec()-started
    report.save_to("user://last_battlefield_generation_report.json")
    return {"root":root,"obstacles":obstacles,"half_extent":half_extent,"blue_spawn":Vector3(0,terrain_services.elevation_at(Vector3(0,0,half_extent-14)),half_extent-14),"red_spawn":Vector3(0,terrain_services.elevation_at(Vector3(0,0,-half_extent+14)),-half_extent+14),"objective_positions":objective_positions,"terrain_services":terrain_services,"report":report.to_dictionary(),"metadata":metadata}

func _create_environment()->void:
    var world:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR
    var colors={"temperate":Color(0.48,0.66,0.82),"forest":Color(0.42,0.58,0.70),"desert":Color(0.76,0.70,0.59),"snow":Color(0.68,0.74,0.80),"coastal":Color(0.42,0.67,0.82),"urban":Color(0.43,0.48,0.53)}
    env.background_color=colors.get(biome,Color(0.48,0.66,0.82));env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=env.background_color.lightened(0.2);env.ambient_light_energy=0.52;world.environment=env;root.add_child(world)
    var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-52,rng.randf_range(-35,35),0);sun.light_energy=1.5;sun.shadow_enabled=true;root.add_child(sun)

func _create_heightfield() -> void:
    var resolution: int = 48

    if half_extent > 160.0:
        resolution = 80
    elif half_extent > 100.0:
        resolution = 64

    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var uvs := PackedVector2Array()
    var indices := PackedInt32Array()

    #
    # Generate terrain vertices.
    #
    for z in range(resolution + 1):
        for x in range(resolution + 1):
            var normalized_x: float = (
                float(x)
                / float(resolution)
            )

            var normalized_z: float = (
                float(z)
                / float(resolution)
            )

            var world_x: float = lerpf(
                -half_extent,
                half_extent,
                normalized_x
            )

            var world_z: float = lerpf(
                -half_extent,
                half_extent,
                normalized_z
            )

            var sample_position := Vector3(
                world_x,
                0.0,
                world_z
            )

            var world_y: float = float(
                terrain_services.elevation_at(
                    sample_position
                )
            )

            vertices.append(
                Vector3(
                    world_x,
                    world_y,
                    world_z
                )
            )

            normals.append(Vector3.UP)

            uvs.append(
                Vector2(
                    normalized_x,
                    normalized_z
                )
            )

    #
    # Generate clockwise-facing triangles for Godot.
    #
    for z in range(resolution):
        for x in range(resolution):
            var row_width: int = resolution + 1

            var top_left: int = (
                z * row_width
                + x
            )

            var top_right: int = top_left + 1
            var bottom_left: int = top_left + row_width
            var bottom_right: int = bottom_left + 1

            indices.append(top_left)
            indices.append(top_right)
            indices.append(bottom_left)

            indices.append(top_right)
            indices.append(bottom_right)
            indices.append(bottom_left)

    #
    # Build the ArrayMesh.
    #
    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)

    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_TEX_UV] = uvs
    arrays[Mesh.ARRAY_INDEX] = indices

    var terrain_mesh := ArrayMesh.new()

    terrain_mesh.add_surface_from_arrays(
        Mesh.PRIMITIVE_TRIANGLES,
        arrays
    )

    #
    # Create the visible and collided terrain body.
    #
    var terrain_body := StaticBody3D.new()
    terrain_body.name = "HeightfieldTerrain"
    terrain_body.collision_layer = 1

    root.add_child(terrain_body)

    var terrain_visual := MeshInstance3D.new()
    terrain_visual.name = "TerrainVisual"
    terrain_visual.mesh = terrain_mesh
    terrain_visual.material_override = _ground_material()

    terrain_body.add_child(terrain_visual)

    #
    # Generate collision from the same terrain triangles.
    #
    var terrain_collision := CollisionShape3D.new()
    terrain_collision.name = "TerrainCollision"

    var collision_shape := ConcavePolygonShape3D.new()
    collision_shape.set_faces(
        terrain_mesh.get_faces()
    )

    terrain_collision.shape = collision_shape
    terrain_body.add_child(terrain_collision)

    report.increment(
        "terrain_vertices",
        vertices.size()
    )

func _ground_material() -> Material:
    var material := StandardMaterial3D.new()

    var texture_path: String = (
        asset_root
        + "materials/"
        + biome
        + "_ground_albedo.png"
    )

    if ResourceLoader.exists(texture_path):
        var loaded_texture := load(texture_path) as Texture2D

        if loaded_texture != null:
            material.albedo_texture = loaded_texture

        material.uv1_scale = Vector3(
            half_extent / 15.0,
            half_extent / 15.0,
            1.0
        )
    else:
        var fallback_color := Color(
            0.29,
            0.42,
            0.25
        )

        match biome:
            "forest":
                fallback_color = Color(
                    0.20,
                    0.34,
                    0.18
                )
            "desert":
                fallback_color = Color(
                    0.63,
                    0.53,
                    0.34
                )
            "snow":
                fallback_color = Color(
                    0.76,
                    0.80,
                    0.80
                )
            "coastal":
                fallback_color = Color(
                    0.34,
                    0.44,
                    0.29
                )
            "urban":
                fallback_color = Color(
                    0.31,
                    0.33,
                    0.32
                )

        material.albedo_color = fallback_color

    material.roughness = 1.0

    # Keep terrain visible even if a future mesh edit reverses
    # triangle winding.
    material.cull_mode = BaseMaterial3D.CULL_DISABLED

    return material


func _create_roads() -> void:
    var scaled_road_count: float = (
        half_extent
        / 40.0
        * metadata.road_density
    )

    var road_count: int = maxi(
        3,
        int(round(scaled_road_count))
    )

    _road(
        Vector3.ZERO,
        Vector2(
            half_extent * 1.90,
            7.0
        ),
        0.0
    )

    for i in range(road_count - 1):
        var horizontal: bool = (
            i % 2 == 0
        )

        var offset: float = rng.randf_range(
            -half_extent * 0.68,
            half_extent * 0.68
        )

        var road_width: float = rng.randf_range(
            5.0,
            8.0
        )

        var road_position := Vector3.ZERO
        var road_rotation: float = 0.0

        if horizontal:
            road_position = Vector3(
                0.0,
                0.0,
                offset
            )

            road_rotation = rng.randf_range(
                -0.08,
                0.08
            )
        else:
            road_position = Vector3(
                offset,
                0.0,
                0.0
            )

            road_rotation = (
                PI * 0.5
                + rng.randf_range(
                    -0.08,
                    0.08
                )
            )

        _road(
            road_position,
            Vector2(
                half_extent * 1.90,
                road_width
            ),
            road_rotation
        )


func _road(
    position: Vector3,
    size: Vector2,
    rotation_y: float
) -> void:
    var road_length: float = size.x
    var road_width: float = size.y
    var segment_length: float = 3.0

    var segment_count: int = maxi(
        6,
        int(ceil(road_length / segment_length))
    )

    var vertices := PackedVector3Array()
    var normals := PackedVector3Array()
    var uvs := PackedVector2Array()
    var indices := PackedInt32Array()

    var forward := Vector3(
        cos(rotation_y),
        0.0,
        -sin(rotation_y)
    )

    var lateral := Vector3(
        sin(rotation_y),
        0.0,
        cos(rotation_y)
    )

    var half_length: float = road_length * 0.5
    var half_width: float = road_width * 0.5

    # A small offset prevents z-fighting without making units
    # appear to travel beneath the road.
    var surface_offset: float = 0.035

    for segment_index in range(segment_count + 1):
        var fraction: float = (
            float(segment_index)
            / float(segment_count)
        )

        var distance_along: float = lerpf(
            -half_length,
            half_length,
            fraction
        )

        var center_point: Vector3 = (
            position
            + forward * distance_along
        )

        var left_point: Vector3 = (
            center_point
            - lateral * half_width
        )

        var right_point: Vector3 = (
            center_point
            + lateral * half_width
        )

        left_point.y = (
            terrain_services.elevation_at(left_point)
            + surface_offset
        )

        right_point.y = (
            terrain_services.elevation_at(right_point)
            + surface_offset
        )

        vertices.append(left_point)
        vertices.append(right_point)

        normals.append(Vector3.UP)
        normals.append(Vector3.UP)

        var texture_v: float = (
            fraction
            * road_length
            / 8.0
        )

        uvs.append(Vector2(0.0, texture_v))
        uvs.append(Vector2(1.0, texture_v))

    for segment_index in range(segment_count):
        var left_a: int = segment_index * 2
        var right_a: int = left_a + 1
        var left_b: int = (segment_index + 1) * 2
        var right_b: int = left_b + 1

        indices.append(left_a)
        indices.append(right_a)
        indices.append(left_b)

        indices.append(right_a)
        indices.append(right_b)
        indices.append(left_b)

    var arrays: Array = []
    arrays.resize(Mesh.ARRAY_MAX)

    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_TEX_UV] = uvs
    arrays[Mesh.ARRAY_INDEX] = indices

    var road_mesh := ArrayMesh.new()

    road_mesh.add_surface_from_arrays(
        Mesh.PRIMITIVE_TRIANGLES,
        arrays
    )

    var road_visual := MeshInstance3D.new()
    road_visual.name = "GeneratedRoad"
    road_visual.mesh = road_mesh

    var road_material := StandardMaterial3D.new()

    var texture_path: String = (
        asset_root
        + "materials/road_albedo.png"
    )

    if ResourceLoader.exists(texture_path):
        var road_texture := load(texture_path) as Texture2D

        if road_texture != null:
            road_material.albedo_texture = road_texture
    else:
        road_material.albedo_color = Color(
            0.19,
            0.18,
            0.16
        )

    road_material.roughness = 0.95
    road_material.cull_mode = BaseMaterial3D.CULL_DISABLED

    road_visual.material_override = road_material
    root.add_child(road_visual)

    # The movement region stays a simple oriented rectangle.
    # This preserves the vehicle and infantry road bonuses.
    terrain_services.register_road(
        position,
        size,
        rotation_y
    )

    strategic_points.append({
        "position": position,
        "score": 1.5,
        "kind": "road_junction"
    })

    report.increment("roads")


func _create_water_and_bridges() -> void:
    var should_generate_water: bool = (
        biome == "coastal"
        or rng.randf() <= metadata.water_probability
    )

    if not should_generate_water:
        return

    var vertical: bool = rng.randf() < 0.5

    var center := Vector3(
        rng.randf_range(
            -half_extent * 0.25,
            half_extent * 0.25
        ),
        0.0,
        rng.randf_range(
            -half_extent * 0.25,
            half_extent * 0.25
        )
    )

    var river_width: float = rng.randf_range(
        9.0,
        15.0
    )

    var water_size := Vector2(
        half_extent * 1.95,
        river_width
    )

    var water_rotation: float = (
        PI * 0.5
        if vertical
        else 0.0
    )

    var water := MeshInstance3D.new()
    water.name = "GeneratedRiver"

    var water_plane := PlaneMesh.new()
    water_plane.size = water_size

    water.mesh = water_plane

    # Keep water below most visible terrain so a river cannot cover
    # the complete battlefield.
    water.position = Vector3(
        center.x,
        terrain_services.elevation_at(center) - 0.35,
        center.z
    )

    water.rotation.y = water_rotation

    var water_material := StandardMaterial3D.new()

    water_material.albedo_color = Color(
        0.04,
        0.22,
        0.34,
        0.68
    )

    water_material.transparency = (
        BaseMaterial3D.TRANSPARENCY_ALPHA
    )

    water_material.roughness = 0.18
    water_material.metallic = 0.10
    water_material.cull_mode = BaseMaterial3D.CULL_DISABLED

    water.material_override = water_material
    root.add_child(water)

    terrain_services.register_water(
        center,
        water_size,
        water_rotation
    )

    report.increment("rivers")

    var bridge_count: int = 2

    if half_extent > 160.0:
        bridge_count = 4
    elif half_extent > 100.0:
        bridge_count = 3

    for i in range(bridge_count):
        var bridge_fraction: float = (
            float(i)
            / maxf(
                1.0,
                float(bridge_count - 1)
            )
        )

        var along: float = lerpf(
            -half_extent * 0.58,
            half_extent * 0.58,
            bridge_fraction
        )

        var bridge_position := Vector3.ZERO
        var bridge_rotation: float = 0.0

        if vertical:
            bridge_position = Vector3(
                center.x,
                0.0,
                along
            )

            bridge_rotation = 0.0
        else:
            bridge_position = Vector3(
                along,
                0.0,
                center.z
            )

            bridge_rotation = PI * 0.5

        _create_bridge(
            bridge_position,
            Vector2(
                24.0,
                7.0
            ),
            bridge_rotation
        )


func _create_bridge(
    position: Vector3,
    size: Vector2,
    rotation_y: float
) -> void:
    position.y = (
        terrain_services.elevation_at(position)
        + 0.35
    )

    var body := StaticBody3D.new()
    body.name = "GeneratedBridge"
    body.position = position
    body.rotation.y = rotation_y
    body.collision_layer = 1

    root.add_child(body)

    var visual := MeshInstance3D.new()
    visual.name = "BridgeDeck"

    var bridge_mesh := BoxMesh.new()

    bridge_mesh.size = Vector3(
        size.x,
        0.70,
        size.y
    )

    visual.mesh = bridge_mesh

    var material := StandardMaterial3D.new()

    material.albedo_color = Color(
        0.32,
        0.30,
        0.27
    )

    material.roughness = 0.88

    visual.material_override = material
    body.add_child(visual)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = bridge_mesh.size
    collision.shape = shape

    body.add_child(collision)

    terrain_services.register_bridge(
        position,
        size,
        rotation_y
    )

    strategic_points.append({
        "position": position,
        "score": 5.0,
        "kind": "bridge"
    })

    report.increment("bridges")

func _create_structure_kits()->void:
    var clusters:=maxi(2,int(round((half_extent/45.0)*metadata.settlement_density*(0.6+metadata.urbanization))))
    for cluster in range(clusters):
        var center=_random_position(28);var buildings=rng.randi_range(5,10+int(metadata.urbanization*10.0));strategic_points.append({"position":center,"score":3.0+buildings*0.1,"kind":"settlement"})
        for i in range(buildings):
            var pos=center+Vector3(rng.randf_range(-20,20),0,rng.randf_range(-20,20))
            if legacy_layout or _near_spawn(pos,28) or not _clear_site(pos,10.0):
                continue
            _structure(pos,i)

func _clear_site(pos: Vector3, radius: float) -> bool:
    for obstacle in obstacles:
        if pos.distance_to(obstacle.position)<radius+float(obstacle.radius):
            return false
    return true

func _structure(
    position: Vector3,
    index: int
) -> void:
    position.y = terrain_services.elevation_at(
        position
    )

    var variants := ["small_building","medium_building","industrial"]
    var chosen := "%s_%s" % [biome,variants[index % variants.size()]]
    var spec := registry.record(chosen)
    var body := StaticBody3D.new()
    body.name = "GeneratedBuilding_%d" % index
    body.position = position
    body.collision_layer = 1
    root.add_child(body)

    var size := Vector3(
        rng.randf_range(5.5, 10.0),
        rng.randf_range(4.0, 12.0),
        rng.randf_range(5.5, 10.0)
    )

    if structure_scenes.has(chosen):
        body.add_child(structure_scenes[chosen].instantiate())
    else:
        #
        # Main building body
        #
        var visual := MeshInstance3D.new()
        visual.name = "BuildingBody"

        var building_mesh := BoxMesh.new()
        building_mesh.size = size

        visual.mesh = building_mesh
        visual.position.y = size.y * 0.5

        var wall_material := StandardMaterial3D.new()
        wall_material.roughness = 0.92

        match biome:
            "desert":
                wall_material.albedo_color = Color(
                    0.68,
                    0.56,
                    0.38
                )
            "snow":
                wall_material.albedo_color = Color(
                    0.52,
                    0.55,
                    0.57
                )
            "urban":
                wall_material.albedo_color = Color(
                    0.35,
                    0.37,
                    0.40
                )
            _:
                wall_material.albedo_color = Color(
                    0.52,
                    0.43,
                    0.32
                )

        visual.material_override = wall_material
        body.add_child(visual)

        #
        # Contrasting roof makes generated structures visible from
        # the RTS camera.
        #
        var roof := MeshInstance3D.new()
        roof.name = "Roof"

        var roof_mesh := PrismMesh.new()
        roof_mesh.size = Vector3(
            size.x + 0.6,
            2.0,
            size.z + 0.6
        )

        roof.mesh = roof_mesh
        roof.position.y = size.y + 0.95
        roof.rotation_degrees.y = (
            90.0
            if index % 2 == 0
            else 0.0
        )

        var roof_material := StandardMaterial3D.new()
        roof_material.albedo_color = Color(
            0.24,
            0.12,
            0.08
        )
        roof_material.roughness = 0.90

        roof.material_override = roof_material
        body.add_child(roof)

        #
        # Door marker for readability.
        #
        var door := MeshInstance3D.new()
        door.name = "Door"

        var door_mesh := BoxMesh.new()
        door_mesh.size = Vector3(
            1.2,
            2.2,
            0.18
        )

        door.mesh = door_mesh
        door.position = Vector3(
            0.0,
            1.1,
            size.z * 0.5 + 0.10
        )

        var door_material := StandardMaterial3D.new()
        door_material.albedo_color = Color(
            0.12,
            0.08,
            0.05
        )

        door.material_override = door_material
        body.add_child(door)

    #
    # Generator-owned collision remains stable even when Codex later
    # replaces the visual scene.
    #
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = size
    collision.shape = shape
    collision.position.y = size.y * 0.5

    body.add_child(collision)

    var radius: float = (
        maxf(size.x, size.z)
        * 0.63
    )

    obstacles.append({
        "position": position,
        "radius": radius,
        "destroyed": false,
        "node": body,
        "kind": "building",
        "garrison": preload("res://src/tactical/garrison.gd").new(body,size,int(spec.get("capacity",4)))
    })

    terrain_services.register_cover(
        position,
        radius + 4.0,
        0.62
    )

    obstacles.back()["cover"] = terrain_services.cover_features.back()
    report.increment("structures")

func _create_forest_multimesh() -> void:
    var biome_density: float = float(
        {
            "forest": 1.50,
            "temperate": 1.00,
            "coastal": 0.80,
            "snow": 0.70,
            "desert": 0.10,
            "urban": 0.25
        }.get(biome, 1.0)
    )

    var density: float = (
        metadata.forest_cover
        * biome_density
    )

    var count: int = mini(
        1800,
        int(
            half_extent
            * half_extent
            / 52.0
            * density
        )
    )

    if count <= 0:
        return

    #
    # One transform list is shared by the trunk and canopy
    # MultiMeshes so every canopy aligns with its trunk.
    #
    var tree_transforms: Array[Transform3D] = []

    for i in range(count):
        var position: Vector3 = _random_position(8.0)

        position.y = (
            terrain_services.elevation_at(position)
        )

        var scale_value: float = rng.randf_range(
            0.70,
            1.35
        )

        var yaw: float = rng.randf_range(
            0.0,
            TAU
        )

        var basis := Basis(
            Vector3.UP,
            yaw
        ).scaled(
            Vector3.ONE * scale_value
        )

        tree_transforms.append(
            Transform3D(
                basis,
                position
            )
        )

        #
        # A subset acts as navigation blockers. The visible forest
        # remains inexpensive because it uses MultiMesh.
        #
        if i % 7 == 0:
            obstacles.append({
                "position": position,
                "radius": 0.75 * scale_value,
                "destroyed": false,
                "kind": "forest_cluster"
            })

    #
    # Trunks
    #
    var trunk_mesh := CylinderMesh.new()
    trunk_mesh.top_radius = 0.24
    trunk_mesh.bottom_radius = 0.40
    trunk_mesh.height = 4.8
    trunk_mesh.radial_segments = 8

    var trunk_multimesh := MultiMesh.new()
    trunk_multimesh.transform_format = MultiMesh.TRANSFORM_3D
    trunk_multimesh.mesh = trunk_mesh
    trunk_multimesh.instance_count = count

    var trunk_instance := MultiMeshInstance3D.new()
    trunk_instance.name = "ForestTrunks"
    trunk_instance.multimesh = trunk_multimesh

    var trunk_material := StandardMaterial3D.new()
    trunk_material.albedo_color = Color(
        0.25,
        0.16,
        0.08
    )
    trunk_material.roughness = 1.0

    trunk_instance.material_override = trunk_material
    root.add_child(trunk_instance)

    #
    # Canopies
    #
    var canopy_mesh := SphereMesh.new()
    canopy_mesh.radius = 1.65
    canopy_mesh.height = 3.10
    canopy_mesh.radial_segments = 10
    canopy_mesh.rings = 6

    var canopy_multimesh := MultiMesh.new()
    canopy_multimesh.transform_format = MultiMesh.TRANSFORM_3D
    canopy_multimesh.mesh = canopy_mesh
    canopy_multimesh.instance_count = count

    var canopy_instance := MultiMeshInstance3D.new()
    canopy_instance.name = "ForestCanopies"
    canopy_instance.multimesh = canopy_multimesh

    var canopy_material := StandardMaterial3D.new()
    canopy_material.roughness = 1.0

    match biome:
        "forest":
            canopy_material.albedo_color = Color(
                0.08,
                0.27,
                0.08
            )
        "snow":
            canopy_material.albedo_color = Color(
                0.61,
                0.70,
                0.62
            )
        "desert":
            canopy_material.albedo_color = Color(
                0.35,
                0.41,
                0.17
            )
        "coastal":
            canopy_material.albedo_color = Color(
                0.10,
                0.34,
                0.17
            )
        _:
            canopy_material.albedo_color = Color(
                0.11,
                0.32,
                0.10
            )

    canopy_instance.material_override = canopy_material
    root.add_child(canopy_instance)

    #
    # Apply matching transforms.
    #
    for i in range(count):
        var tree_transform: Transform3D = tree_transforms[i]

        var trunk_transform := tree_transform
        trunk_transform.origin.y += (
            2.4
            * trunk_transform.basis.get_scale().y
        )

        trunk_multimesh.set_instance_transform(
            i,
            trunk_transform
        )

        var canopy_transform := tree_transform
        canopy_transform.origin.y += (
            5.3
            * canopy_transform.basis.get_scale().y
        )

        canopy_multimesh.set_instance_transform(
            i,
            canopy_transform
        )

    report.increment(
        "trees",
        count
    )

func _create_rocks()->void:
    var count=mini(240,int(half_extent*metadata.forest_cover));for i in range(count):
        var pos=_random_position(10)
        if legacy_layout or _near_spawn(pos,22) or not _clear_site(pos,2.0):
            continue
        pos.y=terrain_services.elevation_at(pos)
        var size=Vector3.ONE*rng.randf_range(1.0,2.7)
        var body:=StaticBody3D.new()
        body.position=pos
        body.collision_layer=1
        root.add_child(body)
        var visual:=MeshInstance3D.new()
        var box:=BoxMesh.new()
        box.size=size
        visual.mesh=box
        var mat:=StandardMaterial3D.new()
        mat.albedo_color=Color(0.32,0.31,0.29)
        visual.material_override=mat
        body.add_child(visual)
        var collision:=CollisionShape3D.new()
        var shape:=BoxShape3D.new()
        shape.size=size
        collision.shape=shape
        body.add_child(collision)
        obstacles.append({"position":pos,"radius":size.x*0.65,"destroyed":false,"node":body,"kind":"rock"})
        terrain_services.register_cover(pos,size.x+2.5,0.78)
        report.increment("rocks")

func _place_objectives()->void:
    strategic_points.sort_custom(func(a,b):return float(a["score"])>float(b["score"]))
    for point in strategic_points:
        var pos:Vector3=point["position"];var valid=true
        for existing in objective_positions:
            if existing.distance_to(pos)<half_extent*0.28:valid=false;break
        if valid and not _near_spawn(pos,half_extent*0.22):objective_positions.append(pos)
        if objective_positions.size()>=3:break
    while objective_positions.size()<3:
        objective_positions.append(Vector3(-half_extent*0.45+objective_positions.size()*half_extent*0.45,0,0))
    report.increment("objectives",objective_positions.size())

func _random_position(margin:float)->Vector3:return Vector3(rng.randf_range(-half_extent+margin,half_extent-margin),0,rng.randf_range(-half_extent+margin,half_extent-margin))
func _near_spawn(position:Vector3,radius:float)->bool:return position.distance_to(Vector3(0,0,half_extent-14))<radius or position.distance_to(Vector3(0,0,-half_extent+14))<radius
