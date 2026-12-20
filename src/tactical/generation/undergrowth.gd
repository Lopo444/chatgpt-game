extends Node3D
## Dressing only. Never inserts a blocker or changes the generation RNG.
const SIZE := 12
const CropFields = preload("res://src/tactical/generation/crop_fields.gd")
var palette
var terrain
var district
var climate: String
var seed_id: int
var plants: Array[Mesh] = []
var lots := {}
var grid := {}
# Park only a small number of already-generated, hidden visual tiles.
# A walk along a tile boundary should not regenerate the same batches.
const WARM_TILE_LIMIT := 6
var warm_tile_limit := WARM_TILE_LIMIT
var _warm_tiles := {}
var current := Vector2i(99999,99999)
var pending_tiles: Array[Vector2i] = []
var field_noise := FastNoiseLite.new()
var stand_count := 0
var native_foliage := false
var crop_meshes: Array[Mesh] = []
var crop_far_meshes: Array[Mesh] = []
var crop_row_cache := {}
var lod_refresh := 0.
const CROP_CACHE_LIMIT := 24
const NEAR_CROP_RANGE := 8.75
var crop_stages := PackedInt32Array()

func configure(g) -> void:
    terrain = g.terrain_services
    palette = g.landscape
    climate = g.biome
    district = g.district
    seed_id = g.seed_value
    field_noise.seed = seed_id
    field_noise.frequency = .065
    field_noise.fractal_octaves = 3
    native_foliage = not palette.optional_art or not load_authored_plants()
    if native_foliage:
        plants = preload("res://src/tactical/generation/native_ground_cover.gd").build(palette,climate)
    for crop in 3:
        var phase := CropFields.stage(crop,g.crop_month)
        crop_stages.append(phase)
        var growable: bool = climate not in ["desert","snow"] and (palette.battle_crop<0 or palette.battle_crop==crop)
        crop_meshes.append(CropFields.build(palette,crop,phase) if growable else null)
        crop_far_meshes.append(CropFields.build(palette,crop,phase,false) if growable else null)
    index_lots()
    if not native_foliage:
        borders(g.obstacles)

func load_authored_plants() -> bool:
    for key in palette.catalog.plants:
        var path: String = palette.ROOT+key+".glb"
        if not ResourceLoader.exists(path):
            return false
        var source: Node = load(path).instantiate()
        var models := source.find_children("*","MeshInstance3D",true,false)
        if models.is_empty() or not models[0].mesh:
            source.free()
            return false
        var model := models[0] as MeshInstance3D
        var mesh: Mesh = model.mesh.duplicate()
        for i in mesh.get_surface_count():
            var label := str(mesh.surface_get_material(i).resource_name).trim_prefix("Plant_").trim_suffix("_dead")
            var paint := ShaderMaterial.new()
            paint.shader = preload("res://src/tactical/generation/undergrowth.gdshader")
            var tex: String = palette.ROOT+label+".png"
            if not ResourceLoader.exists(tex):
                source.free()
                return false
            paint.set_shader_parameter("leaves",load(tex))
            palette.weather_parameters(paint)
            paint.set_shader_parameter("wind_dir",palette.wind)
            paint.set_shader_parameter("flutter",palette.preset!="performance")
            paint.set_shader_parameter("tree",plants.size()==3)
            paint.set_shader_parameter("branch",label.ends_with("branches"))
            paint.set_shader_parameter("dry",1. if climate=="desert" else .09)
            paint.set_shader_parameter("breeze",palette.breeze)
            mesh.surface_set_material(i,paint)
        plants.append(mesh)
        source.free()
    return plants.size() == 4

func index_lots() -> void:
    for entry in district.accepted:
        var p: Vector2 = entry[0]
        var r: float = entry[1]+1.
        exclude_footprint(p,r)

func exclude_rocks(obstacles: Array) -> void:
    for obstacle in obstacles:
        if obstacle.kind == "rock":
            var p: Vector3 = obstacle.position
            exclude_footprint(Vector2(p.x,p.z),float(obstacle.radius)+.35)

func exclude_footprint(p: Vector2, radius: float) -> void:
    var start := cell(p-Vector2.ONE*radius)
    var end := cell(p+Vector2.ONE*radius)
    for x in range(start.x,end.x+1):
        for z in range(start.y,end.y+1):
            var key := Vector2i(x,z)
            if not lots.has(key):
                lots[key] = []
            lots[key].append([p,radius*radius])

