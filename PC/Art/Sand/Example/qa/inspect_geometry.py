"""Numerical regression checks on the read-back triangle stream, including pinned
toe vertices, all projected azimuths and the directional sun + contact shadows."""
from pathlib import Path
import numpy as np,json,sys,os
K=.564565552227082;H=.82538823616
def stream(path):
    with open(path,'rb') as fp:
        version,n,parts,vc,tc,times=np.fromfile(fp,np.uint32,6).tolist()
        assert version==8082026 and times==65
        table=np.fromfile(fp,np.uint32,parts*4).reshape(-1,4)
        vertices=np.fromfile(fp,np.float32,vc*6).reshape(vc,6)
        tri=np.fromfile(fp,np.uint32,tc*3).reshape(-1,3)
        frame=np.fromfile(fp,np.float32,n*times*12).reshape(times,n,3,4)
        assert np.isfinite(frame).all() and np.isfinite(vertices).all() and tri.max()<vc and fp.read()==b''
    return table,vertices[:,:3],tri,frame
def inspect(root,key):
    db=json.loads((root/(key+'.json')).read_text())
    table,v,t,F=stream(root/(key+'.ink3'))
    ids=np.repeat(table[:,2],table[:,0]);obj=np.repeat(np.arange(len(table)),table[:,0])
    names=db['nodes'];scale=db['scale'];dot=db['field']/896
    tracks={};history={};err=[];paws={};bad=[];ar=[];clips={}
    positions=[];supports=0;rests=0
    for i,name in enumerate(names):
        if name.endswith(' paw'):
            j=(ids==i)&(v[:,2]<.03)
            assert j.sum()>0,name
            paws[name]=(i,v[j].astype(float))
    for ix,(fr,M) in enumerate(zip(db['frames'],F)):
        pose=fr['clip']
        coords=np.einsum('ijk,ik->ij',M[ids,:,:3],v)+M[ids,:,3]
        rr=np.linalg.norm(coords[:,:2],axis=1);z=coords[:,2]
        low=float(z.min())
        if low<-.015:bad.append((ix,fr['clip'],fr['cell'],db['parts'][obj[z.argmin()]],round(low,4)))
        ar.append([low,448-rr.max(),628-(z*H+rr*K).max(),268+(z*H-rr*K).min(),736-(rr+z*.61).max(),1472*(1-628/896)-(rr*K+z*.238).max(),z.max()])
        clips.setdefault(pose,[]).append(dict(frame=fr['cell'],bottomZ=round(low,4),ground=round(fr['travel_readback']*scale,5)))
        assert abs(fr['travel_readback']-fr['travel'])<.002
        pins=0
        for name,(i,foot) in paws.items():
            meta=fr['feet'][name[:-4]]
            bound=meta['support']
            if not bound:
                history.pop(name,None)
                continue
            supports+=1;pins+=1
            now=foot@M[i,:,:3].T+M[i,:,3]
            now[:,1]-=fr['travel_readback']*scale
            err.append(abs(now[:,2]).max())
            if history.get(name,(None,))[0]==pose:
                delta=float(np.linalg.norm(history[name][1]-now,axis=1).max())
                tracks.setdefault(name,[]).append(delta)
            history[name]=(pose,now)
        if pins and abs(low)>.016:bad.append((ix,'support',pins,low))
        if pose=='act' and key=='aogami' and (pins<3 or abs(fr['travel_readback'])>.001):bad.append((ix,'scent'))
        rests+=pins>0
    ar=np.array(ar);mn=ar.min(0)
    # Close the walk cycle across 15 -> 00, adding one physical stride.
    for name,(i,foot) in paws.items():
        if all(db["frames"][j]["feet"][name[:-4]]["support"] for j in (1,16)):
            ends=[]
            for j in (16,1):
                M=F[j]
                now=foot@M[i,:,:3].T+M[i,:,3]
                now[:,1]-=(db["frames"][j]["travel_readback"]+(db['stride'] if j==1 else 0))*scale
                ends.append(now)
            tracks[name].append(float(np.linalg.norm(ends[0]-ends[1],axis=1).max()))
    slip=max(max(q) for q in tracks.values());worst=max(err)
    minspace=dict(zip(['left_or_right','top','bottom','shadow_R','shadow_B'],map(float,mn[1:-1].round(3))))
    if min(mn[1:4])*dot<1.9:bad.append(('body safety',ar.argmin(0).tolist()))
    if min(mn[4:6])<32:bad.append(('shadow safety',ar.argmin(0).tolist()))
    if slip>.01 or worst>.01:bad.append(('drift',slip,worst))
    moving=[j for j in range(len(names)) if not names[j].startswith('gaze')]
    rigidity=float(abs(np.linalg.det(F[:,moving,:,:3])-1).max())
    if rigidity>.0001:bad.append(('det',rigidity))
    result=dict(species=key,clips=clips,body_px=896,field_px=db['field'],poses=len(F),triangles=len(t),bones=len(names),minSpace=minspace,maxSupportDrift=float(slip),maxGroundError=float(worst),maxDriftInFieldPixels=slip*dot,rigidDetError=rigidity,maxShoulderGlidePx=max(f['maxoffset'] for f in db['frames'])*scale*dot,supportSamples=supports,pawsMeasured=len(paws),groundedFrames=rests,status='OK' if not bad else 'CHECK',problems=bad)
    print(key,'space',np.round(mn[1:6],2),'worstFrame',ar.argmin(0)[1:6],'drift',round(slip,6),'Z',round(worst,6),'contacts',supports,'problems',bad[:12])
    (root/(key+'.bounds.json')).write_text(json.dumps(result,indent=2))
    return not bad
if __name__=='__main__':
    checks=[inspect(Path(os.getenv('OUT','build')),k) for k in sys.argv[1:]]
    sys.exit(0 if len(checks)>0 and all(checks) else 1)
