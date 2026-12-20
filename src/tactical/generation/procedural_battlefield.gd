extends RefCounted
class_name ProceduralBattlefieldGenerator

const MetadataScript = preload("res://src/tactical/generation/battlefield_metadata.gd")
const TerrainServicesScript = preload("res://src/tactical/generation/terrain_services.gd")
const ReportScript = preload("res://src/tactical/generation/generation_report.gd")
const Fieldstone = preload("res://assets/models/terrain/ter_fieldstone_weathered_v01.tscn")
const Farmhouse = preload("res://assets/models/buildings/bld_farmhouse_plaster_v01.tscn")
const MatureSpruce = preload("res://assets/models/terrain/ter_spruce_mature_v01.glb")
const ImplementShed := preload("res://src/tactical/generation/implement_shed.gd")
const TimberBarn = preload("res://assets/models/buildings/bld_barn_timber_v01.tscn")
const RuralBridge = preload("res://assets/models/terrain/ter_rural_bridge_v01.glb")
var farmhouse_mesh: Mesh
var barn_mesh: Mesh
static var barn_paint: ShaderMaterial
static var rural_bridge_mesh: Mesh
const SIZE_HALF := {"small":70.0,"medium":100.0,"large":160.0,"huge":240.0,"local":500.0,"sector":1000.0,"region":2000.0,"theater":4000.0,"bavaria":1000.0,"ukraine":1000.0}
var rng:=RandomNumberGenerator.new()
var root:Node3D
var obstacles:Array=[]
var trunks := {}
var tree_slots := {}

func index_tree(batch: MultiMesh,i: int,p: Vector3) -> void:
    var key := Vector2(p.x,p.z)
    if tree_slots.has(key):
        tree_slots[key].append([batch,i])

var strategic_points:Array[Dictionary]=[]
var objective_positions:Array[Vector3]=[]
var terrain_services:TacticalTerrainServices
var metadata:BattlefieldMetadata
var report:BattlefieldGenerationReport
var half_extent:=100.0
var biome:="temperate"
var seed_value:=1
const District = preload("res://src/tactical/generation/district.gd")
var district: District
const LandformFinish := preload("res://src/tactical/generation/ground_landform_finish.gd")
const Landscape = preload("res://src/tactical/generation/landscape.gd")
const RuralFacade := preload("res://src/tactical/generation/rural_facade_catalog.gd")
const DwellingFit := preload("res://src/tactical/generation/rural_dwelling_fit.gd")
const PairedSash := preload("res://src/tactical/generation/paired_sash_croft.gd")
const TownServiceWorks := preload("res://src/tactical/generation/town_service_works.gd")
var rural_facades := true
var rural_dwelling_fits := true
var paired_sash_crofts := false
var town_works_visuals := true
var implement_sheds := true
var saved_weather := {}
var landscape: Landscape
var ground_cover
const CropFields = preload("res://src/tactical/generation/crop_fields.gd")
var crop_date := 0
var crop_month := 8
const Region = preload("res://src/tactical/generation/regional_relief.gd")
const Frontage := preload("res://src/tactical/generation/district_frontage_v8.gd")
const DISTRICT_VERSION := 8
const PINNED_REVIEW_VERSION := 5
var district_version := DISTRICT_VERSION
var saved_profile := ""
var coordinated := true

func restore_layout(snapshot: Dictionary, marks: Dictionary) -> void:
    if snapshot.is_empty() and marks.is_empty():
        # Exact authored collision reviews are v5 controls, not live
        # generation. A real snapshot always takes precedence over switches.
        if Engine.get_meta(&"meridian_estate_isolated_walkthrough",false)==true \
                or Engine.get_meta(Region.Formations.LEGACY_REVIEW_META,false)==true \
                or "--live-grade-c-cottage" in OS.get_cmdline_user_args():
            district_version=PINNED_REVIEW_VERSION
        return
    # Historical site records after withdrawal had no layout field (6E/F).
    var source := marks if snapshot.is_empty() else snapshot
    district_version = int(source.get("district_version",1 if snapshot.is_empty() else 0))
    coordinated = district_version>0
    legacy_layout = source.get("legacy_layout",not coordinated)
    clear_routes = source.get("clear_routes",snapshot.is_empty())
    saved_profile = marks.get("profile","")

var legacy_layout := false
var clear_routes := true
const Surfaces = preload("res://src/tactical/generation/surface_library.gd")
var registry := AssetRegistry.new()
var structure_scenes := {}
var asset_root:="res://assets/tactical/"