func cell(p: Vector2) -> Vector2i:
    return Vector2i((p/SIZE).floor())

var scars := {}

func disturb(p: Vector2,r: float) -> void:
    var lo := cell(p-Vector2.ONE*r)
    var hi := cell(p+Vector2.ONE*r)
    for x in range(lo.x,hi.x+1):
        for y in range(lo.y,hi.y+1):
            var key := Vector2i(x,y)
            if not scars.has(key):
                scars[key] = []
            scars[key].append([p,r*r])
            crop_row_cache.erase(key)
            if _warm_tiles.has(key):
                _warm_tiles[key].queue_free()
                _warm_tiles.erase(key)
            if grid.has(key):
                grid[key].hide()
                grid[key].queue_free()
                grid.erase(key)
                current = Vector2i(99999,99999)

func free_ground(p: Vector2, pad: float) -> bool:
    return free_ground_marked(p,pad,district.sample(Vector3(p.x,0,p.y)))

func free_ground_marked(p: Vector2, pad: float, m: Color) -> bool:
    if maxf(absf(p.x),absf(p.y))+pad>=district.extent:
        return false
    if m.r>.11 or m.a>.96 or (m.a>.63 and m.a<.70):
        return false
    for scar in scars.get(cell(p),[]):
        if p.distance_squared_to(scar[0])<scar[1]:
            return false
    for lot in lots.get(cell(p),[]):
        if p.distance_squared_to(lot[0])<lot[1]:
            return false
    return pad<.5 or district.clear(p,pad)

func instance_at(p: Vector2, scale_value: float, yaw: float) -> Transform3D:
    var point := Vector3(p.x,0,p.y)
    point.y = terrain.surface_height(point)-.012
    return Transform3D(Basis(Vector3.UP,yaw).scaled(Vector3.ONE*scale_value),point)

func batch(parent: Node3D, group: Array, id: int, distance: float, crop_mesh: Mesh = null, variety := -1) -> void:
    if group.is_empty():
        return
    var data := MultiMesh.new()
    data.transform_format = MultiMesh.TRANSFORM_3D
    data.mesh = crop_mesh if crop_mesh else plants[id]
    data.instance_count = group.size()
    for i in group.size():
        data.set_instance_transform(i,group[i])
    var node := MultiMeshInstance3D.new()
    node.multimesh = data
    if variety>=0:
        node.set_meta("crop_kind",variety)
    node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    if id==2 and palette.preset=="high" and palette.forward:
        node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
    node.visibility_range_end = distance
    node.visibility_range_end_margin = 3.
    parent.add_child(node)

func borders(obstacles: Array) -> void:
    # Broken hedges just beyond road shoulders. Gaps include access spurs.
    var groups := {}
    var rng := RandomNumberGenerator.new()
    rng.seed = seed_id+3411
    # Short garden boundaries stay to the side of the two entry axes.
    if climate!="desert":
        for obj in obstacles:
            if not obj.has("garrison") or rng.randf()>.87:
                continue
            var facing: Vector3 = obj.node.basis.z
            var axis := Vector2(facing.x,facing.z).normalized()
            var center := Vector2(obj.position.x,obj.position.z)
            var side := -1. if rng.randf()<.5 else 1.
            var edge: Vector2 = center+axis.orthogonal()*side*(obj.radius+2.3)
            for i in range(-8,9):
                var p := edge+axis*(i*.66)+axis.orthogonal()*rng.randf_range(-.15,.15)
                if not free_ground(p,.6):
                    continue
                var key := Vector2i((p/64.).floor())
                if not groups.has(key):
                    groups[key] = []
                groups[key].append(instance_at(p,rng.randf_range(1.02,1.53),rng.randf()*TAU))
                stand_count+=1
            if stand_count>=3100:
                break
    for road in district.roads:
        var axis: Vector2 = road.a.direction_to(road.b)
        var length: float = road.a.distance_to(road.b)
        if length<20 or climate=="desert":
            continue
        var side := 1 if rng.randf()>.5 else -1
        for i in range(5,int(length)-5,2):
            var p: Vector2 = road.a+axis*i+axis.orthogonal()*side*(road.w*.5+3.5+rng.randf_range(-.42,.42))
            if field_noise.get_noise_2dv(p)<(.22 if climate=="urban" else .05) or not free_ground(p,.66):
                continue
            var key := Vector2i((p/64.).floor())
            if not groups.has(key):
                groups[key] = []
            groups[key].append(instance_at(p,rng.randf_range(.76,1.24),rng.randf()*TAU))
            stand_count+=1
            if stand_count>=4900:
                break
        if stand_count>=4900:
            break
    for key in groups:
        batch(self,groups[key],2,154. if palette.preset!="performance" else 82.)

