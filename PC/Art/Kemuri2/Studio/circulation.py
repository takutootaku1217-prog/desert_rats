"""Motion audit for the SW 160px independent-layer capture. NumPy/SciPy,
no GPU timings, image editing, ML or particle simulation. Coordinates follow
the viewport (+y down). The apparent curl is not a measured fluid velocity.
"""
from pathlib import Path
from scipy.ndimage import gaussian_filter
import argparse, numpy as np, json, csv
from read_trace import read_frame, dump

def limits(w):
    # The most distant 3% of coverage is too faint to define the readable edge.
    h=w.sum(axis=1)
    v=w.sum(axis=2)
    return ((np.cumsum(v,axis=1)<=.03*v.sum(axis=1,keepdims=True)).sum(axis=1),
            (np.cumsum(h,axis=1)<=.97*h.sum(axis=1,keepdims=True)).sum(axis=1))

def curl(value,alpha):
    # Three samples of lag = 25 ms. A local 2D normal equation fit
    # ignores uniform fields and discounts the outermost fine strands.
    a=value[:-3:3];b=value[3::3];z=(a+b)*.5
    def smooth(s,k=1.75):
        return gaussian_filter(s,(0.,k,k),mode='nearest',truncate=2.5)
    z=smooth(z,.8)
    v,u=np.gradient(z,axis=(1,2))
    diff=smooth(b-a,.8)
    xx=smooth(u*u);yy=smooth(v*v);xy=smooth(u*v)
    xt=smooth(u*diff);yt=smooth(v*diff)
    det=xx*yy-xy**2
    scale=det+.000025*(xx+yy)+1.e-9
    vx=(xy*yt-yy*xt)/scale
    vy=(xy*xt-xx*yt)/scale
    # Instantaneous, coverage-weighted centre of the visible lobe. Remove
    # rigid translation before calculating angular speed around this point.
    field=alpha[:-3:3]
    y,x=np.mgrid[0:z.shape[1],0:z.shape[2]].astype('f4')
    def integral(m):return m.sum(axis=(1,2),keepdims=True)
    def moment(m,w):return integral(m*w)/(integral(w)+1.e-6)
    dx=x-moment(x,field)
    dy=y-moment(y,field)
    norm=np.hypot(dx,dy)
    w=field*np.clip((norm-3.)/4.,0,1)*np.clip((34.-norm)/5.,0,1)
    w*=np.clip(det/(scale+.00000005),0.,1.)
    velx=vx-moment(vx,w)
    vely=vy-moment(vy,w)
    omega=integral((dx*vely-dy*velx)*w)/(integral((dx*dx+dy*dy)*w)+1.e-7)*40.
    return omega.reshape(-1)

def report(path):
    reg,im,info=read_frame(path,'banks')
    n=im.shape[0]
    result=[]
    curves=[]
    for site,where in enumerate(['crown','mantle','wake']):
        for p,label in enumerate(['A','B']):
            data=np.array(im[:,240*site+10:240*site+198,320*p+72:320*p+272],np.float32)/255.
            weight=data[...,3]
            age=np.array([float(z[label]) for z in reg[site::3]])
            med=[np.any((age>=x)&(age<x+.1)) for x in (.12,.44)]
            assert all(med)
            top,right=limits(weight)
            start=(age>=.12)&(age<.22)
            key=(age>=.44)&(age<.54)
            item={'site':where,'bank':label,'px_rise':round(float(np.median(top[start])-np.median(top[key])),2),
                  'px_extension':round(float(np.median(right[key])-np.median(right[start])),2)}
            if site!=2:
                # Visible-luminance proxy reduced over black, with alpha.
                value=.46*weight+.33*data[...,0]+.21*data[...,2]
                omega=curl(value,weight)
                phase=age[:-3:3]
                mask=(phase>=.28)&(phase<=.70)
                item.update(samples=int(mask.sum()),median_clockwise_rad_s=round(float(np.median(omega[mask])),4),
                   share_positive=round(float(np.mean(omega[mask]>0)),4))
                for j in np.nonzero(mask)[0]:
                    curves.append(dict(frame=int(j*3),site=where,bank=label,age=round(phase[j],5),rad_s=round(float(omega[j]),5)))
            print(item,flush=True)
            result.append(item)
            del data,weight
    (path/'Arcs.json').write_text(json.dumps(result,indent=2)+'\n')
    dump(path/'Arcs.csv',curves)
if __name__=='__main__':
    spec=argparse.ArgumentParser(description=__doc__)
    spec.add_argument('path',type=Path)
    report(spec.parse_args().path)
