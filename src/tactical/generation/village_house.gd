extends RefCounted
## Shared 8 m reference shell. Encode wall, tile and trim groups in vertex alpha.
const TrimAsset = preload("res://assets/models/buildings/bld_village_trim_v01.glb")
const RoofAsset = preload("res://assets/models/buildings/bld_rural_roof_kit_v01.glb")
const DOOR_PREVIEW_SCHEMA := 1
const ROOF_IDS := ["gable","hip","half_hip"]
# Immutable recipe mapping: neither facade IDs nor the battlefield RNG move.
const ROOF_BY_RECIPE := [0,1,2,2,0,1,1,2,0]
const RuralFacade = preload("res://src/tactical/generation/rural_facade_catalog.gd")
const InteriorPilot := preload("res://src/tactical/generation/rural_interior_pilot.gd")
static var designs := {}
static var trim_meshes: Array[Mesh] = []
static var roof_meshes: Array[Mesh] = []
static var trim_atlas: Texture2D
var st := SurfaceTool.new()
var block := BoxMesh.new()
var buffers: Array
# Only the explicit detached assembly path sets this extraction target.
var _door_parts: Array[Dictionary] = []
var _split_paired_preview := false
var _preview_entry_top := 0.
var _front_preview_only := false
var _clear_glass_preview := false
var _finish_floor_reference := 0.

func box(center: Vector3, size: Vector3, color: Color, turn := 0.0, tilt := 0.0, paint_uv := false) -> void:
    var basis := Basis(Vector3.UP,turn)
    var frame := basis*Basis(Vector3.RIGHT,tilt)
    for i in buffers[Mesh.ARRAY_INDEX]:
        if paint_uv:
            var point: Vector3 = buffers[Mesh.ARRAY_VERTEX][i]
            st.set_uv(Vector2(.512 + (point.x + .5) * .225, .06 + (point.y + .5) * .88))
        else:
            st.set_uv(Vector2.ZERO)
        st.set_color(color)
        st.set_normal(frame*buffers[Mesh.ARRAY_NORMAL][i])
        st.add_vertex(basis*center+frame*(buffers[Mesh.ARRAY_VERTEX][i]*size))

## A detached source assembly only. No published recipe, spawned node,
## collider, material or movement is changed by asking for these parts.
func make_paired_door_preview(recipe: int, entry_top := 0., front_only := false, clear_glazing := false, finish_floor_reference := 0.) -> Dictionary:
    if not RuralFacade.is_valid(recipe) or RuralFacade.profile(recipe,true,false)!=RuralFacade.DOOR_PAIRED:
        return {}
    var stock_cut := RuralFacade.aperture(RuralFacade.DOOR_PAIRED,true)
    if not is_finite(entry_top) or (entry_top!=0. and (entry_top<stock_cut.end.y or entry_top>3.40)):
        return {}
    var top := entry_top if entry_top>0. else stock_cut.end.y
    if not is_finite(finish_floor_reference) or finish_floor_reference<0.             or (finish_floor_reference>0. and (not front_only or finish_floor_reference<stock_cut.position.y             or top-.100-(finish_floor_reference+.008)<2.0)):
        return {}
    var shell := _make(0,false,true,recipe,true,true,entry_top,front_only,clear_glazing,finish_floor_reference)
    if not shell or _door_parts.size()!=(3 if front_only else 6) or not shell.has_meta("rural_facade_id"):
        if shell:
            shell.free()
        return {}
    var out := {"schema":DOOR_PREVIEW_SCHEMA,"recipe":RuralFacade.identifier(recipe),
        "shell":shell,"parts":_door_parts.duplicate(),"front_only":front_only,
        "aperture":_detached_aperture(RuralFacade.DOOR_PAIRED,true,entry_top)}
    _door_parts.clear()
    if clear_glazing:
        out["glass_apertures"] = _glazing_rows(recipe)
    return out


func make(style: int, legacy_finish := true, use_trim := false, recipe := -1,
        roof_variants := true) -> MeshInstance3D:
    return _make(style,legacy_finish,use_trim,recipe,roof_variants,false,0.,false,false,0.)


