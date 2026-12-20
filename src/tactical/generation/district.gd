extends RefCounted
## Shared local metre plan. X east, Z south. Paint is sampled by routing and terrain.
var extent: float
var settlement_style := ""
var settlement_centers: Array = []
var settlement_greens: Array = []
var frontages: Array[Dictionary] = []
var raster: Image
var render_water: Image
var scale: float
var roads: Array[Dictionary] = []
var bins := {}
var sites := []
var origin := {}
var forest: Array[PackedVector2Array] = []
var rejected := 0
var accepted := []
const CROP_MARKS := [.30,.35,.41]
const REGIONAL_GRASS := .55
var seed_value: int
var battle_crop := -1
var generation_version := 2
var layout_style := "legacy"
var water_lines := []
var building_limit := 0
var region: Region
var metadata: BattlefieldMetadata
const Region = preload("res://src/tactical/generation/regional_relief.gd")
var field_angle := 0.
var parcel_pitch := Vector2.ZERO
var belts: Array[Vector2] = []
var gardens: Array[Vector2] = []
var hubs: Array[Vector2] = []
var woods := FastNoiseLite.new()
var pads := {}


func pixel(p: Vector2) -> Vector2i:
    return Vector2i(((p+Vector2.ONE*extent)*scale).clamp(Vector2.ZERO,Vector2.ONE*(raster.get_width()-1)))

func sample(p: Vector3) -> Color:
    return raster.get_pixelv(pixel(Vector2(p.x,p.z)))

func init(size: float, key: String, seed_id: int, urban: bool, version := 2) -> void:
    extent = size
    seed_value = seed_id
    generation_version = version
    if generation_version>=5 and region:
        # Fix one species to the battle seed/profile, not to the renderer,
        # camera, crop month, private assets or the order parcels are built.
        var shift: int = {"mixed":2,"bavaria":1,"ukraine":0,"forest":2,"urban":1}.get(region.name,2)
        battle_crop = posmod(seed_id+shift,3)
    var res := clampi(int(size*3),512,4096)
    scale = res/(2.0*extent)
    raster = Image.create(res,res,false,Image.FORMAT_RGBA8)
    raster.fill(Color(0,0,0,0))
    building_limit = (150 if urban else 88) if extent<500 else (240 if extent<2000 else 340)
    if region:
        fields()
        if extent>=500 and not urban:
            building_limit = roundi((148 if region.name=="ukraine" else 178)*clampf(metadata.settlement_density,.65,1.3))
    var path := "res://assets/local_detail/geography/"+key+".json"
    if key in ["bavaria","ukraine"] and OS.get_environment("FIELD_PORTABLE")!="1" and FileAccess.file_exists(path):
        var data = JSON.parse_string(FileAccess.get_file_as_string(path))
        if data is Dictionary and data.has("roads") and data.region==key:
            layout_style = "geographic"
            origin = {"region":key,"epsg":data.epsg,"lonlat":data.lonlat,"bbox":data.bbox}
            for item in data.land:
                var poly := PackedVector2Array()
                for a in item[1]:
                    poly.append(Vector2(a[0],a[1]))
                var code := float({"forest":.85,"wood":.85,"farmland":.35,"meadow":.55,"grass":.55,"residential":.12,"industrial":.2,"water":1.0}.get(item[0],0))
                if item[0]=="farmland" and not poly.is_empty():
                    var index := posmod(hash([seed_value,Vector2i(poly[0].round()),poly.size()]),3)
                    code = CROP_MARKS[battle_crop if battle_crop>=0 else index]
                elif battle_crop>=0 and item[0]=="residential":
                    code = REGIONAL_GRASS
                fill_polygon(poly,code)
                if code==.85:
                    forest.append(poly)
            for river in data.water:
                path_segments(river[1],5.0 if river[0]=="river" else 2.0,"water")
            for row in data.roads:
                path_segments(row[2],row[1],row[0])
            for item in data.sites:
                var corners = item[1]
                var a := Vector2(corners[0][0],corners[0][1])
                var b := Vector2(corners[1][0],corners[1][1])
                var c := Vector2(corners[2][0],corners[2][1])
                var size_x := clampf(a.distance_to(b),5.5,14)
                var size_z := clampf(b.distance_to(c),5.5,14)
                sites.append([(a+c)*.5,-(b-a).angle(),size_x,size_z,item[0] in ["industrial","warehouse","barn"]])
            return
    if region:
        if generation_version>=3:
            preload("res://src/tactical/generation/district_layout_v3.gd").build(self,urban)
        else:
            network(urban)
    else:
        procedural(urban)

