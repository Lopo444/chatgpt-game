"""Run from project root after committing. Requires the verified Phase 3 ZIP."""
import json
from pathlib import Path
import subprocess
import sys
import zipfile
from install_phase4 import digest, require, source_hash, verify
import hashlib

def git(*args):
    return subprocess.check_output(['git',*args])

base, records, out = map(Path,sys.argv[1:])
require(digest(base)=='1e8d76ccc22bbe4c3eb2085724aacbca2102f54e6491926360bab7f2147bbc8e','Wrong FieldPack')
with zipfile.ZipFile(base) as z:
    files = json.loads(z.read('manifest.json'))['files']
verify(Path('assets/local_detail').resolve(),files)
revision = git('rev-parse','HEAD').decode().strip()
def blob(path):
    return git('show',revision+':'+path)

names = git('ls-tree','-r','--name-only',revision,'src/tactical','tests/motion_test.gd',
            'data/assets/asset_manifest.json','scenes/tactical/rts_demo.tscn').decode().splitlines()
code = {n:source_hash(blob(n)) for n in names if n.endswith(('.gd','.gdshader','.gdshaderinc','.json','.tscn'))}
binary = {n:hashlib.sha256(blob(n)).hexdigest() for n in ['assets/models/buildings/bld_entries_v02.glb','assets/models/buildings/bld_ruin_v02.glb']}
clip = Path('assets/local_detail/phase4/motions.res')
manifest = dict(revision=revision,code=code,binary=binary,pack=digest(base),base=files,
    delta={clip.name:digest(clip)},source='Adobe Mixamo, original FBXs retained locally. Private project use only.',
    inputs=json.loads(records.read_text()))
with zipfile.ZipFile(out,'x',compression=zipfile.ZIP_DEFLATED) as z:
    z.write(clip,clip.name)
    z.writestr('manifest.json',json.dumps(manifest,indent=2))
    z.writestr('install_phase4.py',blob('tools/install_phase4.py'))
    z.writestr('README.md',blob('docs/phase4_install.md'))
out.with_suffix('.sha256').write_text(digest(out)+'  '+out.name+'\n')
print(revision,out.stat().st_size,digest(out))