func generate(parent:Node3D,size_name:String,biome_name:String,map_seed:int,metadata_path:String = "res://data/tactical/strategic_region.json", location:Dictionary = {})->Dictionary:
    var started:=Time.get_ticks_msec()
    rural_facades = not "--rural-facades-off" in OS.get_cmdline_user_args()
    rural_dwelling_fits = rural_facades and not "--rural-dwelling-fits-off" in OS.get_cmdline_user_args()
    town_works_visuals = not "--town-works-off" in OS.get_cmdline_user_args()
    implement_sheds = not "--implement-sheds-off" in OS.get_cmdline_user_args()
    paired_sash_crofts = "--paired-sash-crofts" in OS.get_cmdline_user_args()
    root=Node3D.new();root.name="GeneratedBattlefield";parent.add_child(root)
    half_extent=float(SIZE_HALF.get(size_name,100.0));biome=biome_name;seed_value=map_seed;rng.seed=map_seed
    if location.is_empty():
        metadata = MetadataScript.load_file(metadata_path)
        if metadata_path.is_empty():
            metadata.climate = biome_name
    else:
        # Campaign points must not inherit the demo's Central Europe attributes.
        metadata = MetadataScript.new()
        metadata.longitude = location.longitude
        metadata.latitude = location.latitude
        metadata.region_id = location.get("territory_id", location.get("region_id","sandbox"))
        if district_version>=2:
            metadata.strategic_tags.assign(location.get("strategic_tags",[]))
            biome_name = location.get("climate",biome_name)
        metadata.display_name = metadata.region_id
        metadata.climate = biome_name
    if metadata.climate!="":biome=metadata.climate
    crop_month = CropFields.season_month(crop_date,metadata.latitude)
    terrain_services=TerrainServicesScript.new() as TacticalTerrainServices;root.add_child(terrain_services);terrain_services.configure(map_seed,half_extent,metadata.elevation_scale)
    report=ReportScript.new() as BattlefieldGenerationReport;report.seed=map_seed;report.size_name=size_name;report.biome=biome;report.region_id=metadata.region_id
    obstacles.clear();strategic_points.clear();objective_positions.clear()
    structure_scenes.clear()
    if registry.load_manifest().is_empty():
        for entry in registry.manifest.structures:
            var scene := registry.resolve_scene(entry.id)
            if scene and registry.valid_sockets(scene,entry):
                structure_scenes[entry.id] = scene
                for slot in range(1,entry.get("local_variants",[]).size()):
                    structure_scenes[entry.id+str(slot)] = registry.resolve_scene(entry.id,slot)
    district = null
    if coordinated and not legacy_layout:
        district = District.new()
        if district_version>=2:
            terrain_services.region = Region.new()
            terrain_services.region.configure(metadata,size_name,half_extent,map_seed,saved_profile)
        district.region = terrain_services.region
        district.metadata = metadata
        district.init(half_extent,size_name,map_seed,biome=="urban",district_version)
        terrain_services.plan = district
        terrain_services.noise.frequency = 0.0021 if half_extent>=500 else 0.004
        terrain_services.noise.fractal_octaves = 2
        terrain_services.elevation_scale = clampf(half_extent*.013,2.5,10)
    _create_environment()
    if district:
        _district_sites()
        if terrain_services.region and district_version>=5:
            terrain_services.region.apply_layout_formations(map_seed,half_extent,district_version,not district.origin.is_empty())
        _create_heightfield()
    else:
        _create_heightfield()
        _create_roads()
        _create_water_and_bridges()
        _create_structure_kits()
        _place_objectives()
    if district and DisplayServer.get_name()!="headless":
        ground_cover = preload("res://src/tactical/generation/undergrowth.gd").new()
        root.add_child(ground_cover)
        ground_cover.configure(self)
    _create_forest_multimesh()
    _create_rocks()
    if ground_cover:
        ground_cover.exclude_rocks(obstacles)
    report.validate(half_extent,obstacles,objective_positions,terrain_services.bridge_features);report.elapsed_ms=Time.get_ticks_msec()-started
    report.save_to("user://last_battlefield_generation_report.json")
    return {"root":root,"obstacles":obstacles,"half_extent":half_extent,"blue_spawn":Vector3(0,terrain_services.elevation_at(Vector3(0,0,half_extent-14)),half_extent-14),"red_spawn":Vector3(0,terrain_services.elevation_at(Vector3(0,0,-half_extent+14)),-half_extent+14),"objective_positions":objective_positions,"terrain_services":terrain_services,"report":report.to_dictionary(),"metadata":metadata}

func _create_environment()->void:
    var world:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR
    var colors={"temperate":Color(0.48,0.66,0.82),"forest":Color(0.42,0.58,0.70),"desert":Color(0.76,0.70,0.59),"snow":Color(0.68,0.74,0.80),"coastal":Color(0.42,0.67,0.82),"urban":Color(0.43,0.48,0.53)}
    env.background_color=colors.get(biome,Color(0.48,0.66,0.82));env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=env.background_color.lightened(0.2);env.ambient_light_energy=0.85;world.environment=env;root.add_child(world)
    var sky := ProceduralSkyMaterial.new()
    sky.sky_top_color = env.background_color.darkened(0.27)
    sky.sky_horizon_color = env.background_color.lightened(0.44)
    sky.ground_horizon_color = sky.sky_horizon_color
    env.sky = Sky.new()
    env.sky.sky_material = sky
    if "--field-climate-off" in OS.get_cmdline_user_args():
        var panorama := Surfaces.texture("sky.hdr")
        if panorama:
            var sky_map := PanoramaSkyMaterial.new()
            sky_map.panorama = panorama
            sky_map.energy_multiplier = 0.45
            env.sky.sky_material = sky_map
    env.background_mode = Environment.BG_SKY
    env.fog_enabled = true
    env.fog_light_color = sky.sky_horizon_color
    env.fog_density = {"desert":0.0011,"forest":0.001,"snow":0.00125}.get(biome,0.00074)
    if half_extent>=500:
        env.fog_density *= .38
    env.fog_sun_scatter = 0.14
    env.ambient_light_energy = 0.59
    env.ambient_light_color = sky.sky_horizon_color.darkened(.09)
    env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
    env.tonemap_mode = Environment.TONE_MAPPER_ACES
    env.tonemap_exposure = .86
    env.background_energy_multiplier = .79
    var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-52,rng.randf_range(-35,35),0);sun.light_energy=1.32;sun.shadow_enabled=true;root.add_child(sun)
    sun.light_color = Color(1.,.964,.914)
    landscape = Landscape.new()
    root.add_child(landscape)
    landscape.configure(self,sun,env)