func fill_polygon(poly: PackedVector2Array, value: float) -> void:
    if poly.size()<3:
        return
    if value>.96:
        ensure_render_water()
    var bounds := Rect2(poly[0],Vector2.ZERO)
    for v in poly:
        bounds = bounds.expand(v)
    for y in range(pixel(bounds.position).y,pixel(bounds.end).y+1):
        var z := (y+.5)/scale-extent
        var cuts := []
        var a := poly[-1]
        for b in poly:
            if (a.y<=z and b.y>z) or (b.y<=z and a.y>z):
                cuts.append(pixel(a.lerp(b,(z-a.y)/(b.y-a.y))).x)
            a = b
        cuts.sort()
        for i in range(1,cuts.size(),2):
            var span := Rect2i(cuts[i-1],y,cuts[i]-cuts[i-1]+1,1)
            raster.fill_rect(span,Color(0,0,0,value))
            if value>.96:
                render_water.fill_rect(span,Color.RED)

# The base polygons also fill unmapped space in the optional local extracts.
# Alpha .30/.35/.41 marks rotations of arable crops, .55 pasture, .85 wood.
func fields() -> void:
    var rand := RandomNumberGenerator.new()
    rand.seed = seed_value+587
    woods.seed = seed_value+1517
    woods.frequency = .0075 if extent>=500 else .018
    woods.fractal_octaves = 3
    var steppe := region.name=="ukraine"
    var width := clampf(extent*.22,48.,155.)
    var pitch := Vector2(width,width*1.24)
    if steppe:
        pitch *= Vector2(2.4,1.43)
    if generation_version>=4:
        # Small maps still need more than one field. Extend the large maps
        # further while keeping the already-wide steppe fields in proportion.
        var expansion := lerpf(1.16,1.40,smoothstep(112.,500.,extent))
        pitch *= minf(1.24,expansion) if steppe else expansion
    parcel_pitch = pitch
    field_angle = rand.randf_range(-.36,.36)
    var skew := .043 if steppe else .19
    var warp: FastNoiseLite
    if generation_version>=3:
        field_angle *= 1.72
        warp = FastNoiseLite.new()
        warp.seed = seed_value+43513
        warp.frequency = 1./maxf(28.,pitch.x*2.3)
        warp.fractal_octaves = 2
    var limit := Vector2i((Vector2.ONE*extent*1.44/pitch).ceil())+Vector2i.ONE
    var previous: Array[Vector2] = []
    for z in range(-limit.y,limit.y+1):
        var line: Array[Vector2] = []
        for x in range(-limit.x,limit.x+1):
            var drift := Vector2(rand.randf_range(-skew,skew),rand.randf_range(-skew,skew))
            var p := ((Vector2(x,z)+drift)*pitch).rotated(field_angle)
            if warp:
                # Adjacent parcels use the same corner. Bend field edges slowly
                # across the district without creating gaps or overriding roads.
                p += Vector2(warp.get_noise_2dv(p+Vector2(270.,0.)),warp.get_noise_2dv(p+Vector2(0.,170.))) * pitch * (.24 if steppe else .41)
            line.append(p)
            if previous.is_empty() or line.size()<2:
                continue
            var a := previous[line.size()-2]
            var b := previous[line.size()-1]
            var center := (a+p)*.5
            var growth := woods.get_noise_2dv(center)
            var forest_threshold := .48-metadata.forest_cover*.47
            if region.name=="forest":
                forest_threshold -= .3
            elif steppe or region.name in ["desert","urban"]:
                forest_threshold += .32
            var crop := rand.randf()
            var use: float = CROP_MARKS[battle_crop] if battle_crop>=0 else (
                .30 if crop<.29 else (.41 if crop<.53 else .35))
            if growth>forest_threshold:
                use = .85
            elif region.name=="desert" or (not steppe and crop>.69):
                use = .55
            var parcel := PackedVector2Array([a,b,p,line[-2]])
            if generation_version>=4 and is_arable(use):
                # A narrow uncultivated headland prevents adjoining fields
                # of the same crop from reading as one uninterrupted texture.
                fill_polygon(parcel,.55)
                var middle := (a+b+p+line[-2])*.25
                var skirt := clampf(1.75/scale,1.4,3.0)
                for i in parcel.size():
                    parcel[i] = parcel[i].move_toward(middle,skirt)
            fill_polygon(parcel,use)
            if region.name in ["desert","urban"] or rand.randf()>(.83 if steppe else .36):
                continue
            var n := ceili(a.distance_to(b)/(4.6 if steppe else 7.5))
            for j in range(1,n):
                if rand.randf()<.13:
                    continue
                var pos := a.lerp(b,float(j)/n)+Vector2(rand.randf_range(-1.,1.),rand.randf_range(-1.,1.))
                if absf(pos.x)>extent:
                    continue
                if absf(pos.y)<extent and belts.size()<2200:
                    belts.append(pos)
        previous = line

