extends RefCounted
## Dynamic battlefield A* with infantry/vehicle clearance, lanes and reservations.
var half_extent := 100.0
var cell_size := 4.0
var grid_size := 50
var grids: Dictionary = {}
var by_unit := {}
var last_expiry := -3
var expired: Array[Vector3i] = []
var paths := {}
var path_hits := 0
var reservations: Dictionary = {}
var slot_duration := 0.45
var reservation_horizon := 36

var pits := {}
var definitions: Dictionary
var terrain: TacticalTerrainServices
var costs := {}

func setup(obstacles: Array, requested_half_extent: float, catalog_units: Dictionary, surface: TacticalTerrainServices = null) -> void:
    terrain = surface
    pits.clear()
    costs.clear()
    definitions = catalog_units
    half_extent = requested_half_extent
    cell_size = maxf(4.0,ceil(half_extent/192.0))
    grid_size = maxi(24, int(ceil((half_extent * 2.0) / cell_size)))
    rebuild(obstacles)

func rebuild(obstacles: Array) -> void:
    grids.clear()
    reservations.clear()
    by_unit.clear()
    paths.clear()
    last_expiry = -3
    for kind in definitions:
        paths[kind] = {}
        grids[kind] = _build_grid(obstacles, routing_clearance(kind))
        if terrain:
            _apply_costs(kind)

# Reserve turning and chord clearance between grid samples on sector maps.
func routing_clearance(kind: String) -> float:
    return definitions[kind].navigation_clearance+(minf(cell_size*.5,4.) if half_extent>=1000 else 0.)

func _apply_costs(kind: String) -> void:
    var grid: AStarGrid2D = grids[kind]
    if not costs.has(kind):
        var weights := PackedFloat32Array()
        for y in grid_size:
            for x in grid_size:
                weights.append(terrain.route_weight(to_world(Vector2i(x,y)),kind=="vehicle"))
        costs[kind] = weights
    var cached: PackedFloat32Array = costs[kind]
    for y in grid_size:
        for x in grid_size:
            var cell := Vector2i(x,y)
            var weight := cached[y*grid_size+x]
            if weight<=0:
                grid.set_point_solid(cell)
            else:
                grid.set_point_weight_scale(cell,weight)

func _build_grid(obstacles: Array, clearance: float) -> AStarGrid2D:
    var grid := AStarGrid2D.new()
    grid.region = Rect2i(0,0,grid_size,grid_size)
    grid.cell_size = Vector2(cell_size,cell_size)
    grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    grid.update()
    # Only cells inside the expanded obstacle bounds can intersect its circle.
    for item in obstacles:
        if item.get("destroyed", false):
            continue
        var center: Vector3 = item.position
        var radius := float(item.radius) + clearance
        var extent := Vector3(radius, 0, radius)
        var first := to_cell(center - extent)
        var last := to_cell(center + extent)
        for y in range(first.y, last.y + 1):
            for x in range(first.x, last.x + 1):
                var cell := Vector2i(x, y)
                var delta := to_world(cell) - center
                if Vector2(delta.x, delta.z).length() < radius:
                    grid.set_point_solid(cell, true)
    return grid