func _make(style: int, legacy_finish: bool, use_trim: bool, recipe: int,
        roof_variants: bool, split_paired_preview: bool, entry_top: float, front_only: bool, clear_glazing: bool, finish_floor_reference: float) -> MeshInstance3D:
    _door_parts.clear()
    _split_paired_preview = split_paired_preview
    _preview_entry_top = entry_top if split_paired_preview else 0.
    _front_preview_only = split_paired_preview and front_only
    _clear_glass_preview = split_paired_preview and clear_glazing
    _finish_floor_reference = finish_floor_reference if split_paired_preview else 0.
    var authored := use_trim and _load_trim()
    var modular := authored and RuralFacade.is_valid(recipe)
    var design_style := RuralFacade.silhouette_style(recipe) if modular else style
    var roof_type := 0
    if modular and roof_variants and not "--rural-roofs-off" in OS.get_cmdline_user_args():
        var wanted: int = ROOF_BY_RECIPE[recipe]
        if wanted>0 and _load_roofs():
            roof_type = wanted
    var key: String = RuralFacade.identifier(recipe)+"/"+ROOF_IDS[roof_type] if modular else ("entry_"+str(style) if authored else str(style))
    var home := MeshInstance3D.new()
    home.name = "Masonry"
    if _split_paired_preview or not designs.has(key):
        buffers = block.get_mesh_arrays()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        var wall: Color = [Color(.77,.65,.44),Color(.69,.73,.69),Color(.53,.37,.24),Color(.65,.55,.38)][design_style]
        var roof: Color = [Color(.55,.18,.085,.5),Color(.21,.23,.26,.5),Color(.36,.20,.12,.5),Color(.33,.16,.09,.5)][design_style]
        var base := Color(.24,.23,.21,.12)
        var lintel := Color(.55,.51,.41,.12)
        var trim := Color(.115,.079,.052,.12)
        var glass := Color(.16,.24,.26,.21)
        box(Vector3(0,-.1,0),Vector3(8.05,.94,8.05),base)
        if not authored:
            box(Vector3(0,1.96,0),Vector3(8,3.4,8),wall)
        if roof_type==0:
            var gable_foot := 3.66 if authored else 3.62
            for side in [-1,1]:
                box(Vector3(0,4.72,side*2.12),Vector3(8.68,.2,4.97),roof,0,side*.51)
                box(Vector3(0,3.51,side*4.23),Vector3(8.68,.18,.17),trim)
                var end_wall := [Vector3(4*side,gable_foot,-4),Vector3(4*side,5.91,0),Vector3(4*side,gable_foot,4)]
                # Keep the original gable profile while facing each modeled end outward.
                if modular and side>0:
                    end_wall.reverse()
                for v in end_wall:
                    st.set_color(wall)
                    st.set_normal(Vector3.RIGHT*side)
                    st.add_vertex(v)
            box(Vector3(0,5.94,0),Vector3(8.76,.18,.26),roof)
        else:
            _append_roof(roof_meshes[roof_type-1],wall,roof,trim)
        box(Vector3(1.75,5.35,-1.2),Vector3(.58,2.4,.65),base)
        box(Vector3(1.75,6.61,-1.2),Vector3(.72,.14,.78),trim)
        for face in 4:
            var yaw := face*PI*.5
            if authored:
                if modular:
                    _recipe_wall(yaw,face%2==0,wall,recipe)
                else:
                    _opened_wall(yaw,face%2==0,wall)
            for x in [-2.43,0.,2.43]:
                if modular:
                    var door: bool = x==0. and face%2==0
                    var variant := RuralFacade.profile(recipe,door,face%2!=0)
                    _recipe_opening(yaw,x,door,variant,design_style)
                    continue
                if x==0 and face%2==0:
                    if authored:
                        _authored_opening(yaw,x,true,style)
                    else:
                        entrance(yaw,trim,lintel,roof)
                    continue
                if style%2==0:
                    for side in [-1,1]:
                        box(Vector3(x+side*.99,1.93,4.1),Vector3(.36,1.72,.095),Color(.21,.33,.29,.15 if authored else .12),yaw,0.,authored)
                if authored:
                    _authored_opening(yaw,x,false,style)
                    continue
                box(Vector3(x,1.92,4.04),Vector3(1.55,1.68,.13),lintel,yaw)
                box(Vector3(x,1.92,4.12),Vector3(1.33,1.46,.06),glass,yaw)
                box(Vector3(x,1.92,4.18),Vector3(.055,1.46,.04),trim,yaw)
                box(Vector3(x,2.21,4.18),Vector3(1.35,.06,.04),trim,yaw)
                box(Vector3(x,1.07,4.16),Vector3(1.68,.12,.34),base,yaw)
        st.index()
        var emitted := st.commit()
        if _split_paired_preview:
            home.mesh = emitted
        else:
            designs[key] = emitted
    if not _split_paired_preview:
        home.mesh = designs[key]
    _split_paired_preview = false
    _preview_entry_top = 0.
    _front_preview_only = false
    _clear_glass_preview = false
    _finish_floor_reference = 0.
    if authored:
        home.set_meta("authored_village_trim",true)
    if modular:
        var id := RuralFacade.identifier(recipe)
        home.set_meta("rural_facade_id",id)
        if not split_paired_preview and InteriorPilot.allowed(id):
            home.add_child(InteriorPilot.new())
        home.set_meta("rural_roof_id",ROOF_IDS[roof_type])
    if not legacy_finish:
        return home
    var mat := StandardMaterial3D.new()
    mat.vertex_color_use_as_albedo = true
    mat.cull_mode = BaseMaterial3D.CULL_DISABLED
    home.material_override = mat
    preload("res://src/tactical/generation/surface_library.gd").structure(home,"field_house" if style==2 else "cottage")
    if home.material_override is ShaderMaterial:
        home.material_override.set_shader_parameter("mode",4)
    bind_trim(home)
    return home

