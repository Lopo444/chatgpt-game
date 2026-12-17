"""Stage selected owner-supplied inputs outside the project. No archive paths are extracted."""
from pathlib import Path
import hashlib,json,zipfile,io,sys,shutil
records=json.loads(Path("tools/reports/field_inventory.json").read_text())
pins=json.loads(Path("tools/detail_inputs.json").read_text())
by_hash={r["sha256"]:r for r in records if "sha256" in r}
for key in (sys.argv[1:] or pins.keys()):
    pin=pins[key]
    row=by_hash[pin["sha256"]]
    with open(row["path"],"rb") as source:
        if hashlib.file_digest(source,"sha256").hexdigest()!=pin["sha256"]:
            raise ValueError("Package changed: "+pin["name"])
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
