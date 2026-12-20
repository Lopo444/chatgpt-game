extends RefCounted
## Dynamic battlefield A* with infantry/vehicle clearance, lanes and reservations.
var half_extent := 100.0
var cell_size := 4.0
var grid_size := 50
var grids: Dictionary = {}
const DisconnectionMemo = preload("res://src/tactical/route_disconnection_memo.gd")
var disconnection_memos := {}
var native_path_queries := 0
var by_unit := {}
var last_expiry := -3
var expired: Array[Vector3i] = []
var paths := {}
var path_hits := 0
var reservations: Dictionary = {}
var slot_duration := 0.45
var reservation_horizon := 36

var pits := {}
# Each solid source has its own lifetime. Removing one cannot reopen another.
var obstacle_cells := {}
var revision := 0
const Structure := preload("res://src/tactical/structure_damage.gd")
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
    revision+=1
    grids.clear()
    obstacle_cells.clear()
    disconnection_memos.clear()
    reservations.clear()
    by_unit.clear()
    paths.clear()
    last_expiry = -3
    for kind in definitions:
        paths[kind] = {}
        disconnection_memos[kind] = DisconnectionMemo.new()
        grids[kind] = _build_grid(obstacles, routing_clearance(kind),kind)
        if terrain:
            _apply_costs(kind)

func begin_path_slice() -> void:
    for memo: DisconnectionMemo in disconnection_memos.values():
        memo.begin_slice()

func clear_derived_route_proofs() -> void:
    for kind in disconnection_memos:
        disconnection_memos[kind]=DisconnectionMemo.new()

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

func _build_grid(obstacles: Array, clearance: float, kind: String) -> AStarGrid2D:
    var grid := AStarGrid2D.new()
    grid.region = Rect2i(0,0,grid_size,grid_size)
    grid.cell_size = Vector2(cell_size,cell_size)
    grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    grid.update()
    var occupied := PackedByteArray()
    occupied.resize(grid_size*grid_size)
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
                if delta.x*delta.x+delta.z*delta.z<radius*radius:
                    grid.set_point_solid(cell, true)
                    occupied[y*grid_size+x]=1
    obstacle_cells[kind]=occupied
    return grid

func route(from: Vector3, to: Vector3, kind: String = "infantry", lane_index: int = 0, lane_count: int = 1, risk: Dictionary = {}) -> Array[Vector3]:
    var result: Array[Vector3] = []
    var grid: AStarGrid2D = grids.get(kind,grids.get("infantry"))
    if grid == null: return result
    var start := nearest_open(grid,to_cell(from))
    var finish := nearest_open(grid,to_cell(to))
    if start.x < 0 or finish.x < 0: return result
    var memo: DisconnectionMemo = disconnection_memos.get(kind,disconnection_memos.get("infantry"))
    if memo:
        memo.sync(revision,grid)
        if memo.proves_disconnected(start,finish):
            return result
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
        native_path_queries+=1
        cache[pair] = grid.get_id_path(start,finish)
        if memo and cache[pair].is_empty():
            memo.observe_failure(grid,start,finish)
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
    var minimum_radius := 4
    var edge := grid_size-1
    for point in points:
        var cell := to_cell(point)
        # Check center once. Each larger square then only adds its new ring.
        # A later waypoint cannot increase the running minimum.
        if grid.is_point_solid(cell):
            return 0.0
        for r in range(1,minimum_radius+1):
            var left := cell.x-r
            var right := cell.x+r
            var top := cell.y-r
            var bottom := cell.y+r
            var blocked := false
            for x in range(maxi(0,left),mini(edge,right)+1):
                if (top>=0 and grid.is_point_solid(Vector2i(x,top))) or (bottom<=edge and grid.is_point_solid(Vector2i(x,bottom))):
                    blocked = true
                    break
            if not blocked:
                for y in range(maxi(0,top+1),mini(edge,bottom-1)+1):
                    if (left>=0 and grid.is_point_solid(Vector2i(left,y))) or (right<=edge and grid.is_point_solid(Vector2i(right,y))):
                        blocked = true
                        break
            if blocked:
                minimum_radius = r-1
                if minimum_radius==0:
                    return 0.0
                break
    return minf(99.0,float(minimum_radius)*cell_size*2.0)

