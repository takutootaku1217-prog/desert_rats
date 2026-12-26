#!/usr/bin/env python3
"""Pool completed Performance runs from Flow/Bench.gd. Only Python stdlib.
  python performance.py OUT_DIR Session1 Session2 Session3
Keeps the per-sample source, reports the central run for a table row, and
preserves both the range of run rates and a pooled rate without cherry picking.
"""
import argparse
import csv
import gzip
import itertools
import json
import math
from pathlib import Path
from statistics import median

FIELDS = ["method","action","count","zoom"]
COUNT = ["1","10","30","60"]
ACTIONS = ["idle","move"]
SCALES = ["1.0","0.5"]
METHODS = ["OldC","OldDirect","A","B","C","Light"]
REQUIRED = set(itertools.product(METHODS,ACTIONS,COUNT,SCALES)) | {("Floor",m,"0","1.0") for m in ACTIONS}
COLS = ["method","action","count","zoom","sessions","n_all","fps_pooled","fps_low","fps_high",
        "median_run","fps","mean_ms","p50_ms","p95_ms","p99_ms","max_ms","script_ms","render_cpu_ms",
        "render_device_ms","calls","texture_mib","sheets_mib","static_mib","puffs","over60_pct","over30_pct",
        "first_ms","multimesh","read_delta"]

def key(line):
    return tuple(line[x] for x in FIELDS)

def read(path):
    src=path/"Samples.csv"
    return src.open() if src.exists() else gzip.open(path/"Samples.csv.gz", "rt")

def parse(src,require_all=True):
    m=json.loads((src/"Machine.json").read_text())
    assert m["errors"]==[] and m["limit"]==0 and not m["raw_frames"]
    assert m["pixel_size"]=="(1280.0, 720.0)" and m["driver"]!="headless"
    with (src/"Runs.csv").open() as f:
        data=list(csv.DictReader(f))
    runs={key(x):x for x in data}
    assert len(data)==len(runs)
    if require_all:assert set(runs)==REQUIRED, (REQUIRED-set(runs),set(runs)-REQUIRED)
    n=m["frame_count"]
    grouped={k:[] for k in runs}
    with read(src) as f:
        for item in csv.DictReader(f):
            group=grouped[key(item)]
            assert int(item["index"])==len(group)
            assert int(item["seen"])==int(item["count"])
            group.append(int(item["usec"]))
    for k,dt in grouped.items():
        assert len(dt)==n and min(dt)>0
        line=runs[k]
        assert int(line["n"])==n and int(line["read_delta"])==0
        assert abs(float(line["fps"])-1e6*n/sum(dt))<.00011
        assert abs(float(line["mean_ms"])-sum(dt)*.001/n)<.00011
        assert abs(float(line["p50_ms"])-median(dt)*.001)<.00011
        for p in (95,99):
            assert abs(float(line["p%d_ms"%p])-sorted(dt)[math.ceil(p*n/100.)-1]*.001)<.00011
        for h in (30,60):
            assert sum(t*h>1000000 for t in dt)==int(line["over%d"%h])
        line["wall"]=sum(dt)
        line["source"]=src.name
    return m,runs

