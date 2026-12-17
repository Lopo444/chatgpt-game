"""Read-only local metadata inventory. Do not distribute the report."""
import csv
import sys
from pathlib import Path
from collections import Counter
from zipfile import ZipFile, is_zipfile

systems = {
    "mobility": ("transport", "vehicle", "passenger", "truck"),
    "supply": ("supply", "logistic", "ammo", "refill"),
    "terrain": ("map", "building", "terrain", "house", "navmesh", "pathfind"),
    "presentation": ("anim", "sound", "material", "interface", "texture"),
    "combat": ("weapon", "armor", "armour", "infantry", "squad", "damage"),
}
extensions = set("pdf txt cfg ini xml json lua sqf pbo pak pck ndf ucas utoc assets bundle rtm fbx blend gltf dds vtf tscn gd".split())


def index(game, writer):
    counts = Counter()

    def record(name):
        ext = name.split(".")[-1].lower()
        topic = next((s for s, keys in systems.items() if any(k in name.lower() for k in keys)), "general")
        if topic == "general" and ext not in extensions:
            return
        packed = ext in ("pak", "pbo", "pck", "ucas", "utoc", "bundle", "assets")
        guide = ext in ("pdf", "ndf", "sqf", "lua")
        counts[topic] += 1
        writer.writerow([game.name, name, ext, topic, "name only", "container" if packed else "unverified",
                         "local install", "inspection only", "review" if guide else "metadata", 1 if guide else 2])

    for path in game.rglob("*"):
        if not path.is_file():
            continue
        name = path.relative_to(game).as_posix()
        record(name)
        if path.name in ("gamelogic.pak", "properties.pak") and is_zipfile(path):
            with ZipFile(path) as archive:
                for item in archive.infolist():
                    if not item.is_dir() and not item.flag_bits & 1:
                        record(name + "/" + item.filename)
    print(game.name, sum(counts.values()), counts)


if __name__ == "__main__":
    with Path("tools/reports/reference_index.csv").open("w", newline="", encoding="utf8") as report:
        out = csv.writer(report)
        out.writerow("game path type system finding compatibility provenance permission use priority".split())
        for title in sys.argv[2:]:
            index(Path(sys.argv[1]) / title, out)