static func bind_trim(home: MeshInstance3D) -> void:
    if home.has_meta("authored_village_trim") and trim_atlas and home.material_override is ShaderMaterial:
        var paint := home.material_override as ShaderMaterial
        paint.set_shader_parameter("trim_atlas", trim_atlas)
        paint.set_shader_parameter("trim_atlas_enabled", true)

static func _load_trim() -> bool:
    if trim_meshes.size()==2:
        return true
    var asset := TrimAsset.instantiate()
    var door := asset.find_child("VillageDoorway", true, false) as MeshInstance3D
    var window := asset.find_child("VillageWindow", true, false) as MeshInstance3D
    if door and window and door.mesh and window.mesh:
        for surface in door.mesh.get_surface_count():
            var material := door.mesh.surface_get_material(surface) as StandardMaterial3D
            if material and material.albedo_texture:
                trim_atlas = material.albedo_texture
                break
        if trim_atlas:
            trim_meshes.assign([door.mesh,window.mesh])
    asset.free()
    return trim_meshes.size()==2

static func _load_roofs() -> bool:
    if roof_meshes.size()==2:
        return true
    var source := RoofAsset.instantiate()
    var hip := source.find_child("RuralRoofHip",true,false) as MeshInstance3D
    var half := source.find_child("RuralRoofHalfHip",true,false) as MeshInstance3D
    if hip and half and hip.mesh and half.mesh and hip.mesh.get_surface_count()==1 and half.mesh.get_surface_count()==1:
        var a := hip.mesh.surface_get_arrays(0)
        var b := half.mesh.surface_get_arrays(0)
        if a[Mesh.ARRAY_COLOR] and b[Mesh.ARRAY_COLOR]:
            roof_meshes.assign([hip.mesh,half.mesh])
    source.free()
    return roof_meshes.size()==2


func _append_roof(part: Mesh, wall: Color, tiles: Color, fascia: Color) -> void:
    var arrays := part.surface_get_arrays(0)
    var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
    var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
    var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
    var lanes: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
    for i in arrays[Mesh.ARRAY_INDEX]:
        # Existing masonry shader already interprets these three alpha lanes.
        var lane := lanes[i].a
        st.set_uv(uv[i] if not uv.is_empty() else Vector2.ZERO)
        st.set_color(wall if lane>=.7 else (tiles if lane>.3 else fascia))
        st.set_normal(normals[i])
        st.add_vertex(positions[i])



