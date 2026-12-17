"""Run from project root after committing. Requires the verified Phase 3 ZIP."""
import json
from pathlib import Path
import subprocess
import sys
import zipfile
from install_phase5 import digest, require, source_hash, verify
import hashlib

def git(*args):
    return subprocess.check_output(['git',*args])

base, four, out = map(Path,sys.argv[1:])
require(digest(base)=='1e8d76ccc22bbe4c3eb2085724aacbca2102f54e6491926360bab7f2147bbc8e','Wrong FieldPack')
with zipfile.ZipFile(base) as z:
    files = json.loads(z.read('manifest.json'))['files']
require(digest(four)=='a188e640c4d9792acfe621461407acf359005115a82ea816fbf7b7a7ffcac1a6','Wrong Phase4')
with zipfile.ZipFile(four) as z:
    files['phase4/motions.res']=json.loads(z.read('manifest.json'))['delta']['motions.res']
verify(Path('assets/local_detail').resolve(),files)
revision = git('rev-parse','HEAD').decode().strip()
def blob(path):
    return git('show',revision+':'+path)

names = git('ls-tree','-r','--name-only',revision,'src/tactical','src/ui/field_hud.gd','tests/district_test.gd','tests/motion_test.gd','project.godot',
            'data/assets/asset_manifest.json','scenes/tactical/rts_demo.tscn').decode().splitlines()
code = {n:source_hash(blob(n)) for n in names if n.endswith(('.gd','.gdshader','.gdshaderinc','.json','.tscn','.godot'))}
binary = {n:hashlib.sha256(blob(n)).hexdigest() for n in ['assets/models/buildings/bld_entries_v02.glb','assets/models/buildings/bld_ruin_v02.glb']}
folder = Path('assets/local_detail/geography')
manifest = dict(revision=revision,code=code,binary=binary,pack=digest(base),base=files,
    phase4=digest(four),delta={name:digest(folder/name) for name in ['bavaria.json','ukraine.json']},
    source='© OpenStreetMap contributors via Geofabrik, ODbL 1.0. See README.md')
with zipfile.ZipFile(out,'x',compression=zipfile.ZIP_DEFLATED) as z:
    for name in manifest['delta']:
        z.write(folder/name,name)
    z.writestr('manifest.json',json.dumps(manifest,indent=2))
    z.writestr('install_phase5.py',blob('tools/install_phase5.py'))
    z.writestr('README.md',blob('docs/phase5_install.md'))
out.with_suffix('.sha256').write_text(digest(out)+'  '+out.name+'\n')
print(revision,out.stat().st_size,digest(out))