func grow(key: Vector2i) -> void:
    var tile := Node3D.new()
    add_child(tile)
    grid[key] = tile
    var rng := RandomNumberGenerator.new()
    rng.seed = hash([seed_id,key])
    var groups := [[],[],[]]
    if native_foliage:
        groups.append([])
    var dense := climate=="forest"
    var count: int = {"desert":20,"snow":49,"urban":132,"forest":380}.get(climate,310)
    if native_foliage:
        count = mini(count,180 if palette.preset=="performance" else 280)
    if palette.preset=="performance":
        count = count*2/3
    elif palette.preset=="high" and palette.forward:
        count = count*4/3
    for i in count:
        var p := (Vector2(key)+Vector2(rng.randf(),rng.randf()))*SIZE
        var mark: Color = district.sample(Vector3(p.x,0,p.y))
        if not free_ground_marked(p,.2,mark):
            continue
        var variety := CropFields.crop_at(mark.a) if climate not in ["desert","snow"] else -1
        var crop := variety >= 0
        if crop and crop_stages[variety] != CropFields.Stage.CUT:
            continue
        if crop and absf(sin(p.dot(palette.rows)*PI/1.45))>(.68 if native_foliage else .53):
            continue
        var shade := field_noise.get_noise_2dv(p)
        if shade<(-.36 if native_foliage and crop else -.23) or (not (native_foliage and crop) and shade<.01 and i%3!=0):
            continue
        var id := 0
        if native_foliage:
            if crop:
                id = 3
            elif shade > .15 and i%7 == 0:
                id = 2
            elif shade > -.06 and i%4 == 0:
                id = 1
        elif crop:
            id = 0
        elif dense and i%5==0:
            id = 1
        elif shade>.19 and i%23==0 and free_ground(p,.65):
            id = 2
        var s := rng.randf_range(1.41,2.84) if id==0 else rng.randf_range(.46,.83)
        if native_foliage:
            s = rng.randf_range(.72,1.29) * (.83 if crop else 1.)
        if climate=="desert" or climate=="snow":
            s *= .62
        groups[id].append(instance_at(p,s,rng.randf()*TAU))
    for id in groups.size():
        batch(tile,groups[id],id,21. if native_foliage and palette.preset=="performance" else 29.)
    grow_crop_rows(tile,key)

func grow_crop_rows(tile: Node3D, key: Vector2i) -> void:
    if not crop_far_meshes.any(func(mesh): return mesh != null):
        return
    var rows: Array = []
    if crop_row_cache.has(key):
        rows = crop_row_cache[key]
        crop_row_cache.erase(key)
    else:
        rows = plan_crop_rows(key)
    crop_row_cache[key] = rows
    if crop_row_cache.size()>CROP_CACHE_LIMIT:
        crop_row_cache.erase(crop_row_cache.keys()[0])
    for variety in 3:
        batch(tile,rows[variety],-1,25. if palette.preset=="performance" else 36.,crop_far_meshes[variety],variety)

func plan_crop_rows(key: Vector2i) -> Array:
    var output := [[],[],[]]
    var across: Vector2 = palette.rows
    var along := across.orthogonal()
    var start := Vector2(key)*SIZE
    var end := start+Vector2.ONE*SIZE
    var center := start+Vector2.ONE*(SIZE*.5)
    var radius := SIZE*.708
    var perf: bool = palette.preset == "performance"
    for variety in 3:
        var mesh := crop_far_meshes[variety]
        if not mesh:
            continue
        var spacing: float = CropFields.ROW_SPACING[variety]
        var gap: float = CropFields.PLANT_SPACING[variety] * (1.44 if perf else 1.)
        var row_start := floori((center.dot(across)-radius)/spacing)
        var row_end := ceili((center.dot(across)+radius)/spacing)
        var along_start := floori((center.dot(along)-radius)/gap)
        var along_end := ceili((center.dot(along)+radius)/gap)
        var plants_in_rows: Array = output[variety]
        for row in range(row_start,row_end+1):
            for index in range(along_start,along_end+1):
                var offset := float(posmod(hash([seed_id,row,index]),997))/997.
                var point := across*(row*spacing+(offset-.5)*.13)+along*((index+(offset-.5)*.32)*gap)
                if point.x<start.x or point.x>=end.x or point.y<start.y or point.y>=end.y:
                    continue
                var sample: Color = district.sample(Vector3(point.x,0.,point.y))
                if CropFields.crop_at(sample.a)!=variety or not free_ground_marked(point,.27,sample):
                    continue
                plants_in_rows.append(instance_at(point,.84+.34*offset,offset*TAU))
                if plants_in_rows.size()>=330:
                    break
            if plants_in_rows.size()>=330:
                break
    return output

