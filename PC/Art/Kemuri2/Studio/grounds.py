"""Collect the read-only terrain renderer for the optional walking camera.
    python3 grounds.py /clone/PC/Hakobune /output/Lab
No home-game controller, combat code, autoload, NPC or save service is copied.
"""
import argparse,hashlib
from pathlib import Path
NAMES='terrain terrain_atlas passes pass_art landmark_trails cart_tracks jade_dressing'.split()
PICS='jade_bones jade_garden jade_gorge relic'.split()
TREES='fir granite moss oak'.split()
def gather(src,lab):
    r=src/'scenes'/'roam'
    s=r.parent/'valley'/'art'
    b=lab/'Banks'
    b.mkdir(parents=True,exist_ok=True)
    (lab/'Art').mkdir(exist_ok=True)
    log=[]
    def note(p,data,to):
        old=p.read_bytes()
        target=lab/to
        # Avoid touching any of the artwork of a reference build.
        if target.exists() and target.read_bytes()!=data:
            raise ValueError('use a new directory to refresh '+str(target))
        if not target.exists():target.write_bytes(data)
        log.append((p.relative_to(src).as_posix(),hashlib.sha256(old).hexdigest(),to,hashlib.sha256(data).hexdigest()))
    for name,link in [('grove','grove'),('valley','Jade')]:
        p=s/(name+'.webp')
        note(p,p.read_bytes(),'Art/'+link+'.webp')
    for n in PICS+TREES:
        p=(r if n in PICS else s)/(n+'.png')
        note(p,p.read_bytes(),'Banks/'+p.name)
    for n in NAMES:
        p=r/(n+'.gd')
        data=p.read_text(encoding='utf8')
        if n=='terrain':
            # Leave terrain lookups, the actual surface, road code and
            # rendering intact. This removes the encounter preload plus
            # three combat-only methods from this temporary copy.
            data=data[:data.index('# Rock cover is local')] + data[data.index('func original_habitat'):]
        for name,link in [('grove','grove'),('valley','Jade')]:
            data=data.replace('../valley/art/'+name+'.webp','res://Art/'+link+'.webp')
        data=data.replace('../valley/art/','')
        note(p,data.encode('utf8'),'Banks/'+p.name)
    (b/'Sources.tsv').write_text('PC/Hakobune\tsha256\tLab\tsha256\n'+''.join('\t'.join(row)+'\n' for row in log),encoding='utf8')
if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('source',type=Path)
    ap.add_argument('lab',type=Path)
    o=ap.parse_args()
    if o.source.resolve()==o.lab.resolve():raise SystemExit('Independent Lab required')
    gather(o.source,o.lab)
