extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")

class CoverProbe extends "res://src/tactical/generation/undergrowth.gd":
    var builds := 0
    var audit := false
    var audit_rows := {}
    func grow(key: Vector2i) -> void:
        builds+=1
        super.grow(key)
    func batch(parent: Node3D, group: Array, id: int, distance: float, crop_mesh: Mesh = null, variety := -1) -> void:
        if audit and parent!=self and not group.is_empty():
            var node_id := parent.get_instance_id()
            if not audit_rows.has(node_id):
                audit_rows[node_id]=[]
            audit_rows[node_id].append([id,variety,distance,hash(group),group.size()])
        super.batch(parent,group,id,distance,crop_mesh,variety)

var errors := 0
func _initialize() -> void:
    run.call_deferred()

func check(ok: bool, what: String) -> void:
    if not ok:
        errors+=1
        printerr(what)

func cover_for(field, warm: bool, audited: bool) -> CoverProbe:
    var c := CoverProbe.new()
    c.audit=audited
    c.warm_tile_limit=6 if warm else 0
    field.add_child(c)
    c.configure(field.battlefield_generator)
    c.exclude_rocks(field.obstacles)
    c.set_process(false)
    return c

func trace(base: Vector2) -> Array[Vector2]:
    var points: Array[Vector2] = []
    for i in 18:
        for tick in 5:
            points.append(base+Vector2(.65 if i%2 else -.65,0.))
    return points

func fingerprint(c: CoverProbe) -> int:
    var keys := c.grid.keys()
    keys.sort()
    var out := []
    for key in keys:
        var node: Node3D = c.grid[key]
        var lods := []
        for batch in node.get_children():
            if batch.has_meta("crop_kind"):
                var crop := int(batch.get_meta("crop_kind"))
                lods.append(batch.multimesh.mesh==c.crop_meshes[crop])
        out.append([key,c.audit_rows.get(node.get_instance_id(),[]),lods,node.visible])
    return hash(out)

func run() -> void:
    for row in [[81213,"forest"],[81210,"temperate"]]:
        var field = FIELD.instantiate()
        field.map_seed=row[0]
        field.map_biome=row[1]
        field.map_size="local"
        field.strategic_region_metadata=""
        root.add_child(field)
        field.set_process(false)
        field.set_physics_process(false)
        var base := Vector2.ZERO
        var g = field.battlefield_generator
        # Use the actual generated crop/forest classification on a grid edge.
        for x in range(-16,17):
            for z in range(-16,17):
                var point := Vector3(x*12.,0.,z*12.+6.)
                var land: Color = g.district.sample(point)
                if land.r<=.11 and (land.a>.75 and land.a<.95 if row[1]=="forest" else land.a>.27 and land.a<.45):
                    base=Vector2(point.x,point.z)
                    break
            if base!=Vector2.ZERO:
                break
        check(base!=Vector2.ZERO,"A witnessed generated forest or crop edge is required")
        var points := trace(base)
        var stock := cover_for(field,false,true)
        var warm := cover_for(field,true,true)
        for i in points.size():
            var active_before := warm.grid.keys()
            stock.advance_tiles(points[i],.016)
            warm.advance_tiles(points[i],.016)
            check(fingerprint(stock)==fingerprint(warm),"Visible tile/transform/LOD parity failed at frame %d" % i)
            check(warm.grid.size()<=9 and warm._warm_tiles.size()<=6,"Active or retained tile cap exceeded")
            var added := 0
            for key in warm.grid:
                added += int(not active_before.has(key))
                check(not warm._warm_tiles.has(key),"A tile appears in both active and hidden registries")
            check(added<=1,"Streaming spent more than one activation in one update")
            for hidden in warm._warm_tiles.values():
                check(not hidden.visible,"Retired tile still visible")
        if row[1]=="temperate":
            var crop_witness := false
            for tile_rows in warm.audit_rows.values():
                for batch in tile_rows:
                    crop_witness = crop_witness or batch[1]>=0
            check(crop_witness,"Farmland comparison must actually exercise instance and LOD parity on crops")
        check(warm.builds<stock.builds*.5,"Oscillation must avoid at least half of tile builds")
        # Cross a second strip, filling the cache, then reverse into its
        # oldest part. The incoming strip must not lose to outgoing nodes.
        var camera := points.back() as Vector2
        var anchor: Vector2i = warm.cell(camera)
        var reuse_key := anchor-Vector2i(2,0)
        var penultimate := warm._warm_tiles.get(reuse_key) as Node3D
        check(penultimate!=null,"Warm witness is not in the second strip")
        for i in 10:
            warm.advance_tiles(camera+Vector2(12.,0.),.016)
        var required := warm._warm_tiles.get(reuse_key) as Node3D
        check(required==penultimate and required!=null,"Oldest useful strip is retained before reversal")
        for i in 10:
            warm.advance_tiles(camera-Vector2(12.,0.),.016)
        check(warm.grid.get(reuse_key)==required,"Eviction displaced an inactive tile needed by incoming window")
        # Ensure a parked witness exists after promoting an entire strip.
        for i in 10:
            warm.advance_tiles(camera,.016)
        if warm._warm_tiles.is_empty():
            check(false,"Need a parked disturbance witness")
            field.free()
            continue
        var old := warm._warm_tiles.keys()[0] as Vector2i
        var instance := warm._warm_tiles[old] as Node3D
        var before := instance.get_instance_id()
        var p := Vector2(old)*12.+Vector2.ONE*6.
        for c in [stock,warm]:
            c.disturb(p,3.)
            for i in 12:
                c.advance_tiles(p,.016)
        check(warm.grid[old].get_instance_id()!=before and fingerprint(warm)==fingerprint(stock),"Hidden disturbed tile must rebuild against scars")
        stock.free()
        warm.free()
        var result := []
        for trial in 6:
            var c := cover_for(field,trial%2==1,false)
            var step_times := PackedInt64Array()
            var elapsed_tot := 0
            for i in points.size():
                var start := Time.get_ticks_usec()
                c.advance_tiles(points[i],.016)
                var cost := Time.get_ticks_usec()-start
                step_times.append(cost)
                elapsed_tot+=cost
                await process_frame
            step_times.sort()
            result.append([trial%2,c.builds,elapsed_tot,step_times[ceili(points.size()*.95)-1]])
            c.free()
        print("CANOPY ",row," base=",base," [warm, builds, total_us, p95_us] ",result)
        field.free()
        await process_frame
    print("CANOPY errors=",errors)
    quit(int(errors!=0))
