extends RefCounted
## Meter-scale art-only room recipes. No collision, navigation or gameplay data.
const Facades := preload("res://src/tactical/generation/rural_facade_catalog.gd")
const TITLES := ["farm kitchen","workroom","cottage dining"]
const AISLE_WIDTH := 1.4
const MIN_FOOTPRINT := 5.5
const WALL_MARGIN := .26

static func furnish(footprint: Vector2, map_seed: int, lot: Vector2) -> Dictionary:
    if minf(footprint.x,footprint.y)<MIN_FOOTPRINT:
        return {}
    var half := footprint*.5-Vector2.ONE*WALL_MARGIN
    var room := Rect2(-half,2.*half)
    var variant := Facades.choose(map_seed,lot,37)%TITLES.size()
    var sign_x := -1. if variant==1 else 1.
    var table_x := -(half.x-.51) if variant==1 else sign_x*half.x*.65
    var table_z: float = [-.42,.26,.10][variant]
    var table_size: Vector2 = [Vector2(.84,.86),Vector2(.75,1.12),Vector2(.88,1.42)][variant]
    var tuck := table_size.y*.5+.222
    var across := -sign_x
    var back_shelf := variant==2
    var shelf_center := Vector2(across*half.x*.64,-half.y+.66) if back_shelf else Vector2(across*(half.x-.31),-half.y*.58)
    var shelf_size := Vector2(1.12,.43) if back_shelf else Vector2(.43,1.12)
    var props := [
        part("table",Vector2(table_x,table_z),table_size),
        part("chair",Vector2(table_x,table_z+tuck),Vector2(.45,.43),true),
        part("chair",Vector2(table_x,table_z-tuck),Vector2(.45,.43),false),

        part("partition",Vector2(across*(half.x+.86)*.5,half.y*.56),Vector2(half.x-1.02,.14))
    ]
    match variant:
        0:
            props.append(part("counter",Vector2(-half.x+.34,-.80),Vector2(.52,1.24)))
            props.append(part("return",Vector2(-half.x+.94,-.32),Vector2(.67,.45)))
            props.append(part("hearth",Vector2(-half.x+.47,-half.y+.47),Vector2(.82,.77)))
        1:
            props.append(part("work_rack",shelf_center,shelf_size))
        _:
            props.append(part("shelf",shelf_center,shelf_size))
    return {
        "id":TITLES[variant],"variant":variant,"room":room,
        "aisle":Rect2(-AISLE_WIDTH*.5,-half.y,AISLE_WIDTH,half.y*2.),
        "props":props
    }

static func part(kind: String, center: Vector2, size: Vector2, facing := false) -> Dictionary:
    return {"kind":kind,"center":center,"size":size,"front":facing,
        "bounds":Rect2(center-size*.5,size)}

static func mesh_for(plan: Dictionary) -> ArrayMesh:
    return _mesh_for(plan,true)


## Prop-only version for real rooms with their own authored floors and shells.
## Keeps the original prop geometry and material data exactly the same.
static func furniture_mesh_for(plan: Dictionary) -> ArrayMesh:
    return _mesh_for(plan,false)