def report(dest,inputs,require_all=True):
    tests=[parse(src,require_all) for src in inputs]
    names=set(s.name for s in inputs)
    assert len(names)==len(inputs) and len(inputs)%2==1, "Use one or an odd number of uniquely named sessions."
    first,groups=tests[0]
    for hw,values in tests:
        assert set(groups)==set(values)
        fixed="device engine render driver processor pixel_size vsync timer_queries warmup frame_count animation_step debug"
        assert all(hw[p]==first[p] for p in fixed.split())
    print("validated",len(groups),"conditions x",len(tests),"sessions")
    dest.mkdir(exist_ok=False,parents=True)
    captured=[]
    with (dest/"Cost.csv").open("x",newline="") as f:
        csvout=csv.DictWriter(f,COLS)
        csvout.writeheader()
        for k in groups:
            batch=sorted([values[k] for _,values in tests],key=lambda d:float(d["fps"]))
            rep=batch[len(batch)//2]
            frames=sum(int(x["n"]) for x in batch)
            pooled=1e6*frames/sum(x["wall"] for x in batch)
            combined={column:rep[column] for column in COLS if column in rep}
            combined.update(dict(sessions=len(batch),n_all=frames,median_run=rep["source"],
                                 fps_pooled=round(pooled,4),fps_low=batch[0]["fps"],fps_high=batch[-1]["fps"]))
            for p in ("texture","sheets","static"):
                combined[p+"_mib"]=round(int(rep[p+"_bytes"])/1048576,3)
            for p in ("over60","over30"):
                combined[p+"_pct"]=round(float(rep[p])*100/int(rep["n"]),3)
            csvout.writerow(combined)
            captured.append(combined)
    idx={key(x):x for x in captured}
    if not require_all:
        if first.get("stage")=="interactive":screens(dest,idx,len(tests))
        return
    code_names={"OldC":"旧 C","OldDirect":"旧 C 個別","A":"A  粒子主体","B":"B  シェーダー主体",
                "C":"改良 C","Light":"改良 C 軽量"}
    def t(v):
        return "%.1f"%float(v)
    with (dest/"Tables.md").open("x",encoding="utf-8") as doc:
        def out(msg=""):
            print(msg,file=doc)
        out("# 31　複数表示の計測")
        out()
        out("同じ背景、同じ並び、同じ時刻列で測定。表は各条件で "+str(len(tests))+" 回のうち平均 FPS が中央値になる試行を選びました。"
            "列ごとの最良値は選んでいません。各回の平均値の範囲と全フレーム通算は [Cost.csv](Cost.csv) を参照してください。")
        out()
        out("計測機は "+first["distribution"]+"、"+first["device"]+"、Godot "+first["engine"]+"。解像度 1280 × 720、"
            "ウォームアップ "+str(first["warmup"])+" フレーム、その後の "+str(first["frame_count"])+" フレームを集計しました。")
        out()
        out("左の4列は平均 FPS、右の3列は60体時のフレーム時間の平均・95百分位と、平均描画コール数です。")
        for i,a in enumerate(ACTIONS):
            for z in SCALES:
                out()
                out("## "+("待機" if i==0 else "移動")+"　"+("等倍" if z=="1.0" else "0.5 倍"))
                out()
                out("| 描画 | 1体 | 10体 | 30体 | 60体 | 平均 ms | p95 ms | 描画回数 |")
                out("|:--|--:|--:|--:|--:|--:|--:|--:|")
                for mode in METHODS:
                    rows=[idx[(mode,a,n,z)] for n in COUNT]
                    row=rows[-1]
                    vals=[t(x["fps"]) for x in rows]+[t(row[k]) for k in ("mean_ms","p95_ms","calls")]
                    out("| "+code_names[mode]+" | "+" | ".join(vals)+" |")
        out()
        out("背景のみの対照は待機の計測時が "+t(idx[("Floor","idle","0","1.0")]["fps"])+" FPS、"
            "移動の計測時が "+t(idx[("Floor","move","0","1.0")]["fps"])+" FPS。画面全体の時間を使うため、"
            "背景の時間は差し引いていません。")
        out()
        out("旧 C は10体以上で従来の一括描画を使います。「旧 C 個別」は旧版と改良版の両方で1体ずつ描く場合の対照です。"
            "軽量は待機と移動向け。改良 C と比べて補間と微細な変形を簡略化し、補助粒子を減らしています。"
            "姿勢間の受け渡し、攻撃などでは個別描画に戻ります。")

def screens(dest,idx,n):
    labels={"Pair":"V　新旧","Set":"T　3方式","Wheel":"G　8方向","Crossing":"B　煙の交代",
        "WoodsOld":"森　旧 C","Woods":"森　改良 C","RiverOld":"河原　旧 C",
        "River":"河原　改良 C","RiverDuo":"河原　左右同時"}
    size={"Pair":[160,388],"Set":[160,288],"Wheel":[160,181],"Crossing":[399]}
    slots={"Pair":2,"Set":3,"Wheel":8,"Crossing":3,"RiverDuo":2}
    ordered=[]
    for name in labels:
        for width in size.get(name,[80,160,320,480]):
            ordered.append((name,"idle",str(slots.get(name,1)),f"{width/160:.5f}"))
    assert set(idx)==set(ordered)
    with (dest/"Screens.md").open("x",encoding="utf8") as f:
        def show(x=""):
            print(x,file=f)
        show("# 31　操作部と背景を含む画面の計測")
        show()
        show("観察室と野外で待機するときの平均 FPS です。時間はミリ秒、テクスチャは MiB。"
             "下の表は各条件を "+str(n)+" 回測り、平均 FPS が中央だった試行の各値を載せています。"
             "測定中はカメラを固定し、操作部を表示しました。野外では水面なども更新されます。")
        show()
        show("コマ幅は透明余白を含む個体の基準サイズです。煙の交代画面には主表示のほかに単独の煙を2本表示します。"
             "全画面の値なので、1体の描画にかかる時間は切り出せません。")
        show()
        show("| 画面 | コマ幅 px | FPS | 平均 ms | p95 ms | 1フレームの描画回数 | テクスチャ |")
        show("|---|---:|---:|---:|---:|---:|---:|")
        for key in ordered:
            row=idx[key]
            values=[labels[row["method"]],str(round(160*float(row["zoom"])))]
            values += ["%.1f"%float(row[x]) for x in ("fps","mean_ms","p95_ms","calls","texture_mib")]
            show("| "+" | ".join(values)+" |")
        show()
        show("拡大時には地形の表示範囲が狭くなります。画面ごとの要素数が異なるので、"
             "個体数だけを変えた比較は[背景固定の測定](../Performance/Tables.md)を参照してください。")

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("dest",type=Path)
    parser.add_argument("sessions",type=Path,nargs="+")
    parser.add_argument("--subset",action="store_true")
    args=parser.parse_args()
    report(args.dest,args.sessions,not args.subset)