func _authored_opening(yaw: float, x: float, doorway: bool, style: int) -> void:
    var part: Mesh = trim_meshes[0 if doorway else 1]
    var frame := Basis(Vector3.UP, yaw)
    var anchor := Vector3(x, 1.33 if doorway else 1.92, 4.0)
    var variation: float = [.92, 1.0, 1.08, .975][style]
    for surface in part.get_surface_count():
        var material := part.surface_get_material(surface) as StandardMaterial3D
        var arrays := part.surface_get_arrays(surface)
        var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
        var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
        var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
        var glazing := material and not material.albedo_texture
        var channel := Color(.16,.24,.26,.21) if glazing else Color(variation*.84,.50,.38,.15)
        for i in arrays[Mesh.ARRAY_INDEX]:
            st.set_uv(uv[i])
            st.set_color(channel)
            st.set_normal(frame * normals[i])
            st.add_vertex(frame * (anchor + positions[i]))

func _entry_top_for(yaw: float) -> float:
    return _preview_entry_top if not _front_preview_only or is_zero_approx(yaw) else 0.


static func _detached_aperture(profile: int, door: bool, entry_top: float) -> Rect2:
    var cut := RuralFacade.aperture(profile,door)
    if door and profile==RuralFacade.DOOR_PAIRED and entry_top>0.:
        cut.size.y = entry_top-cut.position.y
    return cut

func _recipe_opening(yaw: float, x: float, doorway: bool, profile: int, style: int) -> void:
    if doorway and profile==RuralFacade.DOOR_TRANSOM:
        # The original authored transom matches this exact catalog cutout.
        _authored_opening(yaw,x,true,style)
        # Both cheeks bridge the authored floating slabs to the plinth.
        # The original tread noses and outer shell bounds remain untouched.
        var masonry := Color(.52,.47,.40,.12)
        box(Vector3(x,-.1585,4.2155),Vector3(1.69,.683,.387),masonry,yaw)
        box(Vector3(x,-.209,4.504),Vector3(1.69,.582,.208),masonry,yaw)
        return
    var cut := _detached_aperture(profile,doorway,_entry_top_for(yaw))
    var w := cut.size.x
    var h := cut.size.y
    var y := cut.get_center().y
    var trim := Color(.76,.50,.38,.15) # atlas-trim channel
    var timber := Color(.48,.33,.24,.15)
    var pale := Color(.53,.51,.46,.12)
    for side in [-1,1]:
        box(Vector3(x+side*(w*.5-.037),y,3.975),Vector3(.105,h,.31),trim,yaw,0.,true)
    box(Vector3(x,cut.end.y-.032,3.978),Vector3(w+.12,.118,.29),trim,yaw,0.,true)
    if doorway:
        box(Vector3(x,cut.position.y+.018,4.025),Vector3(w+.19,.118,.45),pale,yaw)
        # The thin sill keeps its nose; the inset riser reaches the plinth.
        box(Vector3(x,-.132,4.130),Vector3(w+.15,.736,.218),pale,yaw)
        _recipe_door(yaw,x,cut,profile,timber)
    else:
        box(Vector3(x,cut.position.y+.001,4.033),Vector3(w+.23,.112,.38),pale,yaw)
        _recipe_window(yaw,x,cut,profile,trim)

