extends RefCounted
## Diagnostic only. A detached replica; never replaces the generated building.
const ROOM := preload("res://src/tactical/generation/rural_room_layout.gd")
const VERSION := 1
const DOOR := Vector2(1.55,2.48)
const THICKNESS := .24

static func profile(seed: int, accepted_id: String, size: Vector3, door_x: float,
        terrain_span: float, version := VERSION) -> Dictionary:
    if version!=VERSION or accepted_id.is_empty() or not size.is_finite() \
            or not is_finite(door_x) or not is_finite(terrain_span) \
            or terrain_span<0.0 or terrain_span>.16 or absf(door_x)>.05 \
            or size.x<5.5 or size.x>9.0 or size.z<5.5 or size.z>9.0 or size.y<2.75:
        return {}
    var local_seed := int(hash([seed,accepted_id,VERSION]))
    var layout := ROOM.furnish(Vector2(size.x,size.z),local_seed,Vector2.ZERO)
    if layout.is_empty():
        return {}
    return {"version":version,"size":size,"door_x":door_x,"layout":layout}

static func make(data: Dictionary) -> StaticBody3D:
    if data.get("version",0)!=VERSION or not data.get("size") is Vector3 \
            or not data.get("door_x") is float or not data.get("layout") is Dictionary:
        return null
    var size: Vector3 = data.size
    var mid: float = data.door_x
    if profile(0,"validation",size,mid,0.0).is_empty():
        return null
    var layout: Dictionary = data.layout
    if not layout.get("variant") is int or not layout.get("room") is Rect2 \
            or not layout.get("props") is Array or layout.variant<0 or layout.variant>=ROOM.TITLES.size():
        return null
    var body := StaticBody3D.new()
    body.name = "DetachedWalkinFixture"
    var r := size.x*.5
    var f := size.z*.5
    var hy := size.y*.5
    var paint := StandardMaterial3D.new()
    paint.albedo_color = Color("b5a58a")
    paint.roughness = .92
    for side: float in [-1.,1.]:
        box(body,Vector3(side*(r-THICKNESS*.5),hy,0),Vector3(THICKNESS,size.y,size.z),paint)
    box(body,Vector3(0,hy,-f+THICKNESS*.5),Vector3(size.x,size.y,THICKNESS),paint)
    var left_end := mid-DOOR.x*.5
    var right_start := mid+DOOR.x*.5
    box(body,Vector3((-r+left_end)*.5,hy,f-THICKNESS*.5),
        Vector3(r+left_end,size.y,THICKNESS),paint)
    box(body,Vector3((r+right_start)*.5,hy,f-THICKNESS*.5),
        Vector3(r-right_start,size.y,THICKNESS),paint)
    box(body,Vector3(mid,(size.y+DOOR.y)*.5,f-THICKNESS*.5),
        Vector3(DOOR.x,size.y-DOOR.y,THICKNESS),paint)
    box(body,Vector3(0,-.12,0),Vector3(size.x,.24,size.z),paint,"InteriorFloor")
    return body

static func box(body: StaticBody3D, center: Vector3, dimensions: Vector3,
        paint: StandardMaterial3D, label := "") -> void:
    var collider := CollisionShape3D.new()
    if not label.is_empty():
        collider.name = label
    var shape := BoxShape3D.new()
    shape.size = dimensions
    collider.shape = shape
    collider.position = center
    body.add_child(collider)
    var visual := MeshInstance3D.new()
    if not label.is_empty():
        visual.name = label+"Surface"
    var mesh := BoxMesh.new()
    mesh.size = dimensions
    visual.mesh = mesh
    visual.material_override = paint
    visual.position = center
    body.add_child(visual)

const SURVEY_COLUMNS := 11
const SURVEY_ROWS := 9
const YARD_START := .40
const STRIP_END := -.08

## The survey is in building metres. Validate every sample before attaching
## anything; the added threshold row is a separate synthetic approach surface.
static func fit_grade(body: StaticBody3D, data: Dictionary, survey: PackedVector3Array) -> bool:
    if not is_instance_valid(body) or not body.is_inside_tree() \
            or not data.get("size") is Vector3 or survey.size()!=SURVEY_COLUMNS*SURVEY_ROWS:
        return false
    var floor := body.get_node_or_null("InteriorFloor") as CollisionShape3D
    if not floor or not floor.shape is BoxShape3D:
        return false
    var apron := body.get_node_or_null("SurveyApproach")
    if apron:
        return false
    var face_z: float = data.size.z*.5
    var top := 0.0
    for i in survey.size():
        var point := survey[i]
        var col := i%SURVEY_COLUMNS
        var row := floori(float(i)/SURVEY_COLUMNS)
        if not point.is_finite() or absf(point.x-(col-5)*.5)>.001 \
                or absf(point.z-(face_z+YARD_START+float(row)*.25))>.001 or absf(point.y)>.20:
            return false
        if row==0:
            top = maxf(top,point.y+.022)
    for point in survey.slice(0,SURVEY_COLUMNS):
        if (top-point.y)/(YARD_START-STRIP_END)>.32:
            return false
    # Preserve every original yard vertex; add only one modeled threshold row.
    var points := PackedVector3Array()
    for col in SURVEY_COLUMNS:
        points.append(Vector3(survey[col].x,top,face_z+STRIP_END))
    points.append_array(survey)
    var faces := PackedVector3Array()
    for row in SURVEY_ROWS:
        for col in SURVEY_COLUMNS-1:
            var i := row*SURVEY_COLUMNS+col
            var j := i+SURVEY_COLUMNS
            faces.append_array(PackedVector3Array([points[i],points[i+1],points[j],
                points[i+1],points[j+1],points[j]]))
    var shape := ConcavePolygonShape3D.new()
    shape.backface_collision = true
    shape.set_faces(faces)
    var strip := CollisionShape3D.new()
    strip.name = "SurveyApproach"
    strip.shape = shape
    var builder := SurfaceTool.new()
    builder.begin(Mesh.PRIMITIVE_TRIANGLES)
    for point in faces:
        builder.add_vertex(point)
    builder.generate_normals()
    var yard := MeshInstance3D.new()
    yard.name = "SurveyApproachSurface"
    yard.mesh = builder.commit()
    var surface := StandardMaterial3D.new()
    surface.albedo_color = Color("847a65")
    surface.roughness = .98
    surface.cull_mode = BaseMaterial3D.CULL_DISABLED
    yard.material_override = surface
    var floor_art := body.get_node_or_null("InteriorFloorSurface") as MeshInstance3D
    if floor_art:
        floor_art.position.y += top
    floor.position.y += top
    strip.set_meta("survey",survey.duplicate())
    strip.set_meta("threshold_y",top)
    body.add_child(strip)
    body.add_child(yard)
    return true