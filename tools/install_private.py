"""Install a verified private transfer into a checkout with Godot closed."""
import argparse, hashlib, json, os, shutil, tempfile
from pathlib import Path

def digest(p):
    with p.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()

def require(ok, reason):
    if not ok:
        raise SystemExit(str(reason))

def dependency_digest(p):
    if p.suffix in (".gd", ".json"):
        return hashlib.sha256(p.read_bytes().replace(b"\r\n",b"\n")).hexdigest()
    return digest(p)

def verify(root, files, hash_file=digest):
    for name, checksum in files.items():
        p = root / name
        require(p.resolve().is_relative_to(root.resolve()) and p.is_file() and hash_file(p)==checksum,
                "Missing, unsafe or changed file " + str(p))

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project", required=True, type=Path)
    parser.add_argument("--verify", action="store_true")
    args = parser.parse_args()
    base = Path(__file__).resolve().parent
    root = args.project.resolve(strict=True)
    assets = root/"assets"
    dest = assets/"local_detail"
    require((root/"project.godot").is_file() and assets.resolve()==assets and dest.resolve()==dest, "Invalid project or redirected assets")
    manifest = json.loads((base/"manifest.json").read_text())
    files = manifest["files"]
    require(len(manifest["models"])==19 and len([n for n in files if n.endswith(".glb")])==19, "Incomplete inventory")
    verify(root, manifest["dependencies"], dependency_digest)
    verify(base/"payload", files)
    if dest.exists() or args.verify:
        verify(dest, files)
        print("Existing installation verified. No changes.")
        return
    with tempfile.TemporaryDirectory(dir=assets) as stage:
        folder = Path(stage)/"local_detail"
        for name in files:
            target = folder/name
            require(target.resolve().is_relative_to(folder.resolve()), "Unsafe path")
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(base/"payload"/name, target)
        verify(folder, files)
        require(not dest.exists(), "Existing assets preserved")
        os.rename(folder,dest)
    print("Installed and verified", len(files), "files")

if __name__=="__main__":
    main()