func _process(dt: float) -> void:
    var viewport := get_viewport()
    var cam := viewport.get_camera_3d()
    if not cam or not is_visible_in_tree() or (viewport is SubViewport and viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED):
        return
    var p := cam.global_position
    if p.y-terrain.surface_height(p)>34.:
        return
    advance_tiles(Vector2(p.x,p.z),dt)

func _retire_tile(key: Vector2i, incoming: Vector2i) -> void:
    var node: Node3D = grid[key]
    grid.erase(key)
    node.hide()
    if warm_tile_limit<=0:
        node.queue_free()
        return
    _warm_tiles[key] = node
    while _warm_tiles.size()>warm_tile_limit:
        # Keep parked nodes that are already in the new camera window.
        # Otherwise an about-face after two boundary crossings evicts the
        # very strip we are about to restore.
        var evict: Vector2i = key
        for old: Vector2i in _warm_tiles:
            if absi(old.x-incoming.x)>1 or absi(old.y-incoming.y)>1:
                evict = old
                break
        _warm_tiles[evict].queue_free()
        _warm_tiles.erase(evict)

func _activate_tile(key: Vector2i) -> void:
    if not _warm_tiles.has(key):
        grow(key)
        return
    var node: Node3D = _warm_tiles[key]
    _warm_tiles.erase(key)
    # A fresh tile enters the near/far hysteresis from the far mesh.
    # Forget its old camera-relative LOD without rebuilding its instances.
    for batch in node.get_children():
        if batch.has_meta("crop_kind"):
            var variant := int(batch.get_meta("crop_kind"))
            var far: Mesh = crop_far_meshes[variant]
            if batch.multimesh.mesh!=far:
                batch.multimesh.mesh = far
    grid[key] = node
    node.show()

func advance_tiles(camera: Vector2, dt: float) -> void:
    var key := cell(camera)
    var changed := current!=key
    if changed:
        current = key
        pending_tiles.clear()
        for old in grid.keys():
            if absi(old.x-key.x)>1 or absi(old.y-key.y)>1:
                _retire_tile(old,key)
        for x in range(-1,2):
            for y in range(-1,2):
                var tile := key+Vector2i(x,y)
                if not grid.has(tile):
                    pending_tiles.append(tile)
        # Fill the player's tile first, then spread the surrounding work over
        # frames. Never build all nine tiles in the camera-switch frame.
        pending_tiles.sort_custom(func(a: Vector2i,b: Vector2i) -> bool:
            if a==key or b==key:
                return a==key and b!=key
            return camera.distance_squared_to((Vector2(a)+Vector2.ONE*.5)*SIZE) < camera.distance_squared_to((Vector2(b)+Vector2.ONE*.5)*SIZE))
    var grew := not pending_tiles.is_empty()
    if grew:
        _activate_tile(pending_tiles.pop_front())
    lod_refresh -= dt
    if changed or grew or lod_refresh<=0.:
        update_crop_detail(camera)


func update_crop_detail(camera: Vector2) -> void:
    lod_refresh = .10
    if palette.preset=="performance" or not crop_far_meshes.any(func(mesh): return mesh != null):
        return
    for key in grid:
        var center := (Vector2(key)+Vector2.ONE*.5)*SIZE
        var distance := camera.distance_squared_to(center)
        for node in grid[key].get_children():
            if not node.has_meta("crop_kind"):
                continue
            var variety := int(node.get_meta("crop_kind"))
            var data: MultiMesh = node.multimesh
            var was_near := data.mesh == crop_meshes[variety]
            var limit := NEAR_CROP_RANGE + (1.5 if was_near else 0.)
            var near := distance < limit*limit
            if near!=was_near:
                data.mesh = crop_meshes[variety] if near else crop_far_meshes[variety]
