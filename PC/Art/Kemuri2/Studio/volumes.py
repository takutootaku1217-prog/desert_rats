"""Sweep the two banks of three original air currents. All poses share
topology. 'poses' writes the same packed meshes as Kemuri/Studio/studio.py.
Optional --blend authors the new strokes as a separate Blender scene.
No original files are written. The 31 heart, actions and cameras remain
in the sibling project.
"""
import sys, os, struct, math
from pathlib import Path
import numpy as np
here=Path(__file__).resolve().parent
sys.path.insert(0,str(here))
sys.path.insert(0,str(Path(os.environ.get('K31_STUDIO',here.parents[1]/'Kemuri'/'Studio')).resolve()))
from courses import STREAMS, NAMES
from shape import grid,unit,cardinal,SPOOLS,FOLDS,K,H
from math import tau,cos,sin,pi

def step(lo,hi,k):
    u=np.clip((k-lo)/(hi-lo),0.,1.)
    return u*u*(3.-2.*u)

def tangent(points):
    return unit(np.gradient(points,axis=0))

def stroke(index,sub,age):
    """A swept 3D lobe grows along a bent centreline. A smaller delayed fold
    peels off on the outer arc. Advance along the spine and rotation about
    it are independent. Neither the camera nor the floor pin moves.
    """
    region=index//2
    family,seed,ratio,knots=STREAMS[index][sub]
    native=np.array([np.r_[grid(x,y,z),r] for x,y,z,r in knots])
    n=(len(native)-1)*6+1
    cols=22 if sub<2 else 14
    u=np.linspace(0,1,n)
    arc=cardinal(native,u)
    spine=arc[:,:3].copy()
    length=np.r_[0.,np.linalg.norm(np.diff(spine,axis=0),axis=1).cumsum()]
    along=length/length[-1]
    a=along
    t=age-[0.,.041,.097,.128][sub]
    if sub==3:t+=.09
    # Primary and tributary advance at slightly different rates; a rounded
    # moving front always precedes the thinner, less opaque leading thread.
    front=.075+1.19*(1-(1-np.clip(t/.89,0,1))**1.54)
    if index%2:front+=.035*sin(5*t-.3)
    feed=step(front+.10,front-.054,a)
    feed=feed**.73
    catch=step(-.032,.18,t)
    late=step(.46,1,t)
    root=step(.08,.74,a)
    # An actual rolling billow. Delay this displacement towards the tip,
    # instead of scaling a static spiral about its centre.
    twist=(a*(1.32+.07*region)-t*(1.57-.16*(index%2)))*tau+seed*.19
    swell=np.cos(twist)
    lap=np.sin(twist+.6)
    breath=step(.0,.66,t)
    v=(age-.48)
    strength=1. if sub<2 else 1.27
    pend=step(.03,.95,a)**.73
    def world(dx,dy,dh):
        return np.stack(np.broadcast_arrays(.70710678*(dx-dh),.70710678*(dx+dh),(-dy-K*dh)/H),axis=-1)
    # Deformation plane follows the shared world coordinates. Nonzero depth
    # travel is visible in the profiles and from behind.
    off=seed*.25
    if region==0:
        # Curl the rising mass itself, while keeping the foot in its
        # socket. The arch leans inwards on the back half of its life.
        # Both curls live in object space; no camera-facing billboards.
        origin=grid(730,1018,1) if index==0 else grid(754,1035,12)
        tilt=(step(.17,.80,t)-.70)*(1.64 if index==0 else 1.35)+.36*late
        ortho=np.array([math.sqrt(.5),math.sqrt(.5),0])
        screen=np.array([-K*math.sqrt(.5),K*math.sqrt(.5),H])
        v0=spine-origin
        x=v0@ortho
        y=-(v0@screen)
        spin=tilt*step(.11,.49,a)
        sx=np.cos(spin)*x-np.sin(spin)*y
        sy=np.sin(spin)*x+np.cos(spin)*y
        spine+=np.outer(sx-x,ortho)-np.outer(sy-y,screen)
        q=spine-grid(712,1073,-28)
        spine+=q*((-.20+.235*breath+.065*late)*pend)[:,None]
        dx=pend*((9 if index==0 else -10)*v+5.1*swell*strength)+3.1*lap*a
        dy=pend*(-16.5*v-13*late+4.5*lap*strength)+3.1*swell*a
        dh=pend*(9*v+8*np.cos(1.16*twist+.2))
        extra=world(dx,dy,dh)
    elif region==1:
        origin=grid(784,1091,-6) if index==2 else grid(760,1114,-38)
        q=spine-origin
        theta=((breath-.72)*1.39+.95*late)*step(.17,.51,a)
        ortho=np.array([math.sqrt(.5),math.sqrt(.5),0])
        screen=np.array([-K*math.sqrt(.5),K*math.sqrt(.5),H])
        x=q@ortho; y=-(q@screen)
        u0=np.cos(theta)*x-np.sin(theta)*y
        v0=np.sin(theta)*x+np.cos(theta)*y
        spine+=np.outer(u0-x,ortho)-np.outer(v0-y,screen)
        dx=pend*(5.35*swell*strength+14.0*v+6.0*late)
        dy=pend*(6.0*lap*strength-16.*late+3.*v)
        dh=pend*(12*v-8.*np.cos(twist+.75))
        extra=world(dx,dy,dh)
    else:
        drift=step(.02,.96,a)
        dx=drift*(-27*(1-breath)+21*late+5*swell*strength)
        dy=pend*(7.4*lap*strength-21*late+6*np.sin(7.2*t+off))
        dh=drift*(-9+15*breath+12*late+8.*swell)
        extra=world(dx,dy,dh)
    spine+=extra
    # Analytic tangent frame with parallel transport down the bend.
    tangent_dir=tangent(spine)
    up=np.array([-.707,.707,.05])
    b=[]
    for f in tangent_dir:
        up=unit(up-f*(f@up))
        b.append(up)
    b=np.asarray(b)
    sideways=np.cross(tangent_dir,b)
    # Pass a round lump of density along each fold. The tiny nonzero tail
    # keeps the mesh regular as the visible front approaches it.
    r=arc[:,3]*feed*catch
    r*=1.+.14*np.cos(twist-.33)+.195*np.exp(-((front-a-.15)/.12)**2)-.23*late
    r*=.90+.17*step(.0,.39,t)
    r=np.maximum(.052,r)
    theta=np.arange(cols)[None,:]*(tau/cols)
    dist=length[:,None]
    spin=theta+.014*dist+seed-t*2.94
    k=1.+.07*np.cos(3*spin+.7*np.sin(dist*.067))+.074*np.cos(5*spin-dist*.039)+.092*np.sin(dist*.225+2*spin-t*8.6)
    k*=1+.081*np.cos(dist*.31+seed-t*13.4)
    width=r[:,None]*k
    xyz=spine[:,None,:]+(width*np.cos(theta))[:,:,None]*sideways[:,None,:]+(width*np.sin(theta)*ratio)[:,:,None]*b[:,None,:]
    # Texture coordinate 'arc' moves with the mass even in the interior.
    sw=theta-.9*t+.18*swell[:,None]
    props=np.stack(np.broadcast_arrays(dist-t*78,np.cos(sw),np.sin(sw),a[:,None],r[:,None],family,seed,sub+24),axis=2)
    quads=np.arange((n-1)*cols)
    adj=quads+(1-(quads%cols==cols-1)*cols)
    faces=np.vstack((np.c_[quads,quads+cols,adj+cols],np.c_[quads,adj+cols,adj]))
    j=np.arange(1,cols-1)
    caps=np.c_[j*0,j,j+1]
    faces=np.vstack((faces,caps,(caps[:,::-1]+(n-1)*cols))).astype('<u4')
    return xyz.reshape(-1,3),props.reshape(-1,8),faces,spine,r