func _create_heightfield() -> void:
    var resolution: int = 48

    if half_extent > 160.0:
        resolution = 80
    elif half_extent > 100.0:
        resolution = 64

    if district and half_extent>=500:
        resolution = mini(384,int(half_extent/4))
    if terrain_services.region:
        resolution = clampi(ceili(half_extent*.55),resolution,448)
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

            if terrain_services.region:
                normals.append(Vector3.UP)
                uvs.append(Vector2(normalized_x,normalized_z))
                continue
            var dx := terrain_services.elevation_at(sample_position+Vector3.RIGHT)-terrain_services.elevation_at(sample_position-Vector3.RIGHT)
            var dz := terrain_services.elevation_at(sample_position+Vector3.BACK)-terrain_services.elevation_at(sample_position-Vector3.BACK)
            normals.append(Vector3(-dx,2.,-dz).normalized())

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

    terrain_services.surface_resolution = resolution
    terrain_services.surface_vertices = vertices
    if terrain_services.region:
        # Difference the baked mesh once. All later samples, including feet,
        # shots and the crater grid, interpolate these same triangles.
        var stride := resolution+1
        for i in vertices.size():
            var left := i-1 if i%stride else i
            var right := i+1 if i%stride<resolution else i
            var up := maxi(i-stride,i%stride)
            var down := mini(i+stride,resolution*stride+i%stride)
            normals[i] = (vertices[down]-vertices[up]).cross(vertices[right]-vertices[left]).normalized()
        for i in objective_positions.size():
            objective_positions[i].y = terrain_services.surface_height(objective_positions[i])
        for i in obstacles.size():
            var lot: Dictionary = obstacles[i]
            lot.position.y = terrain_services.surface_height(lot.position)
            lot.node.position = lot.position
            terrain_services.cover_features[i].position = lot.position
    if district:
        for lot in obstacles:
            if lot.has("garrison"):
                var shell = lot.node.get_node_or_null("RegionalShell")
                if shell:
                    shell.position.y = terrain_services.surface_height(lot.position)-lot.position.y
    arrays[Mesh.ARRAY_VERTEX] = vertices
    arrays[Mesh.ARRAY_NORMAL] = normals
    arrays[Mesh.ARRAY_TEX_UV] = uvs
    arrays[Mesh.ARRAY_INDEX] = indices

    var terrain_body := StaticBody3D.new()
    terrain_body.name = "HeightfieldTerrain"
    terrain_body.collision_layer = 1

    root.add_child(terrain_body)

    var terrain_visual := MeshInstance3D.new()
    terrain_visual.name = "TerrainVisual"
    terrain_visual.material_override = _ground_material()

    if district:
        var surface := terrain_visual.material_override as ShaderMaterial
        if surface:
            surface.set_shader_parameter("atlas",district.texture())
            surface.set_shader_parameter("span",half_extent*2)
            if district_version>=5 and landscape.preset!="performance" and (district_version>=6 or LandformFinish.FLAG in OS.get_cmdline_user_args()):
                var landforms := LandformFinish.bake(vertices,resolution,half_extent)
                if landforms:
                    surface.set_shader_parameter("landform_map",ImageTexture.create_from_image(landforms))
                    surface.set_shader_parameter("landform_finish",true)
            var water_atlas := district.water_texture()
            if water_atlas:
                surface.set_shader_parameter("water_atlas",water_atlas)
                surface.set_shader_parameter("has_water_atlas",true)
                if landscape.preset!="performance" and not "--core-stream-stock" in OS.get_cmdline_user_args():
                    var flow := preload("res://src/tactical/generation/stream_flow_atlas.gd").bake(district.water_lines,half_extent)
                    if flow:
                        surface.set_shader_parameter("stream_flow",ImageTexture.create_from_image(flow))
                        surface.set_shader_parameter("stream_flow_enabled",true)
    landscape.log_material_coverage()
    terrain_body.add_child(terrain_visual)
    # District roads are painted in the ground shader. Legacy roads use a
    # separate pass and must not inherit it on the scenery mesh.
    var backdrop_material := terrain_visual.material_override if district else _ground_material()
    preload("res://src/tactical/generation/field_backdrop.gd").build(root,half_extent,resolution,terrain_services,backdrop_material,normals)

    #
    # Generate collision from the same terrain triangles.
    #
    terrain_services.relief.build(terrain_services,terrain_body,terrain_visual,arrays)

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

        var surface := ShaderMaterial.new()
        surface.shader = preload("res://src/tactical/generation/field_ground.gdshader")
        surface.set_shader_parameter("soil", fallback_color)
        Surfaces.bind_maps(surface,Surfaces.COVER.get(biome,Surfaces.COVER.temperate))
        landscape.ground(surface)
        surface.set_shader_parameter("wheat_tint",CropFields.tint(0,CropFields.stage(0,crop_month)))
        surface.set_shader_parameter("corn_tint",CropFields.tint(1,CropFields.stage(1,crop_month)))
        surface.set_shader_parameter("sunflower_tint",CropFields.tint(2,CropFields.stage(2,crop_month)))
        return surface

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

    # Use the identical terrain triangles for roads and ground at every scale.
    var pass_material := ShaderMaterial.new()
    pass_material.shader = preload("res://src/tactical/generation/roads.gdshader")
    var pavement: String = {"urban":"asphalt_03","forest":"asphalt_05"}.get(biome,"asphalt_02")
    Surfaces.bind_maps(pass_material,[pavement,"gravel_stones"])
    var axes := PackedVector4Array()
    var widths := PackedFloat32Array()
    for road in terrain_services.road_segments:
        axes.append(Vector4(road.position.x,road.position.z,cos(road.rotation),sin(road.rotation)))
        widths.append(road.size.y*0.5)
    pass_material.set_shader_parameter("count",mini(32,axes.size()))
    axes.resize(32)
    widths.resize(32)
    pass_material.set_shader_parameter("roads",axes)
    pass_material.set_shader_parameter("widths",widths)
    pass_material.set_shader_parameter("extent",half_extent*0.95)
    root.get_node("HeightfieldTerrain/TerrainVisual").material_override.next_pass = pass_material

