"""Stage selected owner-supplied inputs outside the project. No archive paths are extracted."""
from pathlib import Path
import json,zipfile,io,sys,shutil
records=json.loads(Path("tools/reports/field_inventory.json").read_text())
for key in sys.argv[1:]:
    row=records[int(key)]
    dest=Path('../detail_stage')/key
    dest.mkdir(parents=True,exist_ok=True)
    (dest/'origin.json').write_text(json.dumps(row,indent=2))
    def unpack(z):
        for entry in z.infolist():
            name=Path(entry.filename).name
            if entry.is_dir() or name.startswith('.') or entry.flag_bits&1 or entry.file_size>850000000:continue
            if name.lower().endswith('.zip'):
                with zipfile.ZipFile(io.BytesIO(z.read(entry))) as child:unpack(child)
            elif Path(name).suffix.lower() in ('.obj','.mtl','.fbx','.glb','.png','.jpeg','.jpg','.bmp','.tga'):
                if ':' in name or (dest/name).exists():continue
                with z.open(entry) as src,(dest/name).open('xb') as dst:shutil.copyfileobj(src,dst)
    if zipfile.is_zipfile(row['path']):
        with zipfile.ZipFile(row['path']) as z:unpack(z)
    elif row['path'].lower().endswith('.fbx'):shutil.copy(row['path'],dest)
    print(key, row['identity_hint'])
