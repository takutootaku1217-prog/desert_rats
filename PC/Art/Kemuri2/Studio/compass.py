#!/usr/bin/env python3
"""Render all eight C directions and isolate every pair of plumes in-engine.
python Studio/compass.py /tmp/new --lab Lab [--sw /tmp/completed/banks]
python Studio/compass.py Checks/Compass --read-only
The 2.48 GiB scratch RGBA dump is consumed only after each direction.
"""
from pathlib import Path
import argparse, json, csv, os, subprocess, sys, datetime, shutil, gzip

NAMES="N NE E SE S SW W NW".split()
HERE=Path(__file__).resolve().parent

def sample(out,i,lab,sw):
    dst=out/NAMES[i]
    dst.mkdir()
    print(datetime.datetime.now(datetime.timezone.utc).isoformat(),NAMES[i],flush=True)
    if i==5 and sw:
        for name in ("banks.json","banks.tsv","Overlap.json","Overlap.csv","Arcs.json","Arcs.csv"):
            shutil.copyfile(sw/name,dst/name)
    else:
        args=[os.getenv("GODOT","godot"),"--audio-driver","Dummy","--path",str(lab.resolve()),"--rendering-method",
              "gl_compatibility","--disable-vsync","--quit-after","2000","--","--trace","banks","--heading",
              str(i),"--dest",str(dst.resolve())]
        with (dst/"Console.log").open("w") as f:
            subprocess.run(args,stdout=f,stderr=subprocess.STDOUT,check=True)
        bad=[q for q in (dst/"Console.log").read_text().splitlines() if "ERROR" in q]
        if bad:raise RuntimeError(bad[:5])
        with (dst/"Summary.log").open("w") as f:
            step=subprocess.run([sys.executable,str(HERE/"read_trace.py"),str(dst),"banks"],stdout=f,stderr=subprocess.STDOUT)
            if step.returncode and not (dst/"Overlap.json").exists():
                raise RuntimeError("Incomplete scan "+str(dst))
            if i==5:
                subprocess.run([sys.executable,str(HERE/"circulation.py"),str(dst)],stdout=f,check=True)
        if step.returncode:
            print("Inspect alerts:",dst)
        if not (dst/"Overlap.csv").exists():
            raise RuntimeError("No contour record")
        (dst/"banks.rgba").unlink()
    for name in ("banks.tsv","Overlap.csv"):
        src=dst/name
        with (dst/(name+".gz")).open("xb") as f:
            f.write(gzip.compress(src.read_bytes(),mtime=0))
        src.unlink()

def summary(out,readonly=False):
    rows=[]
    for i,name in enumerate(NAMES):
        src=out/name
        info=json.loads((src/"Overlap.json").read_text())
        state=json.loads((src/"banks.json").read_text())
        assert state["start_heading"]==i and not state["failures"] and state["trace"]=="banks"
        assert info["reads"]==720 and info["rate_hz"]==120 and info["engine_errors"]==0
        with gzip.open(src/"Overlap.csv.gz","rt") as file:
            steps=list(csv.DictReader(file))
        with gzip.open(src/"banks.tsv.gz","rt") as file:
            assert len(list(csv.DictReader(file,delimiter="\t")))==2160
        for chan in info["channels"]:
            r=[x for x in steps if x["lane"]==chan["site"]]
            assert len(r)==720 and all(int(x["frame"])==j for j,x in enumerate(r))
            peaks=[max(float(q[a]) for q in r) for a in ("areaA","areaB")]
            both=sum(int(q["simultaneous"]) for q in r)
            assert both==chan["contact_frames"]
            gaps=sum(max(float(q["areaA"])/peaks[0],float(q["areaB"])/peaks[1])<=.05 for q in r)
            assert gaps==len(chan["intervals_missing"])
            swaps=chan["handover_frames"]
            overlap=[float(r[j]["mutual"]) for j in swaps]
            rows.append(dict(view=name,lane=chan["site"],frames=len(r),dominance_changes=len(swaps),
                min_contact_alpha_px=round(min(overlap),3) if overlap else 0,
                warnings=len(chan["bad_handover"]),no_signal=gaps,
                contact=both,contact_pct=round(100.*both/len(r),2),clipped_px=chan["edge_pixels"],
                max_relative_delta=chan["max_weighted_step_pct"],
                low_support=chan["support_sum"]["min"],median_support=chan["support_sum"]["median"]))
    if not readonly:
        with (out/"Compass.csv").open("x",newline="") as f:
            w=csv.DictWriter(f,fieldnames=rows[0].keys())
            w.writeheader()
            w.writerows(rows)
    else:
        with (out/"Compass.csv").open() as f:
            check=list(csv.DictReader(f))
        assert all({k:str(v) for k,v in row.items()}==match for row,match in zip(rows,check)) and len(check)==len(rows)
    for k in ("dominance_changes","warnings","no_signal","clipped_px","contact","frames"):
        print(k,sum(r[k] for r in rows))
    alerts=[row for row in rows if row["warnings"] or row["no_signal"] or row["clipped_px"] or row["dominance_changes"]<2]
    if alerts:
        for alert in alerts:print(alert)
        sys.exit(3)

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("folder",type=Path)
    p.add_argument("--lab",type=Path,default=HERE.parent/"Lab")
    p.add_argument("--sw",type=Path)
    p.add_argument("--read-only",action="store_true")
    a=p.parse_args()
    if not a.read_only:
        a.folder.mkdir(parents=True)
        for index in range(8):
            sample(a.folder,index,a.lab,a.sw)
    summary(a.folder,a.read_only)