func _recipe_door(yaw: float, x: float, cut: Rect2, profile: int, timber: Color) -> void:
    var y := cut.get_center().y
    var h := cut.size.y
    var w := cut.size.x
    var panel := Color(.53,.40,.31,.15)
    # A dark base backstops the two-leaf seam. All the wood sits in the reveal.
    var split := _split_paired_preview and profile==RuralFacade.DOOR_PAIRED and (not _front_preview_only or is_zero_approx(yaw))
    var leaf_center := y
    var leaf_height := h-.11
    var back_height := h-.075
    var back_center := y
    if split and _finish_floor_reference>0.:
        var leaf_bottom := _finish_floor_reference+.008
        var leaf_top := cut.end.y-.10
        leaf_height = leaf_top-leaf_bottom
        leaf_center = (leaf_top+leaf_bottom)*.5
        # Closed seam backing follows the refitted leaf, with only a tiny
        # overlap at its top/bottom; it is never rendered in the open pose.
        back_height = leaf_height+.010
        back_center = leaf_center
    var previous := st
    if split:
        st = SurfaceTool.new()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
    box(Vector3(x,back_center,3.765),Vector3(w-.10,back_height,.04),Color(.12,.08,.061,.12),yaw)
    if split:
        _save_door_part(previous,yaw,"backing",Vector3.ZERO)
    if profile==RuralFacade.DOOR_PAIRED:
        for side in [-1,1]:
            if split:
                st = SurfaceTool.new()
                st.begin(Mesh.PRIMITIVE_TRIANGLES)
            var leaf: float = x+side*w*.226
            box(Vector3(leaf,leaf_center,3.827),Vector3(w*.418,leaf_height,.082),timber,yaw,0.,true)
            for dy in [-.44,.43]:
                box(Vector3(leaf,leaf_center+dy,3.88),Vector3(w*.32,.078,.027),panel,yaw,0.,true)
            box(Vector3(leaf-side*.13,leaf_center-.08,3.903),Vector3(.076,.038,.04),Color(.54,.37,.21,.12),yaw)
            if split:
                # The mesh remains in shell-reference coordinates, so the
                # exact closed pose requires no vertex-space resampling.
                var pivot := Vector3(leaf+side*w*.418*.5,leaf_center,3.827)
                _save_door_part(previous,yaw,"leaf_left" if side<0 else "leaf_right",pivot)
    else:
        box(Vector3(x,y,3.829),Vector3(w-.122,h-.11,.079),timber,yaw,0.,true)
        for side in [-.29,-.10,.10,.29]:
            box(Vector3(x+side*w,y+.01,3.878),Vector3(.016,h-.18,.02),Color(.115,.078,.047,.12),yaw)
        for dy in [-.62,.55]:
            box(Vector3(x,y+dy,3.895),Vector3(w-.20,.097,.052),panel,yaw,0.,true)
        box(Vector3(x+w*.30,y-.07,3.915),Vector3(.13,.033,.058),Color(.48,.33,.20,.12),yaw)

func _save_door_part(previous: SurfaceTool, yaw: float, role: String, pivot: Vector3) -> void:
    st.index()
    var part := st.commit()
    st = previous
    _door_parts.append({"role":role,"face":"front" if is_zero_approx(yaw) else "back",
        "pivot":Basis(Vector3.UP,yaw)*pivot,"mesh":part})

## Reference-space glazing rectangles exactly cover the original visible panes.
## Keep them detached from the default render cache and all physics profiles.
static func _glazing_rows(recipe: int) -> Array[Dictionary]:
    var out: Array[Dictionary] = []
    for face in 4:
        for slot in 3:
            if face%2==0 and slot==1:
                continue
            var at: float = [-2.43,0.,2.43][slot]
            var tangential := -at if face in [1,2] else at
            var shape := RuralFacade.aperture(RuralFacade.profile(recipe,false,face%2!=0),false)
            var rect := Rect2(tangential-(shape.size.x-.105)*.5,
                shape.get_center().y-(shape.size.y-.083)*.5,shape.size.x-.105,shape.size.y-.083)
            var side: String = ["front","right","rear","left"][face]
            out.append({"id":"estate_%s_%d"%[side,slot],"kind":"window","face":side,"rect":rect})
    return out

func _recipe_window(yaw: float, x: float, cut: Rect2, profile: int, trim: Color) -> void:
    var y := cut.get_center().y
    var h := cut.size.y
    var w := cut.size.x
    var glass := Color(.16,.24,.26,.21)
    if not _clear_glass_preview:
        box(Vector3(x,y,3.816),Vector3(w-.105,h-.083,.034),glass,yaw)
    # Three discernible glazing patterns: sash, tall transom and three lights.
    if profile==RuralFacade.WINDOW_NARROW:
        box(Vector3(x,y+.15,3.876),Vector3(w-.115,.057,.046),trim,yaw,0.,true)
    elif profile==RuralFacade.WINDOW_TALL:
        box(Vector3(x,y+.44,3.88),Vector3(w-.115,.067,.046),trim,yaw,0.,true)
        box(Vector3(x,y-.235,3.88),Vector3(.056,h*.69,.046),trim,yaw,0.,true)
    else:
        for side in [-1,1]:
            box(Vector3(x+side*w*.157,y,3.88),Vector3(.058,h-.11,.05),trim,yaw,0.,true)