func _road(
    position: Vector3,
    size: Vector2,
    rotation_y: float
) -> void:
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

    water.material_override = preload("res://src/tactical/generation/field_water.gd").material_for(
        water_size,landscape.wet,landscape.preset=="performance")
    water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

    # The authored curb and piers are visual only. Keep the old flat
    # collider and crossing bounds exactly where the map placed them.
    var deck_size := Vector3(size.x, 0.70, size.y)
    if rural_bridge_mesh == null:
        var asset := RuralBridge.instantiate()
        var source := asset.find_child("RuralBridge", true, false) as MeshInstance3D
        if source:
            rural_bridge_mesh = source.mesh
        asset.free()
    if rural_bridge_mesh:
        visual.mesh = rural_bridge_mesh
        visual.scale = Vector3(size.x / 24.0, 1.0, size.y / 7.0)
        visual.set_meta("authored_rural_bridge", true)
    else:
        var fallback := BoxMesh.new()
        fallback.size = deck_size
        visual.mesh = fallback
        var material := StandardMaterial3D.new()
        material.albedo_color = Color(.32, .30, .27)
        material.roughness = .88
        visual.material_override = material
    body.add_child(visual)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()
    shape.size = deck_size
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

func _district_sites() -> void:
    for road in district.roads:
        var mid: Vector2 = (road.a+road.b)*.5
        var delta: Vector2 = road.b-road.a
        terrain_services.register_road(Vector3(mid.x,0,mid.y),Vector2(delta.length(),road.w),delta.angle())
    report.increment("roads",district.roads.size())
    for row in district.sites:
        if district.accepted.size()>=district.building_limit:
            break
        var p: Vector2 = row[0]
        var radius := Vector2(row[2],row[3]).length()*.5
        var pos := Vector3(p.x,0,p.y)
        if district.region and not district.origin.is_empty() and not district.bins.get(Vector2i((p/64.).floor()),[]).any(
            func(r):return r.kind!="water" and Geometry2D.get_closest_point_to_segment(p,r.a,r.b).distance_to(p)<36.):
            district.rejected += 1
            continue
        if not district.clear(p,radius+1) or not _clear_site(pos,radius+4.5) or terrain_services._slope_at(pos)>.095:
            district.rejected += 1
            continue
        var index := district.accepted.size()
        var dimensions := Vector3(row[2],rng.randf_range(5.0,9.2),row[3])
        var cottage: bool = half_extent>=500 and not row[4] and (not district.origin.is_empty() or index%8!=2)
        if cottage:
            dimensions.y = rng.randf_range(4.9,7.0)
        var recipe := ""
        if district.region:
            if row.size()>5:
                recipe = row[5]
            elif row[4]:
                recipe = "works" if index%3==0 else "barn"
            elif index%9==0:
                recipe = "barn"
            else:
                recipe = "brick" if index%4<(3 if district.region.name=="ukraine" else 1) else "farm"
            cottage = recipe in ["brick","farm","barn"] and biome!="desert"
            if cottage:
                dimensions.y = rng.randf_range(4.6,6.1) if district.region.name=="ukraine" else rng.randf_range(5.6,7.2)
            district.pad(p,radius,terrain_services.elevation_at(pos))
            district.yard(p,row[1],dimensions.x,dimensions.z)
        var heading: float=row[1]
        var front: Dictionary={}
        if district_version>=8 and district.region and district.origin.is_empty():
            front=Frontage.choose(district,p,heading,dimensions.z,recipe)
            if not front.is_empty():
                heading=front.angle
        _structure(pos,2 if row[4] else index,dimensions,heading,cottage,recipe)
        if not front.is_empty():
            district.frontages.append(front)
            obstacles.back().node.set_meta("street_frontage",front.role)
        if half_extent>=500:
            district.access(p,row[1],dimensions.z)
        district.accepted.append([p,radius])
    district.set_back_crops()
    if not district.frontages.is_empty():
        Frontage.paint(district)
    report.increment("rejected_sites",district.rejected)
    for target in [Vector2(-.49,-.19),Vector2(.07,.04),Vector2(.48,.21)]:
        var best := INF
        var goal := Vector2.ZERO
        for road in district.roads:
            var spot: Vector2 = Geometry2D.get_closest_point_to_segment(target*half_extent,road.a,road.b)
            if spot.distance_squared_to(target*half_extent)<best and not district.deployment(spot,6):
                goal = spot
                best = spot.distance_squared_to(target*half_extent)
        var point := Vector3(goal.x,0,goal.y)
        point.y = terrain_services.elevation_at(point)
        objective_positions.append(point)
    report.increment("objectives",3)

