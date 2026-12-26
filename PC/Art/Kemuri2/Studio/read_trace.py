"""Render readback QA, no resampling or editing. Uses the alpha of Godot's
viewport. A small or diffuse wisp may occupy much less than one opaque pixel.
"""
import csv, sys, json, math, argparse
from pathlib import Path
import numpy as np
NAMES=['crown','mantle','wake']
def read_frame(folder,kind):
    meta=json.loads((folder/(kind+'.json')).read_text())
    times=list(csv.DictReader((folder/(kind+'.tsv')).open(),delimiter='\t'))
    n=meta['frames']
    h=720 if kind=='banks' else 332
    assert len(times)==(3*n if kind=='banks' else n)
    f=folder/(kind+'.rgba')
    assert f.stat().st_size==n*1280*h*4
    return times,np.memmap(f,'u1','r',shape=(n,h,1280,4)),meta

def dump(path,rows):
    with open(path,'w',newline='') as fd:
        c=csv.DictWriter(fd,fieldnames=list(rows[0].keys()))
        c.writeheader()
        c.writerows(rows)

def stats(v):
    return {k:round(float(q),5) for k,q in zip(['min','median','max'],(v.min(),np.median(v),v.max()))}

def edges(a):
    return int(np.count_nonzero(a[:,[0,-1],:]>=32)+np.count_nonzero(a[:,:,[0,-1]]>=32))

def mass(a):return a.sum((1,2),dtype=np.int64)/255.
def change(a):
    # Mean absolute change in alpha, normalized by the union of both masks.
    # Pair each frame with the preceding one, in bounded blocks.
    d=np.zeros(len(a))
    for j in range(1,len(a),48):
        q=a[j:j+48]
        p=a[j-1:j-1+len(q)]
        union=np.maximum(q,p).sum((1,2)).clip(1)
        dx=np.abs(q.astype(np.int16)-p).sum((1,2))
        d[j:j+len(q)]=dx/union
    return d*100.

