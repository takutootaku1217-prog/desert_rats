#!/usr/bin/env python3
"""Verify decoded 30 Hz pictures and the camera's own cues, using ffmpeg.
python Studio/audit_movies.py Media Checks/Cues > /tmp/films.json
python Studio/audit_movies.py /tmp/new-movies > /tmp/films.json
Use the raw TSV or a gzip copy. No video is transformed by this check.
"""
from collections import Counter
from pathlib import Path
import argparse, csv, gzip, hashlib, itertools, json, subprocess

TITLES = {"Match":719, "Three":590, "Rose":764, "Banks":1200,
          "Pieces":330, "Twin":540, "Field":900}
ACTIONS = {"idle":162, "move":71, "brake":32, "attack":55,
           "hit":31, "vanish":54, "form":59}
FULL = sum(ACTIONS.values())

def require(ok, *note):
    if not ok:
        raise ValueError(note)

def lines(base, title):
    src = base/(title+".tsv")
    with (src.open(encoding="utf8") if src.exists() else
          gzip.open(str(src)+".gz","rt",encoding="utf8")) as f:
        return list(csv.DictReader(f,delimiter="\t"))

def movie(path, tc, expected):
    cmd=["ffprobe","-v","error","-select_streams","v:0","-show_entries",
         "stream=width,height,codec_name,pix_fmt,avg_frame_rate,duration,color_space:frame=best_effort_timestamp_time",
         "-of","json",str(path)]
    clip=json.loads(subprocess.check_output(cmd))
    s=clip["streams"][0]
    require((s["width"],s["height"],s["codec_name"],s["pix_fmt"],s["color_space"],s["avg_frame_rate"])==
            (1280,720,"h264","yuv420p","bt709","30/1"),path,s)
    require(abs(float(s["duration"])-expected/30)<.00001,path,s)
    require(len(clip["frames"])==len(tc)==expected,path,len(clip["frames"]),len(tc))
    for n,(frm,step) in enumerate(zip(clip["frames"],tc)):
        require(n==int(step["index"]) and abs(float(step["seconds"])-n/30)<.0001,path,n)
        require(abs(float(frm["best_effort_timestamp_time"])-n/30)<.00001,path,n)
        require(0.<=float(step["phase"])<=1. and int(step["heading"]) in range(8),path,n,"pose")
        require(float(step["speed"])==(.25 if path.stem=="Banks" else 1.),path,n,"speed")
    # A second, strict decode. Count distinct pictures in the stage only,
    # excluding the advancing bottom timeline and the title.
    output=subprocess.check_output(["ffmpeg","-nostdin","-loglevel","error","-xerror","-threads","2",
                   "-i",str(path),"-vf","crop=1280:448:0:120","-f","framemd5","-"])
    hashes=[x.split(b",")[-1].strip() for x in output.splitlines() if x and not x.startswith(b"#")]
    require(len(hashes)==expected and len(set(hashes))>expected*.80,path,"missing frames")
    return {"sha256":hashlib.sha256(path.read_bytes()).hexdigest(),
            "bytes":path.stat().st_size,"decoded":expected,"unique_decoded_stage":len(set(hashes)),
            "stream":s}

def audit(movies,cues):
    timeline={}
    report={}
    for key,n in TITLES.items():
        timeline[key]=t=lines(cues,key)
        report[key]=movie(movies/(key+".mp4"),t,n)
    state=lambda item:tuple(item[k] for k in "index seconds pose phase heading clock zoom speed".split())
    for key,view,people in [("Match",0,2),("Three",1,3),("Rose",2,8)]:
        initial=timeline[key][:FULL]
        require(Counter(x["pose"] for x in initial)==ACTIONS,key,"actions")
        require(all(int(x["screen"])==view and int(x["visible"]) in [0,people] for x in initial),key,"synchrony")
        require([state(x) for x in initial]==[state(x) for x in timeline["Match"][:FULL]],key,"clocks")
    require({int(x["heading"]) for x in timeline["Rose"][-240:]}==set(range(8)),"turns")
    for key in ("Field","Twin"):
        t=timeline[key]
        require({int(x["zoom"]) for x in t}==set(range(4)) and all(int(x["screen"])==5 for x in t),key,"camera")
        require({x["pose"] for x in t}=={"idle","move","brake"},key,"actions")
    require(all(x["screen"]=="7" and int(x["visible"])==8 for x in timeline["Pieces"]),"parts")
    swaps=[]
    for (part,title),g in itertools.groupby(timeline["Banks"],key=lambda x:(x["site"],x["caption"])):
        g=list(g)
        strength=[(float(x["gate_a"]),float(x["gate_b"])) for x in g]
        require(min(max(pair) for pair in strength)>.5,part,"handover")
        swap=[float(g[i]["seconds"]) for i in range(1,len(g)) if
              strength[i-1][0]>=strength[i-1][1] and strength[i][0]<strength[i][1]]
        require(len(swap)==1,part,"A to B")
        swaps.append(dict(site=part,seconds=swap[0],from_sec=float(g[0]["seconds"]),
                          both_gates_above_1_percent=sum(min(pair)>.01 for pair in strength),
                          frames=len(g),min_dominant_gate=min(max(pair) for pair in strength)))
    require([s["site"] for s in swaps]==["crown","mantle","wake","crown"],"body parts")
    return {"films":report,"frames":sum(TITLES.values()),"action_frames_in_phase":FULL,
            "smoke_A_to_B_in_Banks":swaps}

if __name__=="__main__":
    p=argparse.ArgumentParser()
    p.add_argument("movie_dir",type=Path)
    p.add_argument("cues",type=Path,nargs="?")
    a=p.parse_args()
    print(json.dumps(audit(a.movie_dir,a.cues or a.movie_dir),ensure_ascii=False,indent=2))
