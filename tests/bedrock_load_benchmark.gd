extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
func _initialize() -> void:
    run.call_deferred()
func run() -> void:
    for row in [[81210,"temperate","local"],[81213,"forest","local"],[81215,"desert","sector"],[81212,"snow","local"]]:
        var field = FIELD.instantiate()
        field.map_seed=row[0]
        field.map_biome=row[1]
        field.map_size=row[2]
        var start := Time.get_ticks_usec()
        root.add_child(field)
        var elapsed := Time.get_ticks_usec()-start
        var g = field.battlefield_generator
        var d = g.district
        var record := HashingContext.new()
        record.start(HashingContext.HASH_SHA256)
        record.update(var_to_bytes([g.terrain_services.surface_vertices,d.raster.get_data(),d.roads,d.water_lines,d.battle_crop]))
        var relief = g.terrain_services.relief
        var total_faces := 0
        for k in relief.parts:
            var pair: Array = relief.parts[k]
            record.update(var_to_bytes([k,pair[0].mesh.surface_get_arrays(0),pair[1].shape.get_faces(),pair[0].cast_shadow]))
            total_faces += pair[1].shape.get_faces().size()/3
        print("BEDROCK ",row," ",elapsed," ",g.report.elapsed_ms," ",relief.startup_mesh_usec," ",total_faces," ",record.finish().hex_encode())
        field.free()
        await process_frame
    quit()
