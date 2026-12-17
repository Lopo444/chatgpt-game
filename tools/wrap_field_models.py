"""Rebuild tactical visual contracts from the project root."""
import json
from pathlib import Path
manifest=Path('data/assets/asset_manifest.json')
data=json.loads(manifest.read_text())
units=data['units']
for uid,category,path in [('tracked_ifv','vehicle','vehicles/tracked_ifv'),('utility_helicopter','aircraft','aircraft/utility_helicopter')]:
    if not any(r['id']==uid for r in units):
        units.append(dict(id=uid,category=category,scene='res://assets/units/'+path+'.tscn',required_sockets=units[0]['required_sockets']))
models={
'f22a':('aircraft/f22a_game',(-.6,0,-5.6),2.6),
'main_battle_tank':('vehicles/veh_mbt_v01',(0,2,-5.36),3),
'tracked_ifv':('vehicles/veh_ifv_v01',(0,2,-3.41),3),
'utility_helicopter':('aircraft/air_utility_v01',(0,1,-3.25),3.6),
'rifle_squad':('infantry/inf_rifleman_v01',(.08,1.42,-.953),2.1),
'temperate_small_building':('buildings/bld_row_house_v01',None,0)}
for r in units+data['structures']:
    uid=r['id']
    if uid not in models: continue
    path=Path(r['scene'][6:])
    path.parent.mkdir(parents=True,exist_ok=True)
    model,muzzle,h=models[uid]
    r['status']='active' if uid in ['main_battle_tank','rifle_squad','temperate_small_building'] else 'visual_only'
    lines=['[gd_scene load_steps=2 format=3]',f'[ext_resource type="PackedScene" path="res://assets/models/{model}.glb" id="1"]',f'[node name="{uid}" type="Node3D"]','[node name="Model" parent="." instance=ExtResource("1")]']
    def marker(name,pos,parent='.'):
        lines.extend([f'[node name="{name}" type="Marker3D" parent="{parent}"]',f'position = Vector3{pos}'])
    if uid=='f22a':
        lines.append('[node name="collision" parent="Model/f22a" index="2"]\nvisible = false')
    if muzzle:
        marker('Muzzle',muzzle)
        marker('SelectionAnchor',(0,h,0))
        marker('CameraFocus',(0,h*.58,0))
        if uid in ('main_battle_tank','tracked_ifv'):
            marker('RoofMount',(-.38,2.49,.38))
            marker('CrewExit',(-2,0,1))
        if uid=='rifle_squad':
            marker('Eyes',(0,1.63,-.296))
            marker('WeaponGrip',(.08,1.35,-.31))
        if uid=='f22a':
            for s,x in [('Left',-2),('Right',2)]:marker('Missile'+s,(x,-1,0))
    else:
        r['reference_size']=[8,5.46,8]
        for group,points in [('Entrances',[(0,0,5.6),(0,0,-5.6)]),('Openings',[(2.53,1.46,4.2),(-2.53,1.46,-4.2),(4.2,1.46,0),(-4.2,1.46,0)]),('CoverPoints',[(4.6,0,3),(-4.6,0,-3)])]:
            lines.append(f'[node name="{group}" type="Node3D" parent="."]')
            for j,pos in enumerate(points):marker('Point'+str(j),pos,group)
    if uid=="f22a":
        lines.append('[editable path="Model"]')
    path.write_text('\n\n'.join(lines).replace(']\n\nposition',']\nposition')+'\n')
manifest.write_text(json.dumps(data,indent=2)+'\n')