func _create_structure_kits()->void:
    var clusters:=maxi(2,int(round((half_extent/45.0)*metadata.settlement_density*(0.6+metadata.urbanization))))
    for cluster in range(clusters):
        var center=_random_position(28);var buildings=rng.randi_range(5,10+int(metadata.urbanization*10.0));strategic_points.append({"position":center,"score":3.0+buildings*0.1,"kind":"settlement"})
        for i in range(buildings):
            var pos=center+Vector3(rng.randf_range(-20,20),0,rng.randf_range(-20,20))
            if clear_routes and not terrain_services.clear_corridor(pos):
                continue
            if legacy_layout or _near_spawn(pos,28) or not _clear_site(pos,10.0):
                continue
            _structure(pos,i)

func _clear_site(pos: Vector3, radius: float) -> bool:
    for obstacle in obstacles:
        var delta: Vector3 = pos-obstacle.position
        if terrain_services.region:
            delta.y = 0.
        if delta.length()<radius+float(obstacle.radius):
            return false
    return true

func _structure(
    position: Vector3,
    index: int,
    dimensions := Vector3.ZERO,
    heading := 0.0,
    cottage := false,
    recipe := ""
) -> void:
    position.y = terrain_services.elevation_at(
        position
    )

    var variants := ["small_building","medium_building","industrial"]
    var chosen := "%s_%s" % [biome,variants[index % variants.size()]]
    if not structure_scenes.has(chosen):
        chosen = ["field_house","temperate_small_building","field_depot"][index % 3]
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

    if dimensions!=Vector3.ZERO:
        size = dimensions
        body.rotation.y = heading
    # This recipe only affects the visual shell. It must neither call rng
    # nor alter placement, sockets, garrison sizing or save reconstruction.
    var facade_recipe := -1
    if rural_facades and ((cottage and half_extent>=500 and recipe not in ["farm","barn"])
            or (district and landscape.keep_private_shell_layout)):
        facade_recipe = RuralFacade.choose(seed_value,Vector2(position.x,position.z))
    # Compact maps retain authored entrance/opening markers underneath
    # the regional shell. Larger village lots use their original kit.
    if cottage and half_extent>=500:
        var finish := recipe if recipe in ["brick","farm"] else ("brick" if index%4==2 else "farm")
        var home: MeshInstance3D
        if recipe=="farm":
            home = _farmhouse(index%4)
        elif recipe=="barn":
            if implement_sheds and district and district.origin.is_empty() and not landscape.keep_private_shell_layout                     and ImplementShed.selected(seed_value,Vector2(position.x,position.z),size):
                home = ImplementShed.make(size)
                if home:
                    landscape.weather_parameters(home.material_override)
            if not home:
                home = _timber_barn(index%4)
        else:
            if rural_dwelling_fits and facade_recipe>=0 and finish=="brick" and not landscape.keep_private_shell_layout:
                home = DwellingFit.make(size)
                if home:
                    home.set_meta("rural_source_recipe",RuralFacade.identifier(facade_recipe))
                    if (paired_sash_crofts and district and district_version>=PINNED_REVIEW_VERSION
                            and not legacy_layout and not landscape.optional_art):
                        PairedSash.apply(home,terrain_services,position,body.basis,size,seed_value)
            if not home:
                var village := preload("res://src/tactical/generation/village_house.gd")
                home = village.new().make(index%4,false,true,facade_recipe)
                home.material_override = landscape.cottage_material(finish,index%4)
                village.bind_trim(home)
        body.set_meta("visual_architecture",finish)
        if not home.has_meta("rural_dwelling_fit") and not home.has_meta("implement_shed"):
            home.scale = size/Vector3(8,6.4,8)
        body.add_child(home)
    elif structure_scenes.has(chosen):
        var variant_key: String = chosen + str((absi(roundi(position.x)) + index) % 3)
        var building: Node3D = structure_scenes.get(variant_key,structure_scenes[chosen]).instantiate()
        if spec.has("reference_size"):
            var ref: Array = spec.reference_size
            building.scale = size / Vector3(ref[0],ref[1],ref[2])
        Surfaces.structure(building,chosen)
        body.add_child(building)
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
    # Only accepted, explicitly designated portable works receive this art.
    # Keep the original prefab and marker hierarchy for garrison and saves.
    if town_works_visuals and recipe=="works" and not cottage and not landscape.keep_private_shell_layout:
        var works := TownServiceWorks.make(size)
        if works:
            for visual in body.find_children("*","MeshInstance3D",true,false):
                visual.hide()
            body.add_child(works)
    # Generator-owned collision remains stable even when Codex later
    # replaces the visual scene.
    #
    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = size
    collision.shape = shape
    collision.position.y = size.y * 0.5

    body.add_child(collision)

    if district and landscape.keep_private_shell_layout:
        # Keep original socket hierarchies, dimensions and garrison IDs.
        var variant := absi(hash([seed_value,position]))
        var style := (variant>>5)%4
        var zone := terrain_services.noise.get_noise_2d(position.x*2.7+89,position.z*2.7-51)
        var kind := "brick" if variant%2 else "farm"
        if biome=="urban" or (not cottage and half_extent>=500.):
            kind = "works" if zone>.05 or variant%9==2 else "apartments"
        elif variant%7==3 and biome not in ["desert","coastal"]:
            kind = "barn"
        if not recipe.is_empty():
            kind = recipe
        if biome=="desert":
            kind = "apartments" if index%4 else "works"
        var assets: Array = landscape.catalog.shells[kind]
        if assets.all(func(key):return not landscape.optional_pair(key).is_empty()):
            var cover: MeshInstance3D
            match kind:
                "farm": cover = _farmhouse(style)
                "barn": cover = _timber_barn(style)
                _: cover = preload("res://src/tactical/generation/village_house.gd").new().regional(
                    kind,style,landscape,facade_recipe if kind=="brick" else -1)
            for part in body.get_children():
                if part is Node3D and not part is CollisionShape3D:
                    part.hide()
            cover.name = "RegionalShell"
            cover.scale = size/Vector3(8.,6.4,8.)
            body.add_child(cover)
            body.set_meta("architecture",kind)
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

    if district:
        var slots = obstacles.back().garrison
        for offsets in [slots.entrances,slots.openings]:
            for i in offsets.size():
                offsets[i] = body.basis*offsets[i]
        obstacles.back().radius = Vector2(size.x,size.z).length()*.5
    obstacles.back()["cover"] = terrain_services.cover_features.back()
    report.increment("structures")

