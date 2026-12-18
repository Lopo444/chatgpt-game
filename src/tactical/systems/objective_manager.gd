extends Node3D
class_name TacticalObjectiveManager
signal battle_decided(winner: int)
var objectives:Array[Dictionary]=[]
var campaign := false
var tickets:=[500.0,500.0]
var command_points:=[100.0,100.0]
var capture_rate:=24.0
var capture_radius:=14.0
var bleed_per_objective:=0.38

func setup(positions:Array[Vector3]=[])->void:
    var final_positions:Array[Vector3]=positions
    if final_positions.size()<3:final_positions=[Vector3(-48,0,0),Vector3.ZERO,Vector3(48,0,0)]
    var names=["ALPHA","BRAVO","CHARLIE","DELTA","ECHO"]
    for i in range(mini(final_positions.size(),names.size())):_create_objective(names[i],final_positions[i])

func _create_objective(title:String,position:Vector3)->void:
    var root:=Node3D.new();root.name="Objective_"+title;root.position=position;add_child(root)
    var marker:=MeshInstance3D.new();var cylinder:=CylinderMesh.new();cylinder.top_radius=capture_radius;cylinder.bottom_radius=capture_radius;cylinder.height=0.08;marker.mesh=cylinder;marker.position.y=0.09;root.add_child(marker)
    objectives.append({"name":title,"position":position,"owner":-1,"progress":0.0,"marker":marker});_update_marker(objectives.size()-1)

func tick(delta:float,units:Array)->void:
    var owned:=[0,0]
    for index in range(objectives.size()):
        var objective:=objectives[index];var blue:=0;var red:=0
        for unit in units:
            if unit.deployed() and unit.global_position.distance_to(objective["position"])<=capture_radius:
                if unit.team==0:blue+=1
                else:red+=1
        var difference:=blue-red
        if difference!=0:objective["progress"]=clampf(float(objective["progress"])+float(sign(difference))*capture_rate*minf(absf(float(difference)),3.0)*delta,-100,100)
        if objective["progress"]>=100:objective["owner"]=0
        elif objective["progress"]<=-100:objective["owner"]=1
        objectives[index]=objective
        if int(objective["owner"])>=0:owned[int(objective["owner"])]+=1
        _update_marker(index)
    command_points[0]+=delta*(0.65+owned[0]*0.55);command_points[1]+=delta*(0.65+owned[1]*0.55)
    if campaign:
        return
    if owned[0]>owned[1]:tickets[1]=maxf(0,tickets[1]-(owned[0]-owned[1])*bleed_per_objective*delta)
    elif owned[1]>owned[0]:tickets[0]=maxf(0,tickets[0]-(owned[1]-owned[0])*bleed_per_objective*delta)
    elif owned[0]==owned[1]:
        # Attrition during stalemates. Equal exhaustion is a draw.
        for i in 2:
            tickets[i]=maxf(0,tickets[i]-delta*0.06)
    if tickets[0]<=0 and tickets[1]<=0:battle_decided.emit(-1)
    elif tickets[0]<=0:battle_decided.emit(1)
    elif tickets[1]<=0:battle_decided.emit(0)

func spend(team:int,amount:float)->bool:
    if team<0 or team>1 or command_points[team]<amount:return false
    command_points[team]-=amount;return true
func summary()->String:
    var states:Array[String]=[]
    for objective in objectives:
        var side="NEUTRAL";side="BLUE" if int(objective["owner"])==0 else ("RED" if int(objective["owner"])==1 else side);states.append("%s:%s"%[objective["name"],side])
    return " | ".join(states)
func _update_marker(index:int)->void:
    var objective:=objectives[index]
    if objective.get("displayed_owner",-2)==objective.owner:
        return
    objective.displayed_owner=objective.owner
    var material:=StandardMaterial3D.new();material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;var owner=int(objective["owner"])
    material.albedo_color=Color(0.15,0.55,1,0.30) if owner==0 else (Color(1,0.18,0.15,0.30) if owner==1 else Color(0.7,0.65,0.35,0.25));objective["marker"].material_override=material
