"""Independent PNG / spreadsheet / contact / HD proxy checks on a new bake.
Run after all sheets and the viewer archive are built. Does not change any sprite.
"""
from pathlib import Path
import csv, hashlib, json, math, sys, zipfile
import numpy as np
from PIL import Image
from inspect_geometry import stream
from collections import defaultdict
from io import BytesIO

dest=Path(sys.argv[1])
r=dest/"render/B"
read=dest/"readback"
base=r/"Plates/aogami"
db=json.loads((read/"aogami.json").read_text())
dirs="N NE E SE S SW W NW".split()
table,vertices,tris,bones=stream(read/"aogami.ink3")
ids=np.repeat(table[:,2],table[:,0])
paws={name[:-4]:(i,vertices[(ids==i)&(vertices[:,2]<.03)].astype(float)) for i,name in enumerate(db["nodes"]) if name.endswith(" paw")}
assert len(paws)==4
ground={}
for M,fr in zip(bones,db["frames"]):
    active=[]
    for foot,(i,pts) in paws.items():
        if fr["feet"][foot]["support"]:
            pos=pts@M[i,:,:3].T+M[i,:,3]
            assert len(pos)>0 and abs(pos[:,2]).max()<.012
            active.append(pos.mean(0))
    assert len(active)>0
    for k,d in enumerate(dirs):
        a=k*math.pi/4
        key="aogami_"+d if fr["clip"]=="pose" else "%s_%s_%02d"%(fr["clip"],d,fr["cell"])
        ground[key]=[(-math.cos(a)*x-math.sin(a)*y,.564565552227082*(-math.sin(a)*x+math.cos(a)*y)) for x,y,z in active]
assert len(ground)==520
sheet={}
for group in ("native","masters","motion","turn"):
    sheet.update(json.loads((base/(group+".json")).read_text()))
assert len(sheet)==28
with (dest/"output/Tables/aogami_Frames.csv").open(encoding="utf-8-sig") as fp:
    rows=list(csv.DictReader(fp))
assert len(rows)==616 and len({x["source_png"] for x in rows})==616
contacts=[]
bodies=[]
seen=defaultdict(set)
for row in rows:
    tag=Path(row["source_png"]).stem
    for name,key in [("high","hi"),("dot","dot"),("shadow","shade")]:
        path=row[name+"_sheet"]
        if not path:
            assert name=="dot" and tag.startswith("turn_")
            continue
        info=sheet[Path(path).stem]
        y=int(row[key+"_row"]);x=int(row[key+"_col"])
        assert 0<=x<info["columns"] and 0<=y<info["rows"]
        assert info["frames"][info["columns"]*y+x]==tag,(tag,path,x,y)
        seen[name].add(tag)
assert {k:len(v) for k,v in seen.items()}=={"high":616,"dot":520,"shadow":616}
alpha_count=0
margins={}
fingerprints=defaultdict(set)
items=defaultdict(int)
def check(image,w,group,name):
    global alpha_count
    assert image.mode=="RGBA" and image.size==(w,w),(name,image.mode,image.size)
    alpha=image.getchannel("A")
    l,t,h,b=alpha.getbbox()
    gap=min(l,t,w-h,w-b)
    assert gap>0, (name,gap)
    margins[group]=min(margins.get(group,w),gap)
    alpha_count+=1
    items[group]+=1
    return np.asarray(alpha)
def at(pixels,x,y,radius):
    w=len(pixels)
    ux=math.floor(w*(.5+x/radius));uy=math.floor(w*(628/896+y/radius))
    return int(pixels[uy,ux])
with zipfile.ZipFile(dest/"game/aogami.zip") as z:
    assert len(z.infolist())==720 and z.testzip() is None
    for line in rows:
        path=line["source_png"]
        tag=path[:-4]
        idle=(line["clip"]=="pose");turn=(line["clip"]=="turn")
        area=r/("Masters" if idle else "Frames")/"aogami"
        w=896 if idle else (640 if turn else 512)
        with Image.open(area/path) as img, Image.open(BytesIO(z.read("aogami/"+tag+".webp"))) as web:
            raw=check(img,w,"HD"+str(w),tag)
            assert web.size==img.size and web.mode=="RGBA"
            assert web.getchannel("A").tobytes()==raw.tobytes(),tag
            if turn:fingerprints["turn"].add(hashlib.sha256(raw).hexdigest())
        shadow=tag+"_s.png"
        if turn or idle:
            shade=(area/shadow).read_bytes()
            assert z.read("aogami/"+shadow)==shade
            with Image.open(BytesIO(shade)) as p:
                check(p,192 if turn else 896,"turn_shadow" if turn else "hd_shadow",tag)
        if turn:continue
        with Image.open(r/"Field/aogami"/path) as img,Image.open(r/"Shadows/aogami"/shadow) as sh:
            field=check(img,164,"field",tag)
            shade=check(sh,192,"shadow",tag)
            if idle:fingerprints["pose"].add(hashlib.sha256(img.tobytes()).hexdigest())
            for x,y in ground[tag]:
                contacts.append(at(shade,x,y,1472))
                bodies.append(at(field,x,y,896))
assert alpha_count==1760
assert len(fingerprints["turn"])==96 and len(fingerprints["pose"])==8
assert len(contacts)==len(bodies)==8*json.loads((read/"aogami.bounds.json").read_text())["supportSamples"]
result={"png_cells":alpha_count,"layers":dict(items),"minimum_clearance_px":margins,
        "hd_alpha_identical":616,"hd_shadows_identical":104,"spreadsheet_rows":len(rows),
        "contact_positions":len(contacts),"support_shadow_alpha_min":min(contacts),
        "support_body_alpha_min":min(bodies),"missing_shadow_probes":contacts.count(0),
        "missing_body_probes":bodies.count(0),"distinct_turn_masks":96,"distinct_base_images":8}
print(json.dumps(result,indent=2))
assert min(contacts)>127 and min(bodies)>0
(dest/"output/raster.json").write_text(json.dumps(result,indent=2)+"\n")