func _farmhouse(style: int) -> MeshInstance3D:
    # The wrapper is an authoring preview; each lot only needs one render node.
    if farmhouse_mesh == null:
        var asset := Farmhouse.instantiate()
        farmhouse_mesh = asset.get_node("Source/Farmhouse").mesh
        asset.free()
    var shell := MeshInstance3D.new()
    shell.name = "FarmhouseExterior"
    shell.mesh = farmhouse_mesh
    shell.set_meta("authored_farmhouse",true)
    var finish := landscape.cottage_material("farm",style)
    finish.set_shader_parameter("cottage_uv",true)
    finish.set_shader_parameter("chimney_brick",preload("res://assets/textures/field_materials/brick_color.jpg"))
    shell.material_override = finish
    return shell

func _timber_barn(style: int) -> MeshInstance3D:
    if barn_mesh == null:
        var asset := TimberBarn.instantiate()
        var source := asset.get_node("Source/TimberBarn") as MeshInstance3D
        barn_mesh = source.mesh
        if barn_paint == null:
            barn_paint = source.material_override.duplicate() as ShaderMaterial
            # Shader-only maps don't trigger Godot's 3D texture-import detection.
            # Build one reusable mip chain per map, not one per barn or battle.
            for slot in ["wood_color","wood_data","iron_color","iron_data","brick_color","brick_data"]:
                var tex := barn_paint.get_shader_parameter(slot) as Texture2D
                var image := tex.get_image()
                if image and not image.has_mipmaps() and image.generate_mipmaps()==OK:
                    barn_paint.set_shader_parameter(slot,ImageTexture.create_from_image(image))
        asset.free()
    var shell := MeshInstance3D.new()
    shell.name = "TimberBarnExterior"
    shell.mesh = barn_mesh
    shell.set_meta("authored_barn",true)
    var finish := barn_paint.duplicate() as ShaderMaterial
    finish.set_shader_parameter("use_normals",landscape.preset!="performance")
    finish.set_shader_parameter("finish_variant",[.26,.38,.53,.68][style])
    landscape.weather_parameters(finish)
    shell.material_override = finish
    return shell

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

    if district and half_extent>=500:
        count = mini(16800,count*6)
    if count <= 0:
        return

    #
    # One transform list is shared by the trunk and canopy
    # MultiMeshes so every canopy aligns with its trunk.
    #
    trunks.clear()
    tree_slots.clear()
    var tree_transforms: Array[Transform3D] = []
    var footprints: Array[Rect2] = []
    for obj in obstacles:
        if obj.has("garrison"):
            var size: Vector3 = obj.node.find_children("*","CollisionShape3D",false,false)[0].shape.size
            var half := Vector2(size.x,size.z)*.5
            if district and district.region:
                half = Vector2.ONE*obj.radius
            footprints.append(Rect2(Vector2(obj.position.x,obj.position.z)-half,half*2).grow(1.3))

    var regional: bool = district!=null and district.region!=null
    var planted := {}
    var belt_count := mini(count/4,district.belts.size()) if regional else 0
    var garden_count := mini(count/6,district.gardens.size()) if regional else 0
    for i in range(count):
        var position: Vector3 = _random_position(8.0)

        if district and half_extent>=500 and i%8!=0 and not tree_transforms.is_empty():
            var previous := tree_transforms[-1].origin
            position = previous+Vector3(sin(i*8.7),0,cos(i*3.48))*float(4+i%11)
        var garden := i>=belt_count and i<belt_count+garden_count
        if garden:
            var sapling: Vector2 = district.gardens[i-belt_count]
            position = Vector3(sapling.x,0,sapling.y)
        elif i<belt_count:
            var belt: Vector2 = district.belts[i*district.belts.size()/belt_count]
            position = Vector3(belt.x,0,belt.y)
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

        if district:
            var p := Vector2(position.x,position.z)
            var use := district.sample(position).a
            var grove := terrain_services.noise.get_noise_2d(p.x*5+182,p.y*5-331)
            if regional:
                if not district.clear(p,1.8) or (use>.63 and use<.7):
                    continue
                var density_field := district.woods.get_noise_2dv(p)+grove*.35
                if i>=belt_count and not garden:
                    if use>.24 and use<.5 and density_field<.52:
                        continue
                    if use<.8 and density_field<(-.14 if biome=="forest" else .035):
                        continue
                    if use>.8 and density_field<-.34:
                        continue
                if garden:
                    basis = basis.scaled(Vector3.ONE*.78)
                var key := Vector2i((p/2.75).floor())
                if planted.has(key):
                    continue
                planted[key] = true
            elif not district.clear(p,1.8) or (use<.8 and (grove<-.08 or (use>.24 and use<.5 and i%13!=0))):
                continue
        var clear := true
        for footprint in footprints:
            if footprint.has_point(Vector2(position.x,position.z)):
                clear = false
                break
        if clear:
            basis = basis.scaled(Vector3(1,1.0+0.09*sin(yaw*2),1))
            var cell := Vector2i(floori(position.x/10.),floori(position.z/10.))
            if not trunks.has(cell):
                trunks[cell] = []
            trunks[cell].append(position)
            var foot := position
            foot.y = terrain_services.surface_height(position)-.045
            tree_transforms.append(Transform3D(basis,foot))

        #
        # A subset acts as navigation blockers. The visible forest
        # remains inexpensive because it uses MultiMesh.
        #
        if clear and i % (49 if district and half_extent>=500 else 7) == 0:
            tree_slots[Vector2(position.x,position.z)] = []
            obstacles.append({
                "position": position,
                "radius": 0.75 * scale_value,
                "destroyed": false,
                "kind": "forest_cluster"
            })

    #
    # Trunks
    #
    count = tree_transforms.size()
    if count==0:
        return
    if biome != "desert" and _create_spruce_visuals(tree_transforms):
        report.increment("trees",count)
        return
    var spruce := registry.local_scene(registry.manifest.get("local_catalog",{}).get("conifer","spruce"))
    if spruce and biome != "desert":
        var tree := spruce.instantiate()
        var branches := tree.find_child("Spruce",true,false) as MeshInstance3D
        if branches and branches.mesh:
            var stand := MultiMeshInstance3D.new()
            stand.name = "ForestCanopies"
            var batch := MultiMesh.new()
            batch.transform_format = MultiMesh.TRANSFORM_3D
            batch.mesh = branches.mesh
            batch.instance_count = count
            for i in count:
                batch.set_instance_transform(i,tree_transforms[i])
                if not district:
                    index_tree(batch,i,tree_transforms[i].origin)
            stand.multimesh = batch
            if district:
                var crown := CylinderMesh.new()
                crown.radial_segments = 7
                crown.rings = 1
                crown.top_radius = .06
                var bounds := branches.mesh.get_aabb()
                crown.bottom_radius = bounds.size.x*.34
                crown.height = bounds.size.y*.83
                var chunks := {}
                for t in tree_transforms:
                    var key := Vector2i(floori(t.origin.x/128),floori(t.origin.z/128))
                    if not chunks.has(key):
                        chunks[key] = []
                    chunks[key].append(t)
                for key in chunks:
                    var canopy: Array = chunks[key]
                    if ground_cover and not ground_cover.native_foliage and ground_cover.plants.size()==4:
                        # Switch entire spatial batches together to keep roots fixed at the transition.
                        _grove(canopy,ground_cover.plants[3],false,0,0,landscape.fir_distance)
                        _grove(canopy,branches.mesh,false,0,landscape.fir_distance)
                    else:
                        _grove(canopy,branches.mesh,false,0)
                    _grove(chunks[key],crown,true,bounds.get_center().y)
                stand.free()
            else:
                root.add_child(stand)
            tree.free()
            report.increment("trees",count)
            return
        tree.free()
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

    var bark := Surfaces.texture("tree_bark_03_color.jpg")
    if bark:
        trunk_material.albedo_texture = bark
        trunk_material.albedo_color = Color.WHITE
        trunk_material.uv1_scale = Vector3(1,2,1)
    trunk_instance.material_override = trunk_material
    root.add_child(trunk_instance)

    #
    # Canopies
    #
    var crown := preload("res://assets/models/terrain/ter_crown_opaque_v01.glb").instantiate()
    var foliage: MeshInstance3D = crown.find_child("Crown",true,false)
    var canopy_mesh := foliage.mesh
    crown.free()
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

    canopy_material.vertex_color_use_as_albedo = true
    canopy_material.albedo_color = canopy_material.albedo_color.lightened(0.65)
    canopy_instance.material_override = canopy_material
    root.add_child(canopy_instance)

    #
    # Apply matching transforms.
    #
    for i in range(count):
        var tree_transform: Transform3D = tree_transforms[i]

        index_tree(trunk_multimesh,i,tree_transform.origin)
        index_tree(canopy_multimesh,i,tree_transform.origin)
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