static func _mesh_for(plan: Dictionary, include_cutaway_surfaces: bool) -> ArrayMesh:
    if plan.is_empty():
        return null
    var builder := SurfaceTool.new()
    builder.begin(Mesh.PRIMITIVE_TRIANGLES)
    var cube: Array = BoxMesh.new().get_mesh_arrays()
    var rect: Rect2 = plan.room
    var wood: Color = [Color("775742"),Color("624a3a"),Color("895e40")][plan.variant]
    var dark := wood.darkened(.25)
    var finish: Color = [Color("9b7552"),Color("675846"),Color("412b21")][plan.variant]
    var plaster := Color("c7bba4")
    if include_cutaway_surfaces:
        var boards := clampi(ceili(rect.size.x/.23),1,48)
        var pitch := rect.size.x/float(boards)
        for i in boards:
            var tone := .84 + float((i*19+int(plan.variant)*7)%13)*.025
            var stain := Color(wood.r*tone,wood.g*tone,wood.b*tone,1.)
            box(builder,cube,Vector3(rect.position.x+pitch*(i+.5),.045,0.),
                Vector3(pitch-.008,.09,rect.size.y),stain)
        # Low perimeter trim makes the room footprint legible in a cutaway;
        # both centered thresholds stay open in the visual model.
        for side in [-1.,1.]:
            box(builder,cube,Vector3(side*(rect.size.x*.5-.055),.235,0.),
                Vector3(.11,.32,rect.size.y),plaster)
            var apron := (rect.size.x-AISLE_WIDTH)*.5
            for wing in [-1.,1.]:
                box(builder,cube,Vector3(wing*(AISLE_WIDTH*.5+apron*.5),.235,side*(rect.size.y*.5-.055)),
                    Vector3(apron,.32,.11),plaster)
    for item in plan.props:
        var p: Vector2 = item.center
        var size: Vector2 = item.size
        match item.kind:
            "table":
                box(builder,cube,Vector3(p.x,.78,p.y),Vector3(size.x,.08,size.y),finish)
                if plan.variant==1:
                    box(builder,cube,Vector3(p.x-.215,.86,p.y-.38),Vector3(.17,.08,.23),Color("414b4a"))
                    box(builder,cube,Vector3(p.x-.215,.925,p.y-.40),Vector3(.16,.05,.05),Color("54635f"))
                    box(builder,cube,Vector3(p.x,.27,p.y+.18),Vector3(.29,.36,.35),Color("534130"))
                for side in [-1.,1.]:
                    for end in [-1.,1.]:
                        box(builder,cube,Vector3(p.x+side*(size.x*.5-.10),.425,p.y+end*(size.y*.5-.10)),Vector3(.078,.67,.078),dark)
            "chair":
                var facing := 1. if item.front else -1.
                box(builder,cube,Vector3(p.x,.51,p.y),Vector3(.45,.075,.43),finish.lightened(.06))
                for side in [-1.,1.]:
                    box(builder,cube,Vector3(p.x+side*.17,.53,p.y+facing*.16),Vector3(.052,.88,.054),dark)
                    box(builder,cube,Vector3(p.x+side*.17,.29,p.y-facing*.15),Vector3(.055,.40,.055),dark)
                box(builder,cube,Vector3(p.x,.90,p.y+facing*.16),Vector3(.38,.13,.073),wood)
            "counter","return":
                box(builder,cube,Vector3(p.x,.46,p.y),Vector3(size.x-.04,.72,size.y-.04),Color("514739"))
                box(builder,cube,Vector3(p.x,.86,p.y),Vector3(size.x,.08,size.y),Color("514f48"))
                box(builder,cube,Vector3(p.x+size.x*.48,.56,p.y),Vector3(.016,.33,size.y*.68),Color("6c5b48"))
            "hearth":
                box(builder,cube,Vector3(p.x,.105,p.y),Vector3(size.x,.03,size.y),Color("42474a"))
                box(builder,cube,Vector3(p.x,.37,p.y-.11),Vector3(.51,.50,.48),Color("3e4143"))
                box(builder,cube,Vector3(p.x,.41,p.y+.137),Vector3(.35,.22,.016),Color("282b2b"))
                box(builder,cube,Vector3(p.x,.638,p.y-.11),Vector3(.54,.047,.51),Color("5b5853"))
            "shelf","work_rack":
                var along_x := size.x>size.y
                for side in [-1.,1.]:
                    var end := Vector3(side*.53,0.,0.) if along_x else Vector3(0.,0.,side*.53)
                    var end_size := Vector3(.055,1.50,size.y) if along_x else Vector3(size.x,1.50,.055)
                    box(builder,cube,Vector3(p.x,.84,p.y)+end,end_size,dark)
                for tier in 4:
                    box(builder,cube,Vector3(p.x,.30+tier*.39,p.y),Vector3(size.x,.055,size.y),wood)
                var crock := Vector3(-.23,.75,0.) if along_x else Vector3(0.,.75,-.23)
                var jug := Vector3(.22,1.18,0.) if along_x else Vector3(0.,1.18,.22)
                box(builder,cube,Vector3(p.x,0.,p.y)+crock,Vector3(.19,.18,.23),Color("9c896f"))
                box(builder,cube,Vector3(p.x,0.,p.y)+jug,Vector3(.17,.24,.20),Color("525c56"))
            "partition":
                box(builder,cube,Vector3(p.x,.72,p.y),Vector3(size.x,1.26,size.y),plaster)
                box(builder,cube,Vector3(p.x,1.36,p.y),Vector3(size.x,.055,size.y+.04),wood)
    builder.index()
    return builder.commit()

static func box(builder: SurfaceTool, cube: Array, center: Vector3, size: Vector3, shade: Color) -> void:
    for i in cube[Mesh.ARRAY_INDEX]:
        builder.set_color(shade)
        builder.set_normal(cube[Mesh.ARRAY_NORMAL][i])
        builder.add_vertex(center+Vector3(cube[Mesh.ARRAY_VERTEX][i])*size)