func hub(at: Vector2, radius: float, rand: RandomNumberGenerator) -> Vector2:
    var best := at
    var score := INF
    for i in 9:
        var p := at+Vector2.from_angle(rand.randf()*TAU)*radius*rand.randf()
        var h := region.natural(p)
        var slope := absf(region.natural(p+Vector2(12,0))-h)+absf(region.natural(p+Vector2(0,12))-h)
        var cost := slope+maxf(0.,woods.get_noise_2dv(p))*.52+.17*p.distance_to(at)/radius
        if cost<score:
            best = p
            score = cost
    hubs.append(best)
    return best

# Every link terminates at a shared graph node. Keep bend offsets small on
# long farming lanes and favor low grades on the winding village approaches.
func link(a: Vector2, b: Vector2, width: float, kind: String, rand: RandomNumberGenerator) -> void:
    var axis := a.direction_to(b)
    var span := a.distance_to(b)
    var bends := clampi(ceili(span/94.),1,16)
    var amplitude := minf(span*.082,46.)*(.17 if region.name=="ukraine" else 1.)
    var bend := rand.randf_range(-amplitude,amplitude)
    var before := a
    for j in range(1,bends+1):
        var t := float(j)/bends
        var point := b
        if j<bends:
            var mid := a.lerp(b,t)+axis.orthogonal()*sin(PI*t)*bend
            var target := lerpf(region.natural(a),region.natural(b),t)
            var best := INF
            for k in [-1,0,1]:
                var trial: Vector2 = mid+axis.orthogonal()*amplitude*.16*k
                var cost := absf(region.natural(trial)-target)+.22*absi(k)
                if cost<best:
                    point = trial
                    best = cost
        segment(before,point,width,kind)
        before = point

func network(urban: bool) -> void:
    var rand := RandomNumberGenerator.new()
    rand.seed = seed_value+823
    var center := hub(Vector2.ZERO,extent*.12,rand)
    var steppe := region.name=="ukraine"
    var spacing := .54 if not urban else .41
    var skew := rand.randf_range(-.09,.09) if steppe else rand.randf_range(-.32,.32)
    var side_nodes: Array[Vector2] = []
    for side in [-1,1]:
        var arm: Vector2 = Vector2(spacing,skew)*extent*side
        var node := hub(center+arm,extent*(.044 if steppe else .105),rand)
        side_nodes.append(node)
        link(center,node,7.6,"primary",rand)
        link(node,Vector2((extent-1.)*side,node.y+arm.y*.44),6.7,"secondary",rand)
    for side in [-1,1]:
        var junction := hub(Vector2(center.x*.55,side*extent*.51),extent*.085,rand)
        link(center,junction,7.,"primary",rand)
        link(junction,Vector2(0,side*(extent-1.)),6.2,"secondary",rand)
        for flank in 2:
            var node := side_nodes[flank]
            if not urban and (side>0)==(flank==1) and (steppe or rand.randf()>.31*metadata.road_density):
                continue
            var farm := hub(Vector2(node.x,junction.y),extent*(.04 if steppe else .14),rand)
            link(node,farm,5.2,"residential",rand)
            link(farm,junction,5.4 if urban else 4.2,"residential" if urban else "service",rand)
    var parcels := []
    for road in roads:
        var axis: Vector2 = road.a.direction_to(road.b)
        var length: float = road.a.distance_to(road.b)
        var frontage := (18. if urban else (30. if steppe else 22.))/clampf(metadata.settlement_density,.75,1.25)
        var count := maxi(1,floori(length/frontage))
        for i in count:
            var point: Vector2 = road.a.lerp(road.b,(i+.5)/count)
            var distance := INF
            for node in hubs:
                distance = minf(distance,node.distance_to(point))
            var reach := (172. if steppe else 106.)*metadata.settlement_density
            if extent>=500 and not urban and distance>reach and rand.randf()>.05:
                continue
            for side in [-1,1]:
                var workshop: bool = road.kind=="service" or (urban and rand.randf()<.31)
                var large: bool = workshop or (distance>reach*.6 and rand.randf()<.42)
                var depth := rand.randf_range(8.,11.) if large else rand.randf_range(6.,8.8)
                var width := rand.randf_range(10.,13.) if large else rand.randf_range(6.4,9.)
                var offset := rand.randf_range(10.,13.)+(3.8 if large or steppe else 0.)
                var lot: Vector2 = point+axis.orthogonal()*side*(road.w*.5+offset)
                var facing := -axis.angle()+(PI if side<0 else 0.)
                var kind := "brick" if rand.randf()<(.66 if steppe else .29) else "farm"
                if urban:
                    kind = "works" if workshop else "apartments"
                elif large:
                    kind = "works" if workshop and "industrial" in metadata.strategic_tags and rand.randf()<.38 else "barn"
                elif rand.randf()<.13:
                    kind = "barn"
                parcels.append([lot,facing,width,depth,workshop,kind,distance+rand.randf()*21.])
    parcels.sort_custom(func(a,b):return a[6]<b[6])
    sites = parcels