def banks(folder:Path):
    times,x,note=read_frame(folder,'banks')
    n=len(x)
    a=x.reshape(n,3,240,4,320,4).transpose(0,1,3,2,4,5)
    report=dict(reads=n,rate_hz=120,engine_errors=note["failures"],channels=[],warnings=[])
    track=[]
    for k,label in enumerate(NAMES):
        rows=times[k::3]
        ts=np.array([float(r['t']) for r in rows])
        ps=np.array([[float(r[z]) for z in ['weightA','weightB']] for r in rows])
        # Use 8-bit alpha only. Neither particles nor eyes contribute.
        cols=[a[:,k,j,:,:,3].copy() for j in range(4)]
        err=sum(edges(col) for col in cols)
        m=np.stack([mass(col) for col in cols],axis=1)
        e=np.stack([change(col) for col in cols],axis=1)
        # At least 5% of the stronger reading of each bank. Disregard
        # stray nonzero pixels and compare the actual live curves.
        prop=m[:,:2]/m[:,:2].max(0).clip(min=1.)
        nonzero=prop>.05
        over=nonzero.all(axis=1)
        both=mass(np.minimum(cols[0],cols[1]))
        idx=np.flatnonzero(np.diff(np.r_[False,over,False]))
        spans=[]
        for start,stop in zip(idx[::2],idx[1::2]):
            spans.append(dict(first=int(start),end=int(stop),seconds=round((stop-start)/120.,5),
                  full=bool(start>0 and stop<n),spatial_overlap_peak=round(both[start:stop].max(),3)))
        # Test for dominance reversals, independent of absolute alpha.
        swap=np.flatnonzero(np.diff((prop[:,0]>prop[:,1]).astype('i'))!=0)+1
        rate=np.diff(ts)
        assert abs(np.mean(rate)-1./120.) < 1e-6
        depth=[int(i) for i in np.where(~nonzero.any(axis=1))[0]]
        bad=[int(i) for i in swap if not over[i] or both[i]<1.]
        result={'site':label,'support_A':stats(m[:,0]),'support_B':stats(m[:,1]),'support_sum':stats(m[:,2]),
         'phase_delta':stats(np.array([float(r['warp']) for r in rows])),
         'handover_frames':swap.tolist(),'bad_handover':bad,'windows':spans,
         'intervals_missing':depth,'contact_frames':int(over.sum()),'edge_pixels':err,
         'max_weighted_step_pct':round(float(e[:,2].max()),4),'worst_frame':int(np.argmax(e[:,2]))}
        if k==0:
            result.update(core_complete=stats(m[:,3]),max_heart_delta_pct=round(float(e[:,3].max()),6))
        if bad or depth or err or len(swap)<2:report['warnings'].append(label)
        report['channels'].append(result)
        for i,r in enumerate(rows):
            track.append(dict(t=round(ts[i],8),frame=i,lane=label,phaseA=r['A'],phaseB=r['B'],
            strengthA=r['weightA'],strengthB=r['weightB'],
            areaA=round(m[i,0],4),areaB=round(m[i,1],4),combined=round(m[i,2],4),
            mutual=round(both[i],4),simultaneous=int(over[i]),delta_pct=round(e[i,2],5)))
        print(label,'crossings',swap.tolist(),'bad',bad,'empty',len(depth),'overlaps',int(over.sum()),
              'coverage',stats(m[:,2]),'edges',err,'peak step %',round(float(e[:,2].max()),3))
    dump(folder/'Overlap.csv',track)
    (folder/'Overlap.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    return report

def turns(folder:Path):
    times,x,meta=read_frame(folder,'turns')
    report=dict(reads=len(x),rate_hz=60,engine_errors=meta["failures"],cases=[],warnings=[])
    rows=[]
    for k in range(4):
        s=160 if k<2 else 80
        variant='39efde5' if k%2==0 else 'C2'
        q=x[:,:,320*k:320*(k+1),:]
        a=q[:,:,:,3].copy()
        err=edges(a)
        m=mass(a);e=change(a)
        gold=(q[...,0]>215)&(q[...,1]>121)&(q[...,2]<130)&(a>192)
        pixels=gold.sum((1,2))
        mask=pixels>1
        y,g=np.ogrid[:a.shape[1],:a.shape[2]]
        ex=(gold*g).sum((1,2))/pixels.clip(1)
        ey=(gold*y).sum((1,2))/pixels.clip(1)
        if k%2==0:px,py,visible=ex,ey,mask
        d=np.hypot(ex-px,ey-py)
        paired=visible&mask
        for j,t in enumerate(times):
            rows.append(dict(t=t['t'],frame=j,bearing=t['bearing'],action=t['phase'],tile=s,mode=variant,
                    alpha_area=round(m[j],3),step_pct=round(e[j],4),gold=int(pixels[j]),
                    eye_distance_vs_original_px=round(d[j],4) if k%2 and paired[j] else ''))
        for tag in ['orbital','launch','reverse','interrupt']:
            if not any(r['phase']==tag for r in times):continue
            ix=np.array([k for k,v in enumerate(times) if v['phase']==tag])
            both=ix[paired[ix]]
            info=dict(mode=variant,size=s,phase=tag,edge_pixels=err,
                    samples=len(ix),area=stats(m[ix]),mean_step_pct=round(float(e[ix].mean()),4),
                    max_step_pct=round(float(e[ix].max()),4),peak_frame=int(ix[e[ix].argmax()]),
                    eye_p99_px=round(float(np.percentile(d[both],99)),5) if len(both)>0 else None)
            report['cases'].append(info)
            if err or m[ix].min()<.37*np.median(m[ix]) or e[ix].max()>79:report['warnings'].append((s,variant,tag))
            print(s,variant,tag,'avg/max',info['mean_step_pct'],info['max_step_pct'],'at',info['peak_frame'],'eye',info['eye_p99_px'],'edges',err)
    dump(folder/'TurnReport.csv',rows)
    (folder/'TurnReport.json').write_text(json.dumps(report,ensure_ascii=False,indent=2)+'\n')
    return report
if __name__=='__main__':
    ap=argparse.ArgumentParser(description=__doc__)
    ap.add_argument('folder',type=Path)
    ap.add_argument('name',choices=['banks','turns'])
    o=ap.parse_args()
    report=(banks if o.name=='banks' else turns)(o.folder)
    if report['warnings'] or report['engine_errors']:sys.exit(1)
