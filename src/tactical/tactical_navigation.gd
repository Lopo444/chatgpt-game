extends RefCounted
## Dynamic battlefield A* with infantry/vehicle clearance, lanes and reservations.
var half_extent := 100.0
var cell_size := 4.0
var grid_size := 50
var grids: Dictionary = {}
var reservations: Dictionary = {}
var slot_duration := 0.45
var reservation_horizon := 36

func setup(obstacles: Array, requested_half_extent: float = 100.0) -> void:
    half_extent = requested_half_extent
    grid_size = maxi(24, int(ceil((half_extent * 2.0) / cell_size)))
    rebuild(obstacles)

func rebuild(obstacles: Array) -> void:
    grids.clear()
    reservations.clear()
    grids["infantry"] = _build_grid(obstacles, 1.0)
    grids["vehicle"] = _build_grid(obstacles, 2.8)

func _build_grid(obstacles: Array, clearance: float) -> AStarGrid2D:
    var grid := AStarGrid2D.new()
    grid.region = Rect2i(0,0,grid_size,grid_size)
    grid.cell_size = Vector2(cell_size,cell_size)
    grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
    grid.update()
    for y in range(grid_size):
        for x in range(grid_size):
            var position := to_world(Vector2i(x,y))
            for item in obstacles:
                if bool(item.get("destroyed",false)): continue
                var center: Vector3 = item["position"]
                if Vector2(position.x-center.x,position.z-center.z).length() < float(item["radius"])+clearance:
                    grid.set_point_solid(Vector2i(x,y),true)
                    break
    return grid

func route(from: Vector3, to: Vector3, kind: String = "infantry", lane_index: int = 0, lane_count: int = 1) -> Array[Vector3]:
    var result: Array[Vector3] = []
    var grid: AStarGrid2D = grids.get(kind,grids.get("infantry"))
    if grid == null: return result
    var start := nearest_open(grid,to_cell(from))
    var finish := nearest_open(grid,to_cell(to))
    if start.x < 0 or finish.x < 0: return result
    var cells := grid.get_id_path(start,finish)
    var offset := (float(lane_index)-float(maxi(lane_count-1,0))*0.5)*(2.0 if kind=="infantry" else 3.8)
    for i in range(cells.size()):
        var point := to_world(cells[i])
        if i>0 and i<cells.size()-1 and absf(offset)>0.01:
            var tangent := (to_world(cells[i+1])-to_world(cells[i-1])).normalized()
            var candidate := point+Vector3(-tangent.z,0,tangent.x)*offset
            if not grid.is_point_solid(to_cell(candidate)): point=candidate
        result.append(point)
    if not result.is_empty(): result.remove_at(0)
    return result

func reserve_route(unit_id: int, points: Array[Vector3], speed: float, now: float) -> Array[Vector3]:
    release_unit(unit_id)
    var accepted: Array[Vector3]=[]
    var elapsed:=0.0
    var previous:=points[0] if not points.is_empty() else Vector3.ZERO
    for point in points:
        elapsed += previous.distance_to(point)/maxf(speed,0.1)
        var slot:=int(floor((now+elapsed)/slot_duration))
        var cell:=to_cell(point)
        var key:=_key(cell,slot)
        var attempts:=0
        while reservations.has(key) and int(reservations[key])!=unit_id and attempts<5:
            slot+=1; key=_key(cell,slot); attempts+=1
        reservations[key]=unit_id; accepted.append(point); previous=point
        if accepted.size()>=reservation_horizon: break
    return accepted

func release_unit(unit_id:int)->void:
    for key in reservations.keys():
        if int(reservations[key])==unit_id: reservations.erase(key)

func cleanup_reservations(now:float)->void:
    var minimum:=int(floor(now/slot_duration))-2
    for key in reservations.keys():
        var parts:=str(key).split(":")
        if parts.size()==3 and int(parts[2])<minimum: reservations.erase(key)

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
func _key(cell:Vector2i,slot:int)->String: return "%d:%d:%d"%[cell.x,cell.y,slot]