func to_cell(position:Vector3)->Vector2i:
    return Vector2i(clampi(int(floor((position.x+half_extent)/cell_size)),0,grid_size-1),clampi(int(floor((position.z+half_extent)/cell_size)),0,grid_size-1))
func to_world(cell:Vector2i)->Vector3:
    return Vector3(-half_extent+(float(cell.x)+0.5)*cell_size,0,-half_extent+(float(cell.y)+0.5)*cell_size)
func nearest_open(grid:AStarGrid2D,cell:Vector2i)->Vector2i:
    if not grid.is_point_solid(cell): return cell
    var nearest := Vector2i(-1,-1)
    var best := 163
    for radius in range(1,10):
        # Test each ring once, then stop as soon as the next ring cannot
        # beat this distance. The tie break remains deterministic.
        for dy in range(-radius,radius+1):
            var y := cell.y+dy
            if y<0 or y>=grid_size:
                continue
            var step := 1 if absi(dy)==radius else radius*2
            for dx in range(-radius,radius+1,step):
                var x := cell.x+dx
                var distance := dx*dx+dy*dy
                if x<0 or x>=grid_size or distance>=best:
                    continue
                var test := Vector2i(x,y)
                if not grid.is_point_solid(test):
                    nearest=test
                    best=distance
        if best <= (radius+1)*(radius+1):
            break
    return nearest

# Removing a blocker cannot invalidate a traversable path. Keep issued orders,
# drop cached plans (a shorter route may now exist) and update the footprint.
func refresh_impact(center: Vector3, radius: float) -> void:
    var changed := false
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
                    changed = changed or not grid.is_point_solid(cell)
                    grid.set_point_solid(cell)
                elif kind=="vehicle" and pits.erase(cell):
                    var occupied: PackedByteArray = obstacle_cells[kind]
                    var solid: bool = base<=0 or occupied[y*grid_size+x]!=0
                    changed = changed or grid.is_point_solid(cell)!=solid
                    grid.set_point_solid(cell,solid)
    if changed:
        revision+=1

func remove_blocker(item: Dictionary, obstacles: Array) -> void:
    refresh_blocker(item,obstacles)

# Recompute the affected footprint including overlapping cover and terrain.
func refresh_blocker(item: Dictionary, obstacles: Array) -> void:
    var changed := false
    for kind in grids:
        var clearance: float = routing_clearance(kind)
        var radius: float = item.radius+clearance
        var first := to_cell(item.position-Vector3.ONE*radius)
        var last := to_cell(item.position+Vector3.ONE*radius)
        paths[kind].clear()
        var occupied: PackedByteArray = obstacle_cells[kind]
        var local := []
        for other in obstacles:
            if other.get("destroyed",false):
                continue
            var gap: Vector3 = other.position-item.position
            var range_sq: float = pow(radius+other.radius+clearance,2.)
            # An authored multi-piece shape can have a shifted collision
            # footprint; leave those exact shape checks unfiltered.
            if other.has("pieces") or gap.x*gap.x+gap.z*gap.z<range_sq:
                local.append(other)
        for y in range(first.y,last.y+1):
            for x in range(first.x,last.x+1):
                var cell := Vector2i(x,y)
                var center := to_world(cell)
                if Vector2(center.x-item.position.x,center.z-item.position.z).length_squared()>=radius*radius:
                    continue
                var index := y*grid_size+x
                var terrain_solid: bool = costs.has(kind) and costs[kind][index]<=0
                var obstacle_solid := false
                for other in local:
                    if other.has("pieces"):
                        if Structure.occupies(other,center,clearance):
                            obstacle_solid = true
                            break
                        continue
                    var gap: Vector3 = center-other.position
                    var extent: float = other.radius+clearance
                    if gap.x*gap.x+gap.z*gap.z<extent*extent:
                        obstacle_solid = true
                        break
                occupied[index]=1 if obstacle_solid else 0
                var solid: bool = terrain_solid or obstacle_solid or (kind=="vehicle" and pits.has(cell))
                changed = changed or grids[kind].is_point_solid(cell)!=solid
                grids[kind].set_point_solid(cell,solid)
        obstacle_cells[kind]=occupied
    if changed:
        revision+=1