func _wall_patch(left: float, right: float, floor_y: float, cap: float, yaw: float, wall: Color) -> void:
    if right-left <= .001 or cap-floor_y <= .001:
        return
    # Outer face only: end caps would overlap perpendicular corner faces.
    var facing := Basis(Vector3.UP,yaw)
    var corners := [Vector3(left,floor_y,4.),Vector3(right,floor_y,4.),
        Vector3(right,cap,4.),Vector3(left,cap,4.)]
    for i in [0,2,1,0,3,2]:
        st.set_uv(Vector2.ZERO)
        st.set_color(wall)
        st.set_normal(facing * Vector3.BACK)
        st.add_vertex(facing * corners[i])

func _opened_wall(yaw: float, entries: bool, wall: Color) -> void:
    var cursor := -4.0
    for x in [-2.43,0.,2.43]:
        var is_entry: bool = entries and x==0.
        var half := .61 if is_entry else .676
        var bottom := .265 if is_entry else 1.188
        var top := 2.43 if is_entry else 2.67
        _wall_patch(cursor,x-half,.26,3.66,yaw,wall)
        _wall_patch(x-half,x+half,.26,bottom,yaw,wall)
        _wall_patch(x-half,x+half,top,3.66,yaw,wall)
        cursor = x+half
    _wall_patch(cursor,4.0,.26,3.66,yaw,wall)

func _recipe_wall(yaw: float, entries: bool, wall: Color, recipe: int) -> void:
    var cursor := -4.0
    for x in [-2.43,0.,2.43]:
        var is_entry: bool = entries and x==0.
        var cut := _detached_aperture(RuralFacade.profile(recipe,is_entry,not entries),is_entry,_entry_top_for(yaw))
        var left: float = x+cut.position.x
        var right: float = x+cut.end.x
        _wall_patch(cursor,left,.26,3.66,yaw,wall)
        _wall_patch(left,right,.26,cut.position.y,yaw,wall)
        _wall_patch(left,right,cut.end.y,3.66,yaw,wall)
        cursor = right
    _wall_patch(cursor,4.0,.26,3.66,yaw,wall)


