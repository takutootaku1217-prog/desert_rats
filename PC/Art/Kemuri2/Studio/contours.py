"""Quantify actual viewport alpha and socket stability from the engine readback.
Uses NumPy for measurements only. Does not produce sprites or edit any images.
"""
import argparse,csv,sys,json
from pathlib import Path
import numpy as np
CODES='N NE E SE S SW W NW'.split()
def compare(path,series,log):
    rows=list(csv.DictReader((path/(series+'.tsv')).open(),delimiter='\t'))
    n=len(rows)
    two=series not in ['idle','tiny','smoke']
    variants=['A','B'] if series=='effects_ab' else ['39efde5','C2']
    H=360 if two else 180
    frames=np.memmap(path/'test.rgba',np.uint8,'r',shape=(n,4,H,4,320,4))
    assert (path/'test.rgba').stat().st_size==n*4*H*1280*4
    data=frames.transpose(0,1,3,2,4,5)
    # Disjoint 320 x 180/360 viewports. The two wide readbacks are phase locked.
    tab=[];fail=[]
    for i in range(8):
        r,c=divmod(i,4)
        eyes=[]
        for k in range(2):
            rgba=data[:,2*k+r,c]
            a=rgba[:,:,:,3].copy()
            vis=a>=96
            mass=a.sum((1,2),dtype=np.float64)/255.
            area=vis.sum((1,2))
            gold=(rgba[...,0]>215)&(rgba[...,1]>121)&(rgba[...,2]<130)&(a>=190)
            y,x=np.ogrid[:H,:320]
            n_gold=gold.sum((1,2))
            ex=(gold*x).sum((1,2))/n_gold.clip(1)
            ey=(gold*y).sum((1,2))/n_gold.clip(1)
            eyes.append((ex,ey,n_gold))
            def change(dt):
                # Symmetric difference normalized by union. Interior texture
                # animation does not contribute. The floor pin is fixed.
                diff=np.count_nonzero(vis[dt:]^vis[:-dt],axis=(1,2))
                union=np.count_nonzero(vis[dt:]|vis[:-dt],axis=(1,2))
                return diff/union.clip(1)
            h=change(1)
            slow=change(min(15,n-1))
            # Thickness and reach, with isolated sub-pixel fringe omitted.
            height=vis.sum(2)>=3;side=vis.sum(1)>=3
            top=np.argmax(height,axis=1)
            width=320-np.argmax(side,axis=1)-np.argmax(side[:,::-1],axis=1)
            topvalid=height.any(axis=1)
            sidevalid=side.any(axis=1)
            base=np.nonzero(area>0)[0]
            lo=np.min(area[base]) if base.size else 0
            side_hits=np.count_nonzero(vis[:,:,0]|vis[:,:,-1])
            vertical=np.count_nonzero(vis[:,0,:]|vis[:,-1,:])
            ticks=round(float(np.percentile(h,98)),5)
            table=dict(variant=variants[k],direction=CODES[i],frames=n,
               area_avg_px=round(float(np.mean(area)),2),area_low_px=int(lo),alpha_mean_px=round(float(mass.mean()),2),
               area_min_over_med=round(float(area.min()/max(1,np.median(area))),4),
               top_range_px=int(np.ptp(top[topvalid])) if topvalid.any() else 0,width_range_px=int(np.ptp(width[sidevalid])) if sidevalid.any() else 0,
               xor_1f_pct=round(float(h.mean()*100),3),xor_1f_p98_pct=round(float(ticks*100),3),
               xor_1f_max_pct=round(float(h.max()*100),3),worst_frame=int(np.argmax(h)+1),
               xor_15f_pct=round(float(slow.mean()*100),3),
               edge_pixels=int(side_hits+vertical),eyes_on=int(np.count_nonzero(n_gold)))
            tab.append(table)
            if series in ['idle','tiny','effects_ab','effects_old']:
                if area.min()<.50*np.median(area):fail.append(f'{k}/{i} coverage')
                if h.max()>.25:fail.append(f'{k}/{i} abrupt frame {h.max():.3f}')
                if (side_hits+vertical)>0:fail.append(f'{k}/{i} tile overlap')
            if series=='actions':
                if (side_hits+vertical)>0:fail.append(f'{k}/{i} tile overlap')
                for j,entry in enumerate(rows):
                    zero=(entry['action']=='vanish' and entry['unit']=='1.0000000') or (entry['action']=='form' and entry['index']=='0')
                    if zero and area[j]!=0:fail.append(f'{k}/{i} nonempty endpoint {j}')
                    if not zero and entry['action'] not in ('form','vanish') and not area[j]:fail.append(f'{k}/{i} missing {j}')
            if k==1:
                x0,y0,n0=eyes[0]
                both=(n_gold>2)&(n0>2)
                d=np.hypot(ex-x0,ey-y0)[both]
                table['paired_gold_frames']=int(len(d))
                table['gold_centroid_med_px']=round(float(np.median(d)),3) if len(d) else ''
                table['gold_centroid_p99_px']=round(float(np.percentile(d,99)),3) if len(d) else ''
    columns=list(tab[-1])
    with log.open('w',newline='') as f:
        sink=csv.DictWriter(f,fieldnames=columns);sink.writeheader();sink.writerows(tab)
    print(series,len(tab),'rows',len(fail),'fail',fail)
    for ver in variants:
        group=[z for z in tab if z['variant']==ver]
        print(ver,'avg', {s:round(float(np.mean([v[s] for v in group])),3) for s in ['area_avg_px','top_range_px','width_range_px','xor_1f_pct','xor_15f_pct']})
        if series in ['idle','tiny','effects_ab','effects_old']:
            print('min-cover, worst, edges',min(g['area_min_over_med'] for g in group),max(g['xor_1f_max_pct'] for g in group),sum(g['edge_pixels'] for g in group))
    return bool(fail)
if __name__=='__main__':
    sys.exit(compare(Path(sys.argv[1]),sys.argv[2],Path(sys.argv[3])))