func route(from: Vector3, to: Vector3, kind: String = "infantry", lane_index: int = 0, lane_count: int = 1, risk: Dictionary = {}) -> Array[Vector3]:
    var result: Array[Vector3] = []
    var grid: AStarGrid2D = grids.get(kind,grids.get("infantry"))
    if grid == null: return result
    var start := nearest_open(grid,to_cell(from))
    var finish := nearest_open(grid,to_cell(to))
    if start.x < 0 or finish.x < 0: return result
    var cache: Dictionary = paths.get(kind,{}) if risk.is_empty() else {}
    var pair := Vector4i(start.x,start.y,finish.x,finish.y)
    if not cache.has(pair):
        if cache.size()>=1024:
            cache.clear()
        # Temporary soft costs never change clearance or contaminate another team cache.
        var previous := {}
        for cell in risk:
            if grid.region.has_point(cell) and not grid.is_point_solid(cell):
                previous[cell] = grid.get_point_weight_scale(cell)
                grid.set_point_weight_scale(cell,previous[cell]*risk[cell])
        cache[pair] = grid.get_id_path(start,finish)
        for cell in previous:
            grid.set_point_weight_scale(cell,previous[cell])
    else:
        path_hits += 1
    var cells: Array[Vector2i] = cache[pair]
    var offset := (float(lane_index)-float(maxi(lane_count-1,0))*0.5)*(2.0 if kind=="infantry" else 3.8)
    for i in range(cells.size()):
        var point := to_world(cells[i])
        if i>0 and i<cells.size()-1 and absf(offset)>0.01:
            var tangent := (to_world(cells[i+1])-to_world(cells[i-1])).normalized()
            var candidate := point+Vector3(-tangent.z,0,tangent.x)*offset
            # Stay within the adjacent lane and never cut through blocked corners.
            var shifted := to_cell(candidate)
            if absf(offset)<=cell_size and not grid.is_point_solid(shifted) and not grid.is_point_solid(Vector2i(shifted.x,cells[i].y)) and not grid.is_point_solid(Vector2i(cells[i].x,shifted.y)):
                point=candidate
        result.append(point)
    if not result.is_empty(): result.remove_at(0)
    return result

func reserve_route(unit_id: int, points: Array[Vector3], speed: float, now: float) -> Array[Vector3]:
    release_unit(unit_id)
    var claims: Array[Vector3i] = []
    var elapsed := 0.0
    for i in mini(points.size(), reservation_horizon):
        if i>0:
            elapsed += points[i-1].distance_to(points[i])/maxf(speed,0.1)
        var cell := to_cell(points[i])
        var key := Vector3i(cell.x,cell.y,floori((now+elapsed)/slot_duration))
        for attempt in 6:
            if not reservations.has(key):
                reservations[key] = unit_id
                claims.append(key)
                break
            key.z += 1
    if not claims.is_empty():
        by_unit[unit_id] = claims
    # Only the near horizon is reserved. Never cut off the actual destination.
    return points.duplicate()

func release_unit(unit_id: int) -> void:
    if by_unit.has(unit_id):
        for key in by_unit[unit_id]:
            if reservations.get(key)==unit_id:
                reservations.erase(key)
        by_unit.erase(unit_id)

func cleanup_reservations(now: float) -> void:
    var minimum := floori(now/slot_duration)-2
    if minimum<=last_expiry:
        return
    last_expiry = minimum
    for key: Vector3i in reservations:
        if key.z<minimum:
            expired.append(key)
    for key in expired:
        reservations.erase(key)
    expired.clear()

func corridor_width(points:Array[Vector3],kind:String)->float:
    if points.is_empty(): return 0.0
    var grid:AStarGrid2D=grids.get(kind,grids.get("infantry"))
    var narrowest:=99.0
    for point in points:
        var cell:=to_cell(point); var free:=0
        for radius in range(1,5):
            var clear:=true
            for y in range(maxi(0,cell.y-radius),mini(grid_size-1,cell.y+radius)+1):
                for x in range(maxi(0,cell.x-radius),mini(grid_size-1,cell.x+radius)+1):
                    if grid.is_point_solid(Vector2i(x,y)): clear=false; break
                if not clear: break
            if clear: free=radius
            else: break
        if free==0:
            return 0.0
        narrowest=minf(narrowest,float(free)*cell_size*2.0)
    return narrowest

func to_cell(position:Vector3)->Vector2i:
    return Vector2i(clampi(int(floor((position.x+half_extent)/cell_size)),0,grid_size-1),clampi(int(floor((position.z+half_extent)/cell_size)),0,grid_size-1))
