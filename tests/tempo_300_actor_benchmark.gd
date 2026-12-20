extends SceneTree
const FIELD := preload("res://scenes/tactical/rts_demo.tscn")
const INFANTRY := {"kind":"infantry","item":"rifle_squad","amount":4}
const VEHICLE := {"kind":"vehicle","item":"main_battle_tank","amount":1}
const TICKS := 180

func _initialize() -> void:
    run.call_deferred()

func actor_rows(field) -> Array:
    var rows := []
    for u in field.units:
        rows.append([u.tactical_id,u.position,u.velocity,u.hp,u.path_index,u.move_goal,u.task])
    return rows

func run() -> void:
    var team := []
    for i in 150:
        team.append((VEHICLE if i<25 else INFANTRY).duplicate())
    for seed_id in [81213,81214]:
        var f = FIELD.instantiate()
        f.map_seed=seed_id
        f.map_size="sector"
        f.campaign={"snapshot":{},"participants":["a","b"],"waves":{},"map_size":"sector",
            "blue_count":150,"counters":team+team.duplicate(true)}
        f.field_control=true
        root.add_child(f)
        f.neighborhood.use_sparse_lookup = not "--tempo-stock" in OS.get_cmdline_user_args()
        f.set_process(false)
        f.set_physics_process(false)
        f.battlefield_generator.landscape.set_weather_active(false)
        if f.units.size()!=300:
            printerr("TEMPO incorrect roster")
            f.free()
            quit(1)
            return
        var lead: TacticalUnit = f.units.filter(func(u): return u.kind=="infantry" and u.team==0)[0]
        f.hud.select_group([lead])
        f.direct.focused=true
        for mode in ["rts","direct"]:
            if mode=="direct":
                f.orders.command(KEY_V)
                if f.orders.actor!=lead:
                    printerr("TEMPO failed first-person handoff")
                    f.free()
                    quit(1)
                    return
                var key := InputEventKey.new()
                key.keycode=KEY_W
                key.pressed=true
                f.direct.handle(key)
            var samples := PackedInt64Array()
            var intel_start: int = f.intel.elapsed_us
            for tick in TICKS:
                await physics_frame
                var start := Time.get_ticks_usec()
                f._step_field(1./60.)
                samples.append(Time.get_ticks_usec()-start)
            samples.sort()
            var hash_ctx := HashingContext.new()
            hash_ctx.start(HashingContext.HASH_SHA256)
            hash_ctx.update(var_to_bytes([actor_rows(f),f.intel.snapshot(),f.field_step,f.navigation.native_path_queries]))
            print("TEMPO ",seed_id," ",mode," ",samples[TICKS/2]," ",samples[ceili(TICKS*.95)-1]," ",
                f.intel.elapsed_us-intel_start," ",hash_ctx.finish().hex_encode())
        f.free()
        await process_frame
    quit(0)