static func is_arable(use: float) -> bool:
    return use>.27 and use<.45

func field_buffer_width() -> float:
    return lerpf(8.,12.,smoothstep(95.,430.,extent))

func set_back_crops() -> void:
    if generation_version<4 or not region:
        return
    for lot in accepted:
        var center: Vector2 = lot[0]
        var radius: float = lot[1]+field_buffer_width()+.75/scale
        var low := pixel(center-Vector2.ONE*radius)
        var high := pixel(center+Vector2.ONE*radius)
        var rr := radius*radius
        for y in range(low.y,high.y+1):
            var dy := (float(y)+.5)/scale-extent-center.y
            var half_span := sqrt(maxf(0.,rr-dy*dy))
            var first := maxi(low.x,ceili((center.x-half_span+extent)*scale-.5))
            var last := mini(high.x,floori((center.x+half_span+extent)*scale-.5))
            for x in range(first,last+1):
                var mark := raster.get_pixel(x,y)
                if is_arable(mark.a):
                    # Road channels, water, lawns, and access strips stay put.
                    # Pasture has the same movement cost as cultivated soil.
                    mark.a = .55
                    raster.set_pixel(x,y,mark)

func yard(center: Vector2, heading: float, width: float, depth: float) -> void:
    # Preserve road/marking channels, access paths and water. Small orchards
    # sit to one side of the parcel, clear of both entrance axes.
    var front := Vector2(sin(heading),cos(heading))
    var side := front.orthogonal()
    var half := Vector2(width*.5+5.5,depth*.5+6.5)
    var rounding := 0.
    if generation_version>=3 and origin.is_empty():
        # Give each generated yard different shoulders; retain straight survey lots.
        var variant := float(posmod(hash(center),113))/112.
        half *= Vector2(.88+variant*.22,1.09-variant*.16)
        rounding = 2.0+variant*2.8
    var bound := Vector2.ONE*half.length()
    var low := pixel(center-bound)
    var high := pixel(center+bound)
    for y in range(low.y,high.y+1):
        for x in range(low.x,high.x+1):
            var v := (Vector2(x,y)+Vector2.ONE*.5)/scale-Vector2.ONE*extent-center
            var local := Vector2(absf(v.dot(side)),absf(v.dot(front)))
            if local.x>half.x or local.y>half.y:
                continue
            if rounding>0. and (local-half+Vector2.ONE*rounding).max(Vector2.ZERO).length_squared()>rounding*rounding:
                continue
            var c := raster.get_pixel(x,y)
            if c.r==0. and c.a<.96 and absf(c.a-.67)>.03:
                c.a = REGIONAL_GRASS if battle_crop>=0 else .15
                raster.set_pixel(x,y,c)
    if region.name not in ["desert","urban"] and absi(hash(center))%4!=0:
        var corner := center+side*half.x*(1 if hash(center)%2 else -1)
        gardens.append(corner-front*(half.y-2.))
        if region.name!="ukraine":
            gardens.append(corner-front*(half.y-7.))

