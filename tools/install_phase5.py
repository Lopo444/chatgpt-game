"""Offline installer for the verified Phase 5 delta. Close Godot before use."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import tempfile
import zipfile

def require(ok, message):
    if not ok:
        raise SystemExit(message)

def digest(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f,'sha256').hexdigest()

def source_hash(data):
    return hashlib.sha256(data.replace(b'\r\n',b'\n')).hexdigest()

def checked(root, name):
    p = root/name
    require(p.resolve()==p and p.is_relative_to(root) and '..' not in Path(name).parts and ':' not in name, f'Unsafe path {name}')
    return p

def verify(root, files, sources=False):
    for name, value in files.items():
        p = checked(root,name)
        require(p.is_file(),f'Missing {p}')
        actual = source_hash(p.read_bytes()) if sources else digest(p)
        require(value==actual,f'Changed file preserved {p}')

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--project',type=Path,required=True)
    parser.add_argument('--base',type=Path,help='Original FieldPack.zip for a clean project')
    parser.add_argument('--phase4',type=Path)
    parser.add_argument('--verify',action='store_true')
    args = parser.parse_args()
    root = args.project.resolve(strict=True)
    here = Path(__file__).resolve().parent
    spec = json.loads((here/'manifest.json').read_text())
    require((root/'project.godot').is_file(),'Select the project root')
    verify(root,spec['code'],True)
    verify(root,spec['binary'])
    verify(here,spec['delta'])
    assets = checked(root,'assets')
    base = checked(assets,'local_detail')
    dest = checked(base,'geography')
    fresh = not base.exists()
    if fresh:
        require(not args.verify and args.base and digest(args.base)==spec['pack'],'Original verified FieldPack.zip required')
        require(args.phase4 and digest(args.phase4)==spec['phase4'],'Verified Phase4.zip required')
    else:
        verify(base,spec['base'])
    if args.verify or dest.exists():
        verify(dest,spec['delta'])
        print('Verified existing base and Phase 5. No changes.')
        return
    with tempfile.TemporaryDirectory(dir=assets) as tmp:
        stage = Path(tmp)/'local_detail'
        folder = stage/'geography'
        folder.mkdir(parents=True)
        if fresh:
            with zipfile.ZipFile(args.base) as z:
                for name in spec['base']:
                    if name=='phase4/motions.res':
                        continue
                    target = checked(stage,name)
                    target.parent.mkdir(parents=True,exist_ok=True)
                    target.write_bytes(z.read('payload/'+name))
            with zipfile.ZipFile(args.phase4) as z:
                (stage/'phase4').mkdir()
                (stage/'phase4/motions.res').write_bytes(z.read('motions.res'))
            verify(stage,spec['base'])
        for name in spec['delta']:
            checked(folder,name).write_bytes((here/name).read_bytes())
        verify(folder,spec['delta'])
        target = base if fresh else dest
        require(not target.exists(),f'Destination already exists {target}')
        os.rename(stage if fresh else folder,target)
    print('Verified and installed',dest)

if __name__=='__main__':
    main()
