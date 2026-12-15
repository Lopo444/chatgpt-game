extends RefCounted
## Grid A* navigation for a flat RTS test battlefield. Obstacles are static circles.
const HALF: float = 95.0
const CELL: float = 3.0
const WIDTH: int = 64
var _grids: Dictionary = {}

func configure(obstacles: Array) -> void:
    _grids.clear()
    for kind in ["infantry", "vehicle"]:
        var grid := AStarGrid2D.new()
        grid.region = Rect2i(0, 0, WIDTH, WIDTH)
        grid.cell_size = Vector2(CELL, CELL)
        grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
        grid.update()
        var clearance := 1.1 if kind == "infantry" else 2.2
        for y in range(WIDTH):
            for x in range(WIDTH):
                var world := _to_world(Vector2i(x, y))
                for obstacle in obstacles:
                    var center: Vector3 = obstacle["position"]
                    var radius: float = float(obstacle["radius"])
                    if Vector2(world.x - center.x, world.z - center.z).length() < radius + clearance:
                        grid.set_point_solid(Vector2i(x, y), true)
                        break
        _grids[kind] = grid

func route(start: Vector3, destination: Vector3, kind: String) -> Array[Vector3]:
    var points: Array[Vector3] = []
    var grid: AStarGrid2D = _grids.get(kind)
    if grid == null:
        return points
    var source := _nearest_open(grid, _to_cell(start))
    var goal := _nearest_open(grid, _to_cell(destination))
    if source.x < 0 or goal.x < 0:
        return points
    var ids := grid.get_id_path(source, goal)
    if ids.is_empty():
        return points
    for id in ids:
        points.append(_to_world(id))
    if not points.is_empty():
        points.remove_at(0)
    if goal == _to_cell(destination):
        points.append(Vector3(destination.x, 0.0, destination.z))
    return points

func _to_cell(point: Vector3) -> Vector2i:
    return Vector2i(clampi(int(floor((point.x + HALF) / CELL)), 0, WIDTH - 1), clampi(int(floor((point.z + HALF) / CELL)), 0, WIDTH - 1))

func _to_world(cell: Vector2i) -> Vector3:
    return Vector3(-HALF + (float(cell.x) + 0.5) * CELL, 0.0, -HALF + (float(cell.y) + 0.5) * CELL)

func _nearest_open(grid: AStarGrid2D, cell: Vector2i) -> Vector2i:
    if not grid.is_point_solid(cell):
        return cell
    for radius in range(1, 10):
        for y in range(maxi(0, cell.y - radius), mini(WIDTH - 1, cell.y + radius) + 1):
            for x in range(maxi(0, cell.x - radius), mini(WIDTH - 1, cell.x + radius) + 1):
                var candidate := Vector2i(x, y)
                if not grid.is_point_solid(candidate):
                    return candidate
    return Vector2i(-1, -1)