func pad(center: Vector2, radius: float, height: float) -> void:
    var margin := Vector2.ONE*(radius+4.)
    var lo := Vector2i(((center-margin)/32.).floor())
    var hi := Vector2i(((center+margin)/32.).floor())
    for x in range(lo.x,hi.x+1):
        for z in range(lo.y,hi.y+1):
            var key := Vector2i(x,z)
            if not pads.has(key):
                pads[key] = []
            pads[key].append([center,radius,height])

func foundation(p: Vector2, h: float) -> float:
    for row in pads.get(Vector2i((p/32.).floor()),[]):
        var d: float = p.distance_to(row[0])-row[1]
        if d<4.:
            return lerpf(row[2],h,smoothstep(-.5,4.,d))
    return h

func procedural(urban: bool) -> void:
    var rand := RandomNumberGenerator.new()
    rand.seed = seed_value+823
    var spacing := clampf(extent*.32,28,260)
    var cols := clampi(int(extent*.85/spacing),1,8)
    var grid := {}
    var skew := rand.randf_range(-.135,.135)
    for z in range(-cols-1,cols+2):
        for x in range(-cols-1,cols+2):
            var at := Vector2(x,z)*spacing
            at += Vector2(sin(z*1.43)*spacing*.19,cos(x*.92)*spacing*.2)
            at = at.rotated(skew).clamp(Vector2.ONE*(-extent+1),Vector2.ONE*(extent-1))
            grid[Vector2i(x,z)] = at
    for z in range(-cols,cols+1):
        for x in range(-cols,cols+1):
            var k := Vector2i(x,z)
            if extent>=500:
                fill_polygon(PackedVector2Array([grid[k],grid[k+Vector2i.RIGHT],grid[k+Vector2i.ONE],grid[k+Vector2i.DOWN]]),[.35,.55,.85,.12][rand.randi_range(0,3)])
    for z in range(-cols-1,cols+2):
        for x in range(-cols-1,cols+2):
            var k := Vector2i(x,z)
            var at: Vector2 = grid[k]
            for step in [Vector2i.RIGHT,Vector2i.DOWN]:
                var lane := z if step.x else x
                if abs(lane)>cols or not grid.has(k+step):
                    continue
                if abs(lane)>1 and not urban and lane%2!=0:
                    continue
                var width := 8.0 if lane==0 else (5.4 if abs(lane)==1 or urban else 3.7)
                var end: Vector2 = grid[k+step]
                if at.distance_to(end)<4:
                    continue
                segment(at,end,width,"primary" if lane==0 else "residential")
    var ordered := roads.duplicate()
    ordered.sort_custom(func(a,b):return a.a.length_squared()<b.a.length_squared())
    for road in ordered:
        var axis: Vector2 = road.a.direction_to(road.b)
        var count := maxi(1,int(road.a.distance_to(road.b)/(19 if urban else 24)))
        for i in count:
            for side in [-1,1]:
                if extent>=500 and not urban and absf(sin(road.a.x*.012+road.a.y*.024))>.65:
                    continue
                var p: Vector2 = road.a.lerp(road.b,(i+.5)/count)
                p += axis.orthogonal()*side*(road.w*.5+rand.randf_range(10,13))
                sites.append([p,-axis.angle()+(PI if side<0 else 0),rand.randf_range(6,9),rand.randf_range(6,9),false])

func path_segments(path: Array, width: float, kind: String) -> void:
    for i in range(1,path.size()):
        var a := Vector2(path[i-1][0],path[i-1][1])
        var b := Vector2(path[i][0],path[i][1])
        if a.distance_to(b)>.1:
            segment(a,b,width,kind)

