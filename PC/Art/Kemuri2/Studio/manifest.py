"""Audit binary and geometry sources. Runs in Python 3 with no DCC tools.
python3 manifest.py CHECKS.TSV [--parent ../Kemuri/Lab] [--land ../../Hakobune] [--rebuilt PATH/Current]
"""
import argparse
import csv
import hashlib
import json
from pathlib import Path
import zipfile

def digest(p):
    algo=hashlib.sha256()
    with p.open("rb") as f:
        for block in iter(lambda:f.read(1<<19), b""):algo.update(block)
    return algo.hexdigest()

def check(lab,out,stock,land,rebuilt):
    art=lab/"Art"
    flow=lab/"Current"
    catalog=json.loads((art/"Book.json").read_text())
    assert catalog["dirs"]=="N NE E SE S SW W NW".split()
    assert catalog["id"]==31 and catalog["anchor"]==[.5,628./896.]
    assert list(sorted(catalog["clips"]))=="attack brake form hit idle move pose vanish".split()
    assert sum(v["n"] for v in catalog["clips"].values())==145
    for k,clip in catalog["clips"].items():
        assert len(clip["keys"])==clip["n"]
        assert len(clip["eyes"])==8 and all(len(k)==clip["n"] for k in clip["eyes"])
    for z in ("art","map","dot","way"):
        with zipfile.ZipFile(art/(z+".zip")) as atlas:
            assert atlas.testzip() is None
    info=json.loads((flow/"Pages.json").read_text())
    assert sorted(info)==[n+str(d) for n in "FN" for d in range(8)]
    for key,data in info.items():
        w,h=data["size"]
        assert max(w,h)<=4096 and len(data["banks"])==6
        for x,y,u,v,a,b,bw,bh in data["banks"]:
            assert 0<=a<a+5*bw<=1.00001 and 0<=b<b+5*bh<=1.00001 and x<u and y<v
        with (flow/(key+".ink")).open("rb") as f:assert f.read(12)[8:]==b"WEBP"
    loom=json.loads((flow/"Weave.json").read_text())
    assert len(loom["tiles"])==1714 and max(loom["size"])<=4096
    assert not "[autoload]" in (lab/"project.godot").read_text().lower()
    rows=[]
    def record(kind,relative,other=None):
        path=lab/relative
        h=digest(path)
        if other is not None:assert digest(other)==h, relative
        rows.append((kind,str(relative).replace(chr(92),"/"),path.stat().st_size,h))
    if stock:
        for name in ["Art","Code"]:
            for src in sorted((stock/name).glob("*")):
                if src.is_file() and src.suffix not in (".otf",".import",".uid"):
                    record("39efde5",src.relative_to(stock),src)
        record("39efde5","Observatory.tscn",stock/"Observatory.tscn")
    if land:
        with (lab/"Banks/Sources.tsv").open() as f:
            for old,a,new,b in list(csv.reader(f,delimiter="\t"))[1:]:
                assert digest(land/old)==a
                record("field",new)
                assert rows[-1][-1]==b
    for p in sorted(flow.iterdir()):
        if p.is_file() and p.suffix in [".ink",".json",".png"]:
            record("rebuild" if rebuilt else "asset",p.relative_to(lab),rebuilt/p.name if rebuilt else None)
    for f in sorted((lab/"Code/Flow").glob("*")):
        if f.suffix in (".gd",".gdshader",".gdshaderinc"):record("code",f.relative_to(lab))
    for f in ["project.godot","Current.tscn","export_presets.cfg","Art/Serif.otf","Art/Sans.otf"]:
        record("lab",f)
    with out.open("x",newline="",encoding="utf8") as file:
        writer=csv.writer(file,delimiter="\t")
        writer.writerow(("source","lab_path","bytes","sha256"))
        writer.writerows(rows)
    for tag in sorted(set(r[0] for r in rows)):print(tag,len([r for r in rows if r[0]==tag]))
    print("31 MANIFEST",len(rows),"rows. PASS")

if __name__=="__main__":
    spec=argparse.ArgumentParser(description=__doc__)
    spec.add_argument("record",type=Path)
    spec.add_argument("--parent",type=Path)
    spec.add_argument("--land",type=Path)
    spec.add_argument("--rebuilt",type=Path)
    spec.add_argument("--lab",type=Path,default=Path(__file__).resolve().parent.parent/"Lab")
    args=spec.parse_args()
    if not __debug__:raise RuntimeError("Run without -O so assertions are enabled.")
    check(args.lab,args.record,args.parent,args.land,args.rebuilt)
