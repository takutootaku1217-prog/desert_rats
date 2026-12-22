"""Original mesh labels -> art-direction masks and bind-space grain coordinates.
The planes, bones and motion samples in the Blender export are never altered.
"""
import numpy as np, sys, json, math
from pathlib import Path
from collections import Counter
from marks import layout
# Coarse groups map to different brushes, and each has independent edge weights.
names=["body","plate","horn","quill","claw","socket","iris","glint","pupil","fur","bib","velvet","pale","crease","mark","toe","stem"]
def group(k,label,p):
    if 'catchlight' in label or 'sun fleck' in label:return 'glint'
    if 'saffron iris' in label:return 'iris'
    if 'pupil' in label or 'vertical slit' in label:return 'pupil'
    if 'curved nail' in label:return 'claw'
    if label.startswith('orbit ') or 'lid'==label or 'point of kohl' in label:return 'socket'
    if p in ['nostril','coal'] or 'mouth' in label:return 'crease'
    if label.startswith(('nose','whisker','dimple','glaze','brow • ink')):return 'mark'
    if label.startswith(('pinna','inner','ear','fold')):return 'velvet'
    if label.startswith(('head •','bridge','cheek','jaw','brow • light','chin','whisk')):return 'pale'
    return 'fur'
def norm(u):
    return u/max(1e-8,np.linalg.norm(u))
def make(root,key,dest):
    info=json.loads((root/(key+'.json')).read_text())
    pal=[l.split()[0] for l in Path(__file__).with_name('pigment.txt').read_text().splitlines() if l and not l.startswith('#')]
    with (root/(key+'.ink3')).open("rb") as f:
        version,joints,n,vc,tc,nf=np.fromfile(f,np.uint32,6)
        table=np.fromfile(f,np.uint32,n*4).reshape(-1,4)
        coord=np.fromfile(f,np.float32,vc*6).reshape(-1,6).astype(float)
    assert len(info['parts'])==n and nf==65
    tally=Counter()
    with (dest/(key+'.strokes')).open('w') as out:
        out.write(f"{1} {n}\n")
        offset=0
        for i,(nv,nt,bone,mat) in enumerate(table):
            model=coord[offset:offset+nv,:3];offset+=nv
            label=info['parts'][i].lower()
            role=group(key,label,pal[mat])
            tally[role]+=1
            center=(model.max(0)+model.min(0))*.5
            m=model-center
            # Long axis and tip for hair tufts, claws and a single brushstroke on each bone.
            evals,evecs=np.linalg.eigh(m.T@m)
            d=evecs[:,-1]
            if d[np.argmax(abs(d))]<0:d=-d
            if role in ('quill','claw'):
                if role=='quill' and np.dot(d,[center[0]*.005,.62,1])<0:d=-d
                if role=='claw' and d[1]>0:d=-d
            if role=='fur':
                side=np.sign(center[0])
                if label.startswith(('mane','brush','crest','lance','tuft','ruff')) and d[1]+.21*d[2]<0:d=-d
                if 'haunch' in label or 'hindquarters' in label:d=norm(np.array([.15*side,.75,-.72]))
                if 'body' in label or 'flank' in label:d=norm(np.array([.21*side,1.,-.38]))
            if role=='velvet':d=norm(np.array([np.sign(center[0])*.63,.858,1.]))
            if role=='pale' and key!='togera':d=norm(np.array([np.sign(center[0])*.15,1.,.36]))
            if role=='bib' and d[1]+.4*d[2]<0:d=-d
            if role=='plate':d=norm(d*.42+np.array([np.sign(center[0])*.25,.65,.23]))
            e=norm(np.cross(d,([1,0,0] if abs(d[0])<.91 else [0,0,1])))
            f=norm(np.cross(d,e))
            range3=np.maximum(1.,np.max(abs(m@np.stack([d,e,f]).T),axis=0))
            splashes=layout(key,label,role,model,center,coord[offset-nv:offset,3:6],d,range3,i)
            out.write(str(names.index(role))+" "+" ".join(f"{float(v):.6f}" for a in [center,d,e,f,range3] for v in a)+"\n")
            out.write(f"{len(splashes)}\n")
            for stroke in splashes:
                out.write(str(stroke[0])+' '+" ".join(f"{float(v):.5f}" for v in stroke[1:])+"\n")
        print(key,n,dict(tally))
if __name__=='__main__':
    dest=Path(sys.argv[2]);dest.mkdir(exist_ok=True,parents=True)
    for key in ['aogami']:make(Path(sys.argv[1]),key,dest)
