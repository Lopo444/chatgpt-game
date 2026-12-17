"""Clip and project a local OSM window. Requires pyproj and Shapely 2."""
import sys,json,hashlib,collections
from pathlib import Path
from shapely.geometry import LineString,Polygon,box
from pyproj import Transformer
source,raw,region,lon,lat=sys.argv[1:]
lon,lat=float(lon),float(lat)
epsg=32601+int((lon+180)//6)
utm=Transformer.from_crs(4326,epsg,always_xy=True)
back=Transformer.from_crs(epsg,4326,always_xy=True)
cx,cy=utm.transform(lon,lat)
ways=[]
density=collections.Counter()
for line in open(raw,encoding="utf8"):
    item=json.loads(line)
    pts=[utm.transform(*p) for p in item["points"]]
    tags=item["tags"]
    if "building" in tags and abs(pts[0][0]-cx)<2100 and abs(pts[0][1]-cy)<2100:
        density[(round((pts[0][0]-cx)/400),round((pts[0][1]-cy)/400))]+=1
    ways.append((tags,pts))
dx,dy=density.most_common(1)[0][0] if density else (0,0)
cx,cy=round(cx+400*dx),round(cy+400*dy)
bounds=box(-1000,-1000,1000,1000)
roads=[]; sites=[]; land=[]; water=[]
widths={"primary":10,"secondary":8,"tertiary":7,"residential":5.8,"unclassified":5.5,"service":3.8,"living_street":4.8,"track":3.2}
def coords(line):
    return [[round(a,2),round(b,2)] for a,b in line.coords]
for tags,pts in ways:
    xy=[(x-cx,cy-y) for x,y in pts]
    road=tags.get("highway","")
    if road in widths or tags.get("waterway") in ("river","canal","stream"):
        geom=LineString(xy).intersection(bounds)
        for part in getattr(geom,"geoms",[geom]):
            if part.geom_type!="LineString" or part.length<1: continue
            path=coords(part.simplify(1.3))
            if road in widths:
                roads.append([road,widths[road],path])
            else: water.append([tags["waterway"],path])
    if len(xy)<4 or xy[0]!=xy[-1]: continue
    poly=Polygon(xy)
    if not poly.is_valid or not poly.intersects(bounds): continue
    if "building" in tags and poly.area>=40 and bounds.contains(poly):
        r=poly.minimum_rotated_rectangle
        sites.append([tags["building"],coords(r.exterior)[:4],coords(poly.exterior)])
    else:
        use=tags.get("landuse",tags.get("natural",""))
        if use not in ("forest","wood","farmland","meadow","grass","residential","industrial","water"):continue
        cut=poly.intersection(bounds).simplify(3)
        for p in getattr(cut,"geoms",[cut]):
            if p.geom_type=="Polygon" and p.area>200:land.append([use,coords(p.exterior)])
with open(source,"rb") as f: sha=hashlib.file_digest(f,"sha256").hexdigest()
data=dict(region=region,source=Path(source).name,sha256=sha,credit="© OpenStreetMap contributors · ODbL 1.0 · Geofabrik",epsg=epsg,
          origin=[cx,cy],lonlat=back.transform(cx,cy),bbox=[*back.transform(cx-1000,cy-1000),*back.transform(cx+1000,cy+1000)],
          roads=roads,sites=sites,land=land,water=water)
out=Path("assets/local_detail/geography")
out.mkdir(exist_ok=True,parents=True)
(out/(region+".json")).write_text(json.dumps(data,separators=(",",":")))
print(region,epsg,data["lonlat"],len(roads),len(sites),len(land),len(water))