func _create_spruce_visuals(transforms: Array[Transform3D]) -> bool:
    var asset := MatureSpruce.instantiate()
    var authored := asset.find_child("MatureSpruce", true, false) as MeshInstance3D
    var near_mesh: Mesh = authored.mesh if authored else null
    if not near_mesh or near_mesh.get_surface_count() != 2:
        asset.free()
        return false
    near_mesh = near_mesh.duplicate()
    for surface in near_mesh.get_surface_count():
        var material := near_mesh.surface_get_material(surface) as StandardMaterial3D
        if not material or not material.albedo_texture:
            asset.free()
            return false
        if material.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
            material = material.duplicate()
            # Alpha-tested needle cards are cheaper and sort correctly in dense stands.
            material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
            material.alpha_scissor_threshold = 0.36
            material.cull_mode = BaseMaterial3D.CULL_DISABLED
            material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
            if biome == "snow":
                material.albedo_color = Color(1.04, 1.12, 1.20)
            near_mesh.surface_set_material(surface, material)
    asset.free()

    var far_asset := preload("res://assets/models/terrain/ter_crown_opaque_v01.glb").instantiate()
    var far_crown_instance := far_asset.find_child("Crown", true, false) as MeshInstance3D
    var far_crown := far_crown_instance.mesh if far_crown_instance else null
    far_asset.free()
    if not far_crown:
        return false

    var crown_mat := StandardMaterial3D.new()
    crown_mat.vertex_color_use_as_albedo = true
    crown_mat.albedo_color = Color(0.55, 0.64, 0.48) if biome != "snow" else Color(0.66, 0.72, 0.65)
    crown_mat.roughness = 1.0
    var bark_mat := StandardMaterial3D.new()
    bark_mat.albedo_color = Color(0.20, 0.15, 0.10)
    bark_mat.roughness = 1.0
    var far_trunk := CylinderMesh.new()
    far_trunk.radial_segments = 6
    far_trunk.rings = 0
    far_trunk.height = 4.8
    far_trunk.top_radius = 0.14
    far_trunk.bottom_radius = 0.28
    var proxy := CylinderMesh.new()
    proxy.radial_segments = 7
    proxy.rings = 0
    proxy.height = 6.3
    proxy.top_radius = 0.08
    proxy.bottom_radius = 1.22

    # Stable chunks keep roots and LOD ranges consistent in both camera modes.
    var chunks := {}
    for transform in transforms:
        var p := transform.origin
        var key := Vector2i(floori(p.x / 60.0), floori(p.z / 60.0))
        if not chunks.has(key):
            chunks[key] = []
        chunks[key].append(transform)
    var cutoff := minf(144.0, landscape.fir_distance * 0.74)
    for key in chunks:
        var items: Array = chunks[key]
        var bounds := AABB(items[0].origin, Vector3.ZERO)
        for t: Transform3D in items:
            var scale := t.basis.get_scale()
            var horizontal := maxf(scale.x, scale.z)
            bounds = bounds.expand(t.origin + Vector3(3.3 * horizontal, 8.5 * scale.y, 3.3 * horizontal))
            bounds = bounds.expand(t.origin - Vector3(3.3 * horizontal, 0.12 * scale.y, 3.3 * horizontal))
        _spruce_batch(items, near_mesh, "ForestCanopiesNear", bounds, 0.0, cutoff, 0.0, null)
        _spruce_batch(items, far_crown, "ForestCanopiesFar", bounds, cutoff, 1200.0, 5.3, crown_mat)
        _spruce_batch(items, far_trunk, "ForestTrunks", bounds, cutoff, 1200.0, 2.4, bark_mat)
        _spruce_batch(items, proxy, "CrownShadows", bounds, 0.0, landscape.shadow_range + 82.0, 4.64, null)
    return true

