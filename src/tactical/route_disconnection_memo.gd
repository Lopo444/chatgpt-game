extends RefCounted
## An empty A* route between open cells is a topology fact, not a terrain-cost fact.
## Cache exact failures and prove only small, completely explored components.
const MAX_PAIRS := 384
const MAX_ISLANDS := 12
const PROBES_PER_REVISION := 16
const FLOOD_LIMIT := 96
const PROBES_PER_SLICE := 4
const ORTHOGONAL := [Vector2i.LEFT,Vector2i.RIGHT,Vector2i.UP,Vector2i.DOWN]

var revision := -1
var grid_owner := 0
var slice_probes := 0
var failed := {}
var fifo: Array[Vector4i] = []
var islands := {}
var probed := {}
var probes := 0
var hits := 0
var dfs_cells := 0
var island_count := 0

func begin_slice() -> void:
    slice_probes=0

func sync(next_revision: int, grid: AStarGrid2D) -> void:
    var owner := grid.get_instance_id()
    if revision==next_revision and grid_owner==owner:
        return
    revision=next_revision
    grid_owner=owner
    failed.clear()
    fifo.clear()
    islands.clear()
    probed.clear()
    probes=0
    island_count=0

func pair_for(a: Vector2i,b: Vector2i) -> Vector4i:
    if a.x>b.x or (a.x==b.x and a.y>b.y):
        return Vector4i(b.x,b.y,a.x,a.y)
    return Vector4i(a.x,a.y,b.x,b.y)

func proves_disconnected(a: Vector2i,b: Vector2i) -> bool:
    var group_a: int = islands.get(a,0)
    var group_b: int = islands.get(b,0)
    if group_a!=group_b or failed.has(pair_for(a,b)):
        hits+=1
        return true
    return false

func observe_failure(grid: AStarGrid2D,a: Vector2i,b: Vector2i) -> void:
    if grid.get_instance_id()!=grid_owner or a==b or not grid.region.has_point(a) or not grid.region.has_point(b) \
            or grid.is_point_solid(a) or grid.is_point_solid(b) or grid.diagonal_mode!=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES:
        return
    var pair := pair_for(a,b)
    if not failed.has(pair):
        if fifo.size()>=MAX_PAIRS:
            failed.erase(fifo.pop_front())
        fifo.append(pair)
        failed[pair]=true
    # A legal diagonal always has a corresponding two-step cardinal path
    # in this grid mode. The four-neighbor flood is therefore exact.
    explore(grid,b)
    explore(grid,a)

func explore(grid: AStarGrid2D,seed: Vector2i) -> void:
    if slice_probes>=PROBES_PER_SLICE or probes>=PROBES_PER_REVISION or island_count>=MAX_ISLANDS or probed.has(seed) or islands.has(seed):
        return
    probes+=1
    slice_probes+=1
    probed[seed]=true
    if grid.is_point_solid(seed):
        return
    var queue: Array[Vector2i] = [seed]
    var visited := {seed:true}
    var read := 0
    while read<queue.size():
        var p := queue[read]
        read+=1
        dfs_cells+=1
        for offset: Vector2i in ORTHOGONAL:
            var next := p+offset
            if not grid.region.has_point(next) or visited.has(next) or grid.is_point_solid(next):
                continue
            if queue.size()>=FLOOD_LIMIT:
                return
            visited[next]=true
            queue.append(next)
    island_count+=1
    for point in queue:
        islands[point]=island_count
