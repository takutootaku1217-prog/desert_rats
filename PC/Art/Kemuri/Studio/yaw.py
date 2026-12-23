"""Tabulate a rotation guide directly from evaluated 3D vertex positions.

The horizontal displacement between two adjacent cameras depends on depth.
Store its local mean in a 24x24 grid per frame and pair (N/NE to NW/N).
Vertical travel follows from the same projection with no second channel.
This data is consulted only while turning. Requires NumPy.
"""
from pathlib import Path
from math import radians, sin, cos
import sys, json, struct
import numpy as np
G=24
SPAN=0.52
def bake(mesh, out):
    script=json.loads((mesh/'clips.json').read_text())
    n=script["vertices"]
    scale=script["scale"]/896.
    k,h=script["camera"]
    states=script['states']
    with (mesh/'cage.bin').open('rb') as f:
        assert struct.unpack('<2I',f.read(8))[0]==n
        neutral=np.fromfile(f,'<f4',count=11*n).reshape(n,11)
    # A few thin ends have dense geometry. Weight the flow in proportion
    # to the local strand width rather than the number of rings.
    weight=np.sqrt(np.clip(np.abs(neutral[:,7]).astype(np.float64),1.,72.))
    weight*=np.where(neutral[:,8]==4,.54,1.)
    kernel=np.fromfunction(lambda y,x: np.exp(-.5*((x-y)/1.05)**2),(G,G))
    halo=np.fromfunction(lambda y,x: np.exp(-.5*((x-y)/3.05)**2),(G,G))
    result=np.empty((len(states)*G,8*G),dtype=np.uint8)
    for f,state in enumerate(states):
        frame=state['id']
        assert frame==f+1
        data=neutral[:,:3] if frame==1 else np.fromfile(mesh/f'{frame:03}.bin','<f4').reshape(n,3)
        x,y,z=data.T.astype(np.float64)*scale
        ca=cos(radians(22.5))
        for i in range(8):
            a=radians(180.-45.*(i+.5))
            horizontal=x*cos(a)-y*sin(a)
            depth=x*sin(a)+y*cos(a)
            xx=(horizontal*ca+.5)*G-.5
            yy=(628/896.-depth*ca*k-z*h)*G-.5
            ix=np.clip(xx.astype(np.int32),0,G-2)
            iy=np.clip(yy.astype(np.int32),0,G-2)
            u=np.clip(xx-ix,0,1)
            v=np.clip(yy-iy,0,1)
            idx=iy*G+ix
            integral=np.zeros((G,G))
            mass=np.zeros_like(integral)
            for j,w in [(0,(1-u)*(1-v)),(1,u*(1-v)),(G,(1-u)*v),(G+1,u*v)]:
                m=w*weight
                integral+=np.bincount(idx+j,m*depth,minlength=G*G).reshape(G,G)
                mass+=np.bincount(idx+j,m,minlength=G*G).reshape(G,G)
            def spread(a):
                return kernel@a@kernel.T+.003*(halo@a@halo.T)
            predicted=spread(integral)/np.maximum(1e-6,spread(mass))
            delta=2.*sin(radians(22.5))*predicted
            result[f*G:(f+1)*G,i*G:(i+1)*G]=np.clip(np.rint(128.+delta*(127./SPAN)),0,255).astype('u1')
    result.tofile(out)
    print('Rotation guide',result.shape, result.nbytes,'bytes')
if __name__=='__main__':
    bake(Path(sys.argv[1]),Path(sys.argv[2]))
