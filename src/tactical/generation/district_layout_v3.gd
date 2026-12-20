extends RefCounted
## New seeded procedural districts. Geographic extracts and older saves bypass this planner.
const STYLES := ["valley hamlets","forked village","offset loop","town grid"]

static func build(d, urban: bool) -> void:
    var shape := RandomNumberGenerator.new()
    shape.seed = d.seed_value+19237
    var roads_rng := RandomNumberGenerator.new()
    roads_rng.seed = d.seed_value+9731
    var kind := 3 if urban else posmod(d.seed_value,3)
    d.layout_style = STYLES[kind]
    var steppe: bool = d.region.name=="ukraine"
    var heading := shape.randf_range(-.42,.42) if not steppe else shape.randf_range(-.31,.31)
    var axis := Vector2(0,1).rotated(heading)
    var flank := axis.orthogonal()
    var hand := -1. if shape.randi_range(0,1)==0 else 1.
    var extent: float = d.extent
    var center: Vector2 = d.hub((axis*shape.randf_range(-.13,.13)+flank*shape.randf_range(-.20,.20))*extent,
        extent*.085,shape)
    var up: Vector2 = d.hub(center-axis*extent*.39+flank*extent*.12*hand,extent*.06,shape)
    var down: Vector2 = d.hub(center+axis*extent*.39-flank*extent*.13*hand,extent*.06,shape)
    var side_a: Vector2 = d.hub(center+flank*extent*.46*hand-axis*extent*.22,extent*.075,shape)
    var side_b: Vector2 = d.hub(center-flank*extent*.36*hand+axis*extent*.25,extent*.075,shape)
    # Shared junction coordinates remain exact regardless of segment curvature.
    d.link(Vector2(0,-extent+1.),up,6.6,"primary",roads_rng)
    d.link(up,center,7.4,"primary",roads_rng)
    d.link(center,down,7.4,"primary",roads_rng)
    d.link(down,Vector2(0.,extent-1.),6.6,"primary",roads_rng)
    var left_end := Vector2((extent-1.)*signf(flank.x)*hand,side_a.y*.66)
    var right_end := Vector2(-left_end.x,side_b.y*.67)
    match kind:
        0:
            # Two small hamlets along different parts of a mostly open spine.
            d.link(up,side_a,5.4,"secondary",roads_rng)
            d.link(down,side_b,5.1,"secondary",roads_rng)
            d.link(side_a,left_end,4.1,"service",roads_rng)
            d.link(side_b,right_end,4.2,"service",roads_rng)
        1:
            # Both branches leave the same village; one grows towards a farm lane.
            d.link(center,side_a,6.1,"secondary",roads_rng)
            d.link(center,side_b,5.6,"secondary",roads_rng)
            d.link(side_a,left_end,5.2,"secondary",roads_rng)
            d.link(side_b,right_end,3.8,"track",roads_rng)
            var outlying: Vector2 = d.hub(side_a+axis*extent*.27+flank*extent*.10*hand,extent*.035,shape)
            d.link(side_a,outlying,3.5,"track",roads_rng)
        _:
            # An asymmetric bypass; towns add a second block rather than copying the loop.
            d.link(up,side_a,5.3,"secondary",roads_rng)
            d.link(side_a,down,5.6,"secondary",roads_rng)
            d.link(center,side_b,5.2,"residential",roads_rng)
            d.link(side_a,left_end,5.1,"secondary",roads_rng)
            d.link(side_b,right_end,5.3 if urban else 4.2,"secondary" if urban else "service",roads_rng)
            if urban:
                var block: Vector2 = d.hub(side_b-axis*extent*.38,extent*.04,shape)
                d.link(side_b,block,4.7,"residential",roads_rng)
                d.link(block,up,4.8,"residential",roads_rng)
                d.link(block,center,4.4,"residential",roads_rng)
    # Short lanes inside settlements give lots an actual core instead of one
    # unbroken roadside row. They branch from existing junctions, not off-grid.
    var lane := clampf(extent*.20,18.,79.)
    var core_lane: Vector2 = d.hub(center+flank*hand*lane+axis*lane*.25,lane*.15,shape)
    d.link(center,core_lane,4.5 if urban else 4.0,"residential",roads_rng)
    if extent>=150.:
        var local_lane: Vector2 = d.hub(side_b+axis*lane*.54-flank*hand*lane*.53,lane*.17,shape)
        d.link(side_b,local_lane,4.3 if urban else 3.8,"residential",roads_rng)
    add_frontage(d,urban,steppe,center)
    if d.generation_version>=7:
        preload("res://src/tactical/generation/district_settlements_v7.gd").build(
            d,urban,[center,side_a,side_b,core_lane],axis,flank)

static func add_frontage(d, urban: bool, steppe: bool, center: Vector2) -> void:
    var rand := RandomNumberGenerator.new()
    rand.seed = d.seed_value+15811
    var density := clampf(d.metadata.settlement_density,.55,1.65)
    var spread := clampf(d.extent*(.22 if urban else .182),44.,132.)*density
    var spacing := (12.5 if urban else (19. if steppe else 14.5))/sqrt(density)
    var parcels := []
    for road in d.roads:
        var a: Vector2 = road.a
        var b: Vector2 = road.b
        var axis := a.direction_to(b)
        var length := a.distance_to(b)
        var count := maxi(1,floori(length/spacing))
        var end_margin := minf(.22,6./maxf(length,1.))
        for i in count:
            var fraction := (i+rand.randf_range(.24,.76))/count
            var point := a.lerp(b,lerpf(end_margin,1.-end_margin,fraction))
            var closest := INF
            for at in d.hubs:
                closest = minf(closest,point.distance_to(at))
            var distance := minf(closest*1.17,point.distance_to(center)*.82)
            var village := 1.-smoothstep(spread*.36,spread*1.32,distance)
            for side in [-1,1]:
                var chance := lerpf(.11,.98,village)
                if urban:
                    chance = lerpf(.34,1.,village)
                elif road.kind in ["track","service"]:
                    chance *= .72
                if rand.randf()>chance:
                    continue
                var large := rand.randf()<(.32 if urban else lerpf(.69,.17,village))
                var width := rand.randf_range(9.,12.9) if large else rand.randf_range(6.1,8.8)
                var depth := rand.randf_range(7.5,10.5) if large else rand.randf_range(5.7,8.4)
                var front_yard := rand.randf_range(6.0,10.1)+(3.4 if large or steppe else 0.)
                var lot: Vector2 = point+axis.orthogonal()*side*(road.w*.5+depth*.5+front_yard)
                if not d.clear(lot,Vector2(width,depth).length()*.5+1.):
                    continue
                var face := -axis.angle()+(PI if side<0 else 0.)
                var use := "brick" if rand.randf()<(.64 if steppe else .33) else "farm"
                if urban:
                    use = "works" if large else "apartments"
                elif large or rand.randf()<.12:
                    use = "barn"
                parcels.append([lot,face,width,depth,large,use,distance+rand.randf()*22.])
    parcels.sort_custom(func(a,b):return a[6]<b[6])
    d.sites = parcels