func _spruce_batch(items: Array, mesh: Mesh, label: String, bounds: AABB, begin: float, end: float, height: float, material: Material) -> void:
    var stand := MultiMeshInstance3D.new()
    stand.name = "%s_%s_%s" % [label, floori(bounds.get_center().x), floori(bounds.get_center().z)]
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = items.size()
    for i in items.size():
        var t: Transform3D = items[i]
        index_tree(batch, i, t.origin)
        batch.set_instance_transform(i, t.translated_local(Vector3.UP * height))
    stand.multimesh = batch
    stand.custom_aabb = bounds
    stand.material_override = material
    stand.visibility_range_begin = begin
    stand.visibility_range_end = end
    stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if label == "CrownShadows" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    root.add_child(stand)


func _grove(items: Array, mesh: Mesh, silhouette: bool, height: float, near_range := 0, far_range := 1200) -> void:
    var stand := MultiMeshInstance3D.new()
    stand.name = "CrownShadows" if silhouette else "ForestCanopies"
    var batch := MultiMesh.new()
    batch.transform_format = MultiMesh.TRANSFORM_3D
    batch.mesh = mesh
    batch.instance_count = items.size()
    for i in items.size():
        var t: Transform3D = items[i]
        index_tree(batch,i,t.origin)
        batch.set_instance_transform(i,t.translated_local(Vector3.UP*height))
    stand.multimesh = batch
    stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if silhouette else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    stand.visibility_range_begin = near_range
    stand.visibility_range_begin_margin = 0
    stand.visibility_range_end = landscape.shadow_range+82 if silhouette else far_range
    stand.visibility_range_end_margin = 30 if far_range==1200 else 0
    root.add_child(stand)

func _create_rocks()->void:
    # One shared authored mesh; placement, collision, and cover are unchanged.
    var rock_asset := Fieldstone.instantiate()
    var rock_mesh: Mesh = rock_asset.get_node("Source/Fieldstone").mesh
    rock_asset.free()
    var count=mini(240,int(half_extent*metadata.forest_cover));for i in range(count):
        var pos=_random_position(10)
        if district and not district.clear(Vector2(pos.x,pos.z),3.0):
            continue
        if legacy_layout or _near_spawn(pos,22) or not _clear_site(pos,2.0):
            continue
        pos.y=terrain_services.elevation_at(pos)
        var size=Vector3.ONE*rng.randf_range(1.0,2.7)
        var body:=StaticBody3D.new()
        body.position=pos
        body.collision_layer=1
        root.add_child(body)
        var visual:=MeshInstance3D.new()
        visual.mesh=rock_mesh
        # The exported surface already has portable color and relief maps.
        visual.position.y = terrain_services.surface_height(pos)-pos.y
        visual.scale=size*Vector3(1.18,1.05,1.03)
        visual.rotation.y=pos.x+pos.z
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
