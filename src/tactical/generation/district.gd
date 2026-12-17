extends RefCounted
## Shared local metre plan. X east, Z south. Paint is sampled by routing and terrain.
var extent: float
var raster: Image
var scale: float
var roads: Array[Dictionary] = []
var bins := {}
var sites := []
var origin := {}
var forest: Array[PackedVector2Array] = []
var rejected := 0
var accepted := []
var seed_value: int
var water_lines := []
var building_limit := 0

func pixel(p: Vector2) -> Vector2i:
    return Vector2i(((p+Vector2.ONE*extent)*scale).clamp(Vector2.ZERO,Vector2.ONE*(raster.get_width()-1)))

func sample(p: Vector3) -> Color:
    return raster.get_pixelv(pixel(Vector2(p.x,p.z)))

func init(size: float, key: String, seed_id: int, urban: bool) -> void:
    extent = size
    seed_value = seed_id
    var res := clampi(int(size*3),512,4096)
    scale = res/(2.0*extent)
    raster = Image.create(res,res,false,Image.FORMAT_RGBA8)
    raster.fill(Color(0,0,0,0))
    building_limit = (150 if urban else 88) if extent<500 else (240 if extent<2000 else 340)
    var path := "res://assets/local_detail/geography/"+key+".json"
    if key in ["bavaria","ukraine"] and OS.get_environment("FIELD_PORTABLE")!="1" and FileAccess.file_exists(path):
        var data = JSON.parse_string(FileAccess.get_file_as_string(path))
        if data is Dictionary and data.has("roads") and data.region==key:
            origin = {"region":key,"epsg":data.epsg,"lonlat":data.lonlat,"bbox":data.bbox}
            for item in data.land:
                var poly := PackedVector2Array()
                for a in item[1]:
                    poly.append(Vector2(a[0],a[1]))
                var code := float({"forest":.85,"wood":.85,"farmland":.35,"meadow":.55,"grass":.55,"residential":.12,"industrial":.2,"water":1.0}.get(item[0],0))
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
    procedural(urban)

func fill_polygon(poly: PackedVector2Array, value: float) -> void:
    if poly.size()<3:
        return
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
            raster.fill_rect(Rect2i(cuts[i-1],y,cuts[i]-cuts[i-1]+1,1),Color(0,0,0,value))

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
                    raster.set_pixelv(key,c)

func texture() -> Texture2D:
    var copy := raster.duplicate() as Image
    copy.generate_mipmaps()
    return ImageTexture.create_from_image(copy)