# All shells fit the same eight-metre reference footprint. Alpha selects
# trim, glass, roof or wall in the existing fracture-aware material.
func block_shell(kind: String, style: int) -> MeshInstance3D:
    var home := MeshInstance3D.new()
    home.name = "Masonry"
    var key := kind+str(style)
    if not designs.has(key):
        buffers = block.get_mesh_arrays()
        st.begin(Mesh.PRIMITIVE_TRIANGLES)
        var wall: Color = [Color(.77,.68,.54),Color(.58,.56,.49),Color(.74,.63,.53),Color(.62,.66,.6)][style]
        var trim: Color = [Color(.23,.26,.25,.13),Color(.34,.23,.15,.13),Color(.15,.24,.31,.13),Color(.18,.29,.24,.13)][style]
        var sill := Color(.66,.64,.57,.13)
        var glass := Color(.19,.29,.33,.21)
        var roof := Color(.35,.38,.4,.5)
        var yard := kind!="apartments"
        var barn := kind=="barn"
        var eaves := 4.5 if barn else 6.
        box(Vector3(0,eaves*.5,0),Vector3(8,eaves,8),wall)
        box(Vector3(0,-.06,0),Vector3(8.08,.91,8.08),sill)
        if barn:
            gable(eaves,1.55+.16*style,wall,Color(.6,.39,.26,.5) if style<2 else Color(.26,.29,.31,.5))
        else:
            box(Vector3(0,6.03,0),Vector3(8.36,.23,8.32),roof)
            for face in 4:
                box(Vector3(0,6.23,3.98),Vector3(8.14,.32,.17),sill,face*PI*.5)
            for x in [-2,1]:
                box(Vector3(x,6.43,-1),Vector3(1.41,.61,1.68),trim)
                box(Vector3(x,6.78,-1),Vector3(1.5,.12,1.8),sill)
        for face in 4:
            var yaw := face*PI*.5
            for x in [-3.89,3.89]:
                box(Vector3(x,eaves*.5,4.03),Vector3(.17,eaves,.15),trim,yaw)
            if yard and face%2==0:
                box(Vector3(0,2,4.06),Vector3(4.1,4,.14),trim,yaw)
                for row in 15:
                    box(Vector3(0,.15+row*.25,4.15),Vector3(3.82,.225,.065),Color(.41,.44,.42,.1),yaw)
                box(Vector3(0,4.1,4.38),Vector3(4.48,.11,.86),trim,yaw)
                for side in [-1,1]:
                    box(Vector3(side*2.48,.56,4.21),Vector3(.13,1.12,.13),Color(.88,.56,.13,.12),yaw)
                continue
            for level in (1 if yard else 2):
                var y := (eaves-.99 if yard else 1.78+level*2.8)
                for col in [-1,0,1]:
                    var x: float = col*2.43
                    if level==0 and col==0 and face%2==0:
                        entrance(yaw,trim,sill,roof)
                        continue
                    var h := 1.17 if yard else 1.63
                    box(Vector3(x,y,4.05),Vector3(2.05,h,.1),sill,yaw)
                    box(Vector3(x,y,4.12),Vector3(1.85,h-.13,.06),glass,yaw)
                    for pane in [-.5,.5]:
                        box(Vector3(x+pane,y,4.16),Vector3(.052,h,.04),trim,yaw)
                    box(Vector3(x,y+.14,4.16),Vector3(1.93,.05,.04),trim,yaw)
                    if level==1 and col==style%3-1:
                        box(Vector3(x,y-.92,4.38),Vector3(2.19,.14,.88),sill,yaw)
                        for j in 9:
                            box(Vector3(x-1.+j*.25,y-.5,4.78),Vector3(.035,.84,.035),trim,yaw)
                        box(Vector3(x,y-.08,4.78),Vector3(2.11,.065,.065),trim,yaw)
        st.index()
        designs[key] = st.commit()
    home.mesh = designs[key]
    return home

func gable(eave: float, rise: float, wall: Color, roof: Color) -> void:
    for side in [-1,1]:
        box(Vector3(0,eave+rise*.5,side*2.08),Vector3(8.55,.16,4.5*sqrt(1.+rise*rise/16.)),roof,0,side*atan(rise/4.))
        for v in [Vector3(4*side,eave,-4),Vector3(4*side,eave+rise,0),Vector3(4*side,eave,4)]:
            st.set_color(wall)
            st.set_normal(Vector3.RIGHT*side)
            st.add_vertex(v)

func entrance(yaw: float, trim: Color, lintel: Color, roof: Color) -> void:
    box(Vector3(0,1.37,4.04),Vector3(1.51,2.46,.14),lintel,yaw)
    box(Vector3(0,1.33,4.13),Vector3(1.23,2.34,.095),trim,yaw)
    box(Vector3(0,1.88,4.191),Vector3(.89,.83,.03),Color(.21,.29,.34,.21),yaw)
    box(Vector3(.4,1.14,4.22),Vector3(.19,.05,.09),lintel,yaw)
    for step in 3:
        box(Vector3(0,step*.105,4.67-step*.25),Vector3(1.74,.15,.32),lintel,yaw)
    box(Vector3(0,2.75,4.41),Vector3(1.94,.13,1.12),roof,yaw,.13)

func regional(kind: String, style: int, palette, recipe := -1) -> MeshInstance3D:
    var cottage := kind in ["farm","brick"]
    var shell := make(style,false,true,recipe) if cottage else block_shell(kind,style)
    var paint := ShaderMaterial.new()
    paint.shader = preload("res://src/tactical/generation/masonry.gdshader")
    palette.bind(paint,palette.catalog.shells[kind])
    paint.set_shader_parameter("mode",4)
    if kind in ["brick","apartments"]:
        paint.set_shader_parameter("wall_scale",1.92)
    shell.material_override = paint
    bind_trim(shell)
    return shell
