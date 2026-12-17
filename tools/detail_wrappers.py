"""Write optional local wrappers. Existing scenes remain the portable fallback."""
from pathlib import Path
import json,re
base=Path('assets/local_detail')
manifest=json.loads(Path('data/assets/asset_manifest.json').read_text())
records={r['id']:r for r in manifest['units']+manifest['structures']}
def wrap(key,model,markers,extra=''):
    record=records[key]
    if not (base/(model+'.glb')).exists():return
    s=Path(record['scene'][6:]).read_text()
    s=re.sub(r'res://assets/models/[^"]+.glb','res://assets/local_detail/'+model+'.glb',s)
    s=s.replace('instance=ExtResource("1")]','instance=ExtResource("1")]\n'+extra)
    for name,pos in markers.items():
        s=re.sub(r'(\[node name="'+name+r'"[^\n]*\]\nposition = Vector3).*',r'\g<1>'+str(pos),s)
    (base/(model+'.tscn')).write_text(s.rstrip()+'\n')
for name,z in [('abrams',(.020,1.892,-5.451)),('leopard',(-.024,1.969,-5.746))]:
    wrap('main_battle_tank',name,{'Muzzle':z,'CameraFocus':(0,1.61,0),'SelectionAnchor':(0,3.45,0),'RoofMount':(-.57,2.65,.4)})
wrap('tracked_ifv','dragoon',{'Muzzle':(0,3.03,-1.92),'SelectionAnchor':(0,4,0)})
if (base/'dragoon.tscn').exists():
    f=base/'dragoon.tscn'
    f.write_text(f.read_text().replace('tracked_ifv','m1296_dragoon'))
wrap('utility_helicopter','gazelle',{'Muzzle':(0,1,-2.81)},'position = Vector3(0,1,0)')
wrap('rifle_squad','operator',{'Muzzle':(.093,1.48,-.664),'Eyes':(0,1.674,-.13),'WeaponGrip':(.093,1.395,-.323)},'rotation = Vector3(0,3.14159265,0)')
for i in [2,3,4]:
    wrap('temperate_small_building','block'+str(i),{},'scale = Vector3(1,0.78,1)')
    path=base/('block'+str(i)+'.tscn')
    if path.exists():
        scene=path.read_text().replace("load_steps=2","load_steps=3").replace('[node name="temperate_small_building"', '[ext_resource type="PackedScene" path="res://assets/models/buildings/bld_entries_v02.glb" id="2"]\n\n[node name="temperate_small_building"')
        path.write_text(scene+'\n[node name="Facade" parent="." instance=ExtResource("2")]\n')
if (base/'scout.glb').exists():
    wrap('tracked_ifv','scout',{'Muzzle':(0,2.4,-.8)})
    f=base/'scout.tscn'
    f.write_text(f.read_text().replace('tracked_ifv','recon_vehicle'))
