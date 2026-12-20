extends SceneTree
func _initialize() -> void:
    run.call_deferred()

func run() -> void:
    var f=load("res://scenes/tactical/rts_demo.tscn").instantiate()
    f.map_size="small"
    f.strategic_region_metadata=""
    root.add_child(f)
    f.set_process(false)
    f.set_physics_process(false)
    await physics_frame
    var count: int=f.units.size()
    f.unit_limit=count
    var initial: float=f.objectives.command_points[0]
    var passed := true
    var cancel_btn := f.hud.menu.get_node_or_null("CancelPendingReinforcement") as Button
    if not f.active_admission_enabled():
        passed = cancel_btn==null and not f.cancel_pending_reinforcement() and not f.purchase("Infantry","Soldier") and f.objectives.command_points[0]==initial and f.dispatch.is_empty()
    else:
        passed = cancel_btn!=null and not cancel_btn.visible and f.purchase("Infantry","Soldier")
        if cancel_btn:
            f.hud.refresh(.1)
            passed = passed and cancel_btn.visible
            cancel_btn.pressed.emit()
            f.hud.refresh(.1)
            passed = passed and not cancel_btn.visible
        passed = passed and f.dispatch.is_empty() and f.objectives.command_points[0]==initial             and f.eta==0. and not f.cancel_pending_reinforcement()
        var unit: TacticalUnit=f.units[-1]
        unit.medical.state="down"
        unit.carrier=1
        passed = passed and f.active_roster_size()==count and not f.can_admit(1)
        unit.medical.state="stable"
        passed = passed and f.active_roster_size()==count
        unit.medical.state="healthy"
        unit.carrier=0
        var id:=unit.tactical_id
        passed = passed and f.purchase("Infantry","Soldier") and not f.purchase("Infantry","Soldier")
        f._deliver(10.)
        passed = passed and f.pending_arrival_reason=="Waiting for space" and not f.dispatch.is_empty() and f.units.size()==count and f.objectives.command_points[0]==initial
        unit.alive=false
        unit.collision_layer=0
        passed = passed and f.can_admit(1) and f.active_roster_size()==count-1
        var original_half: float=f.battlefield_half
        f.battlefield_half=0.
        f._deliver(2.)
        passed = passed and not f.dispatch.is_empty() and f.units.size()==count and f.objectives.command_points[0]==initial
        f.battlefield_half=original_half
        f.objectives.command_points[0]=0.
        f._deliver(2.)
        passed = passed and not f.dispatch.is_empty() and f.units.size()==count and f.objectives.command_points[0]==0. and f.pending_arrival_reason=="Waiting for command points"
        f.objectives.command_points[0]=initial
        f._deliver(2.)
        passed = passed and f.dispatch.is_empty() and f.units.size()==count+1 and f.units[-1].tactical_id==count+1 \
            and f.units[count-1]==unit and unit.tactical_id==id and f.active_roster_size()==count \
            and is_equal_approx(f.objectives.command_points[0],initial-15.)
        var after_one: float=f.objectives.command_points[0]
        passed = passed and f.purchase("Infantry","Squad")
        f.units[0].exited=true
        f.units[0].collision_layer=0
        f._deliver(13.)
        passed = passed and f.units.size()==count+1 and not f.dispatch.is_empty() and f.objectives.command_points[0]==after_one
        for n in range(1,6):
            f.units[n].exited=true
            f.units[n].collision_layer=0
        f._deliver(2.)
        passed = passed and f.units.size()==count+7 and f.dispatch.is_empty() \
            and f.active_roster_size()==count and is_equal_approx(f.objectives.command_points[0],after_one-75.)
        for n in range(count+1,count+7):
            passed = passed and f.units[n].tactical_id==n+1
        f.campaign={"audit_mode":true}
        passed = passed and not f.active_admission_enabled() and not f.can_admit(1)
    print("Reinforcement admission ",passed," roster=",f.units.size()," points=",f.objectives.command_points[0])
    f.free()
    quit(0 if passed else 1)