def area(name):
    if name.startswith(('Crown','Crest','Spill.tall','Spill.wake','Spill.spun','Reverse.sky','Echo.high','Brow.alto')):return 1
    if name.startswith(('Brow.wind','Brow.edge','Fork','Mantle','River.rear','Wrap','Wake.orbit','Sidelong','Reverse.split','Echo.left','River.eddy')):return 2
    if name.startswith(('Wake','Tail','Wick','Reverse.tail','Spill.reed')):return 3
    return 0

def poses(out,count,read=None):
    out.mkdir(exist_ok=True,parents=True)
    sections=[0]+[area(k[0]) for k in SPOOLS+FOLDS]
    labels=['Heart']+[s[0] for s in SPOOLS+FOLDS]
    (out/'layers.txt').write_text(''.join(f'{zone} {n}\n' for zone,n in zip(sections,labels)))
    for k,group in enumerate(STREAMS):
        folder=out/f'p{k}'
        folder.mkdir(exist_ok=True)
        for sample,t in enumerate(np.linspace(0,1,count)):
            pts=[];tri=[]; total=0
            for j,s in enumerate(group):
                xyz,attr,idx,_,_=stroke(k,j,t)
                if read:
                    adjusted=read(k,j,sample,xyz)
                    delta=adjusted.astype('f8')-xyz.astype('f4')
                    xyz=adjusted
                    if sample==15:
                        # Transport the drawing guide with the edited ring
                        # centres. No rounding drift when nothing was changed.
                        move=delta.reshape(-1,22 if j<2 else 14,3).mean(axis=1)
                        _,_,_,spine,rd=stroke(k,j,.64)
                        np.savetxt(folder/f'line{j}.xyz',np.c_[spine+move,rd],fmt='%.6f')
                pts.append(np.c_[xyz,attr]);tri.append(idx+total)
                total+=len(xyz)
            if sample==15 and not read:
                for j in range(len(group)):
                    _,_,_,xyz,rd=stroke(k,j,.64)
                    np.savetxt(folder/f'line{j}.xyz',np.c_[xyz,rd],fmt='%.6f')
            with (folder/('%02d.bin'%sample)).open('wb') as f:
                np.vstack(pts).astype('<f4').tofile(f)
            if sample==0:
                vertices=np.vstack(pts).astype('<f4')
                triangles=np.vstack(tri).astype('<u4')
                with (folder/'cage.bin').open('wb') as f:
                    f.write(struct.pack('<II',len(vertices),len(triangles)))
                    vertices.tofile(f);triangles.tofile(f)
        print(NAMES[k],len(vertices),len(triangles),count,flush=True)

if __name__=='__main__':
    import sys
    args=sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else sys.argv[1:]
    dest=Path(args[0])
    count=25
    if '--blend' in args:
        from editable import scene
        scene(dest,stroke,STREAMS,NAMES,count)
    elif '--read' in args:
        from editable import lookup
        poses(dest,count,lookup(NAMES,stroke))
    else:poses(dest,count)