func to_world(cell:Vector2i)->Vector3:
    return Vector3(-half_extent+(float(cell.x)+0.5)*cell_size,0,-half_extent+(float(cell.y)+0.5)*cell_size)
func nearest_open(grid:AStarGrid2D,cell:Vector2i)->Vector2i:
    if not grid.is_point_solid(cell): return cell
    for radius in range(1,10):
        for y in range(maxi(0,cell.y-radius),mini(grid_size-1,cell.y+radius)+1):
            for x in range(maxi(0,cell.x-radius),mini(grid_size-1,cell.x+radius)+1):
                var test:=Vector2i(x,y)
                if not grid.is_point_solid(test): return test
    return Vector2i(-1,-1)

# Removing a blocker cannot invalidate a traversable path. Keep issued orders,
# drop cached plans (a shorter route may now exist) and update the footprint.
func refresh_impact(center: Vector3, radius: float) -> void:
    var first := to_cell(center-Vector3.ONE*radius)
    var last := to_cell(center+Vector3.ONE*radius)
    for kind in grids:
        paths[kind].clear()
        var grid: AStarGrid2D = grids[kind]
        for y in range(first.y,last.y+1):
            for x in range(first.x,last.x+1):
                var cell := Vector2i(x,y)
                var mid := to_world(cell)
                var point := center.clamp(mid-Vector3.ONE*cell_size*.5,mid+Vector3.ONE*cell_size*.5)
                var delta := absf(terrain.base_surface(point)-terrain.elevation_at(point))
                var slope: float = maxf(terrain.relief.grade(point,Vector3.RIGHT,0.),terrain.relief.grade(point,Vector3.BACK,0.))
                # Deep overlapping impacts can bottom out at the excavation
                # cap. Check the approaches too when both tracks sit on that flat floor.
                if terrain.region and kind=="vehicle" and delta>1.28 and slope<=.54:
                    for axis in [Vector3.RIGHT,Vector3.BACK,Vector3.LEFT,Vector3.FORWARD]:
                        slope = maxf(slope,terrain.relief.grade(point+axis*.9,axis,0.))
                var base: float = costs[kind][y*grid_size+x]
                var load_factor := delta+slope*.8
                grid.set_point_weight_scale(cell,maxf(1.,base)+load_factor*(4. if kind=="vehicle" else .65))
                if kind=="vehicle" and delta>1.28 and slope>.54:
                    pits[cell] = true
                    grid.set_point_solid(cell)
                elif kind=="vehicle" and pits.erase(cell):
                    grid.set_point_solid(cell,base<=0)

func remove_blocker(item: Dictionary, obstacles: Array) -> void:
    refresh_blocker(item,obstacles)

# Recompute the affected footprint including overlapping cover and terrain.
func refresh_blocker(item: Dictionary, obstacles: Array) -> void:
    for kind in grids:
        var clearance: float = routing_clearance(kind)
        var radius: float = item.radius+clearance
        var first := to_cell(item.position-Vector3.ONE*radius)
        var last := to_cell(item.position+Vector3.ONE*radius)
        paths[kind].clear()
        for y in range(first.y,last.y+1):
            for x in range(first.x,last.x+1):
                var cell := Vector2i(x,y)
                var center := to_world(cell)
                if Vector2(center.x-item.position.x,center.z-item.position.z).length_squared()>=radius*radius:
                    continue
                var solid: bool = costs.has(kind) and costs[kind][y*grid_size+x]<=0
                for other in obstacles:
                    if other.get("destroyed",false):
                        continue
                    if other.has("pieces"):
                        if preload("res://src/tactical/structure_damage.gd").occupies(other,center,clearance):
                            solid = true
                            break
                        continue
                    var gap: Vector3 = center-other.position
                    var extent: float = other.radius+clearance
                    if gap.x*gap.x+gap.z*gap.z<extent*extent:
                        solid = true
                        break
                grids[kind].set_point_solid(cell,solid or (kind=="vehicle" and pits.has(cell)))