func segment(a: Vector2,b: Vector2,width: float,kind: String) -> void:
    var water := kind=="water"
    var length := a.distance_to(b)
    var axis := (b-a)/length
    var record := {"a":a,"b":b,"w":width,"kind":kind}
    if water:
        ensure_render_water()
        water_lines.append(record)
    else:
        roads.append(record)
    var pad := Vector2.ONE*(width*.5+18)
    var lo := Vector2i(((a.min(b)-pad)/64).floor())
    var hi := Vector2i(((a.max(b)+pad)/64).floor())
    for z in range(lo.y,hi.y+1):
        for x in range(lo.x,hi.x+1):
            var key := Vector2i(x,z)
            if not bins.has(key):
                bins[key] = []
            bins[key].append(record)
    var chunks := ceili(length/18)
    var offset := Vector2.ONE*(width*.5+1.8)
    for j in chunks:
        var p := a.lerp(b,float(j)/chunks)
        var q := a.lerp(b,float(j+1)/chunks)
        var first := pixel(p.min(q)-offset)
        var last := pixel(p.max(q)+offset)
        for y in range(first.y,last.y+1):
            for x in range(first.x,last.x+1):
                var rel := (Vector2(x,y)+Vector2.ONE*.5)/scale-Vector2.ONE*extent-a
                var along := rel.dot(axis)
                var dist := rel.distance_to(axis*clampf(along,0,length))
                var edge := width*.5-dist
                if edge< -1.4:
                    continue
                var base := raster.get_pixel(x,y)
                if water:
                    # Signed-distance band for visuals only; the navigation raster is unchanged.
                    var weight := clampf((edge+1.35)*.37,0.,1.)
                    if weight>render_water.get_pixel(x,y).r:
                        render_water.set_pixel(x,y,Color(weight,0,0))
                    if edge>=0:
                        base.a = 1
                elif edge+1.4>base.r*6:
                    base.r = (edge+1.4)/6
                    base.g = .26 if kind in ["track","service"] else .9
                    base.b = maxf(0,1.0-dist*scale) if width>=7 and fposmod(along,9)<4 and along>3 and along<length-3 else 0
                raster.set_pixel(x,y,base)

func clear(p: Vector2, radius: float) -> bool:
    if maxf(absf(p.x),absf(p.y))+radius>=extent or deployment(p,radius):
        return false
    if raster.get_pixelv(pixel(p)).a>.96:
        return false
    if region and radius>4. and not origin.is_empty():
        for i in 8:
            if raster.get_pixelv(pixel(p+Vector2.from_angle(i*PI*.25)*radius)).a>.96:
                return false
    for road in bins.get(Vector2i((p/64).floor()),[]):
        if Geometry2D.get_closest_point_to_segment(p,road.a,road.b).distance_squared_to(p)<pow(road.w*.5+radius+1.6,2):
            return false
    return true

func deployment(p: Vector2, radius: float) -> bool:
    return absf(p.x)<50+radius and absf(p.y)>extent-53-radius

func access(center: Vector2, heading: float, depth: float) -> void:
    var normal := Vector2(sin(heading),cos(heading))
    var target := Vector2.ZERO
    var best := 36.0
    for road in bins.get(Vector2i((center/64).floor()),[]):
        if road.kind=="water":
            continue
        var point := Geometry2D.get_closest_point_to_segment(center,road.a,road.b)
        var distance := center.distance_to(point)
        if distance<best and absf(normal.dot(center.direction_to(point)))>.48:
            target = point
            best = distance
    if best>=36:
        return
    var start := center+normal*signf(normal.dot(target-center))*depth*.5
    var steps := ceili(best*scale*1.6)
    var radius := maxi(1,roundi(scale*.95))
    for i in steps:
        var at := pixel(start.lerp(target,float(i)/steps))
        for y in range(-radius,radius+1):
            for x in range(-radius,radius+1):
                var key := at+Vector2i(x,y)
                if key.x<0 or key.y<0 or key.x>=raster.get_width() or key.y>=raster.get_height():
                    continue
                var c := raster.get_pixelv(key)
                if c.r==0 and c.a<.96:
                    c.a = .67
                    # B is otherwise road paint; off-road B tags only
                    # the existing access pixels for a visual edge fade.
                    c.b = 1.
                    raster.set_pixelv(key,c)

func ensure_render_water() -> void:
    if not render_water:
        render_water = Image.create(raster.get_width(),raster.get_height(),false,Image.FORMAT_R8)
        render_water.fill(Color.BLACK)

func water_texture() -> Texture2D:
    if not render_water:
        return null
    render_water.generate_mipmaps()
    return ImageTexture.create_from_image(render_water)

func texture() -> Texture2D:
    var copy := raster.duplicate() as Image
    copy.generate_mipmaps()
    return ImageTexture.create_from_image(copy)
