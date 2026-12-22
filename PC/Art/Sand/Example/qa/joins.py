"""Check for disconnected geometry in every sampled pose, including the blink.
Intersecting closed solids are valid; an isolated, fully contained mesh is harmless.
"""
import sys,math,json
from pathlib import Path
import numpy as np
from mathutils.bvhtree import BVHTree
from mathutils import Vector
sys.path.insert(0,str(Path(__file__).resolve().parent))
from inspect_geometry import stream
where=Path(sys.argv[-1])
key="aogami"
T,v,t,F=stream(where/(key+'.ink3'))
names=json.loads((where/(key+'.json')).read_text())['parts']
starts=np.cumsum([0]+list(T[:,0].astype(int)));idx=np.repeat(T[:,2],T[:,0])
ts=np.cumsum([0]+list(T[:,1].astype(int)))
faces=[(t[ts[i]:ts[i+1]]-starts[i]).tolist() for i in range(len(T))]
fail={}
for f,M in enumerate(F):
    p=np.einsum('ijk,ik->ij',M[idx,:,:3],v)+M[idx,:,3]
    pieces=[p[starts[i]:starts[i+1]] for i in range(len(T))]
    lo,hi=[np.array([fn(s,0) for s in pieces]) for fn in [np.min,np.max]]
    cand=(lo[:,None,:]<=hi[None,:,:]).all(-1)
    cand=cand&cand.T
    cache={}
    def tree(i):
        if i not in cache:cache[i]=BVHTree.FromPolygons(pieces[i].tolist(),faces[i],all_triangles=True)
        return cache[i]
    linked={0};stack=[0];pending=set(range(1,len(T)))
    while stack:
        i=stack.pop()
        for j in sorted(pending.intersection(np.where(cand[i])[0].tolist())):
            if not tree(i).overlap(tree(j)):continue
            pending.remove(j)
            linked.add(j);stack.append(j)
    for j in sorted(pending):
        inside=False
        for i in linked.intersection(np.where(cand[j])[0].tolist()):
            pt=Vector(pieces[j][0]);at,N,face,dt=tree(i).find_nearest(pt)
            if N.dot(pt-at)<=0:
                inside=True;break
        if not inside:
            fail.setdefault(str(names[j]),[]).append(f)
print('Disconnected',fail)
(where/'joins.json').write_text(json.dumps(dict(frames=len(F),parts=len(T),disconnected=fail),indent=2))
if fail:raise RuntimeError("check disconnected meshes")
