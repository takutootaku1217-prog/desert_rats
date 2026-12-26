"""Measure the live support against a fixed ground pin in each heading.
Pillow reads the PNG alpha plane only. No artwork is written or changed.
"""
import argparse
import csv
import numpy as np
from pathlib import Path
from PIL import Image
from collections import defaultdict

def measure(files,limit):
    for f in files:
        with Image.open(f) as frame:
            alpha=np.asarray(frame.getchannel("A"))
        assert alpha.shape==(720,1280)
        cells=alpha.reshape(2,360,4,320).transpose(0,2,1,3).reshape(8,360,320)
        active=cells>=limit
        h=active.any(1)
        v=active.any(2)
        pts=np.stack([160-h.argmax(1),160-h[:,::-1].argmax(1),218-v.argmax(1),142-v[:,::-1].argmax(1)],axis=1)
        pts[~h.any(1)]=0
        yield pts

NAMES='N NE E SE S SW W NW'.split()
def reduce(path,out,limit):
    with (path/'Screen.tsv').open() as f:
        index=list(csv.DictReader(f,delimiter="\t"))
    data=defaultdict(list)
    for row,pts in zip(index,measure([path/t['file'] for t in index],limit)):
        data[(row['method'],row['pose'])].append(pts)
        data[(row['method'],'all')].append(pts)
    with out.open("x",newline="") as csvfile:
        w=csv.writer(csvfile)
        w.writerow("method,action,heading,n,threshold,left,right,above,below".split(","))
        for (m,a),q in data.items():
            spans=np.max(q,axis=0)
            for name,cell in zip(NAMES,spans):w.writerow([m,a,name,len(q),limit]+cell.tolist())
            if a=="all":
                print(m,len(q),"frames",spans.max(0),"lowest margins",np.array([160,160,218,142])-spans.max(0))
                for d,dim in zip(NAMES,spans):print(d,*dim)
if __name__=="__main__":
    s=argparse.ArgumentParser(description=__doc__)
    s.add_argument("folder",type=Path)
    s.add_argument("output",type=Path)
    s.add_argument("--threshold",type=int,default=48)
    opt=s.parse_args()
    reduce(opt.folder,opt.output,opt.threshold)
