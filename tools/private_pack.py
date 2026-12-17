"""Build locally from prepared overrides. Never publish this output."""
from pathlib import Path
import re, json, zipfile, sys
from install_private import digest, dependency_digest

root = Path(__file__).resolve().parents[1]
local = root/"assets/local_detail"
pins = json.loads((root/"tools/detail_inputs.json").read_text())
sources = dict(zip("abrams leopard dragoon gazelle operator block2 block3 block4 spruce scout btr82at btr82at_kornet buk_m3 f35a iskander stryker_shorad ozelot s350 s400_radar".split(),
                   [119,108,118,153,147,61,61,61,160,116,39,40,41,73,98,115,142,151,152], strict=True))
files = {p.relative_to(local).as_posix():digest(p) for p in sorted(local.rglob("*")) if p.is_file()}
models = {}
deps = {"data/assets/asset_manifest.json","src/tactical/generation/surface_library.gd"}
for key, number in sources.items():
    file = key+".glb"
    b = (local/file).read_bytes()
    doc = json.loads(b[20:20+int.from_bytes(b[12:16],"little")])
    scene = key+".tscn"
    refs = re.findall('path="res://([^"]+)"',(local/scene).read_text()) if scene in files else []
    deps.update(p for p in refs if not p.startswith("assets/local_detail/"))
    for ref in refs:
        if not (root/ref).is_file():
            raise FileNotFoundError(ref)
    models[key] = dict(path="assets/local_detail/"+file, size=len(b), sha256=files[file],
        inputs=[pins[str(i)] for i in ([147,23,24,15] if key=="operator" else [number])],
        type=("building" if number==61 else "tree" if number==160 else "infantry" if number==147 else "aircraft" if number in (73,153) else "vehicle"),
        scene=scene if scene in files else None, references=refs, settings=file+".import",
        tracked=False, gameplay_required=False, fallback="registry default or omit optional scenery/support",
        images=[i.get("name",i.get("uri","embedded")) for i in doc.get("images",[])],
        textures=doc.get("textures",[]),materials=doc.get("materials",[]),
        animations=[i.get("name") for i in doc.get("animations",[])])
out = Path(sys.argv[1])
with zipfile.ZipFile(out,"x") as z:
    z.writestr("manifest.json",json.dumps(dict(files=files,models=models,dependencies={n:dependency_digest(root/n) for n in sorted(deps)},
        rights="Private owner transfer only. Author credits and terms remain with original archives. Public redistribution unverified."),indent=2))
    z.write(root/"tools/install_private.py","install_private.py")
    z.write(root/"docs/private_install.md","README.md")
    for name in files:
        z.write(local/name,"payload/"+name)
out.with_suffix(".sha256").write_text(digest(out)+"  "+out.name+"\n")
print(out.stat().st_size,digest(out))
