"""3D displacement modes. Every tuft has a fixed point on the same smooth field
until it disperses. A travelling phase marks pathwise transport of smoke.
Columns in cycle() are shared by all objects, including eyebrow anchors.
"""
from math import sin,cos,pi,tau
import numpy as np
# count, duration, periodic. One-shot clips sample both ends.
CLIPS={'idle':(16,2.56,True),'move':(16,1.12,True),'brake':(16,.88,False),
       'attack':(32,1.6,False),'hit':(16,.72,False),'vanish':(24,1.4,False),
       'form':(24,1.48,False)}
NAMES='Swell Rise EddyA EddyB RollingA RollingB Trail Brake Brace Dart Shock Scatter Mist'.split()
def sat(n):return min(1,max(0,n))
def smooth(a,b,t):
    h=sat((t-a)/(b-a))
    return h*h*(3-2*h)
def wave(a,b,c,t):
    return smooth(a,b,t)*smooth(c,b,t)
def cycle(clip,t):
    # Settling and attack are authored in the geometry, including the dark heart.
    q=t*tau
    A,B=sin(q),cos(q)
    drift=1
    trail=stop=brace=dart=hit=scatter=mist=squint=0
    visible=1
    if clip=='move':
        trail=.90+.1*A
        drift=1.13
        squint=.18+.10*B
    if clip=='brake':
        trail=.9*(1-smooth(.04,.79,t))
        stop=sin(t*3.1*pi)*smooth(1,.06,t)
        squint=.28*(1-t)
    if clip=='attack':
        brace=wave(0,.33,.52,t) + .2*wave(.57,.72,1,t)
        dart=wave(.335,.515,.80,t)
        hit=.30*wave(.48,.59,.83,t)
        squint=.78*brace-.32*dart
        drift=1+.35*dart
    if clip=='hit':
        hit=wave(0,.20,.60,t)-.42*wave(.33,.59,.95,t)
        stop=-.9*wave(.19,.34,.83,t)
        brace=.56*wave(.01,.16,.49,t)
        squint=.99*wave(.00,.19,.48,t)
    if clip in ('vanish','form'):
        u=t if clip=='vanish' else 1-t
        scatter=smooth(.18,1,u)
        mist=smooth(.24,.99,u)
        brace=.65*wave(0,.19,.43,u)
        squint=.45*brace
        visible=1-smooth(.32,.68,u)
        drift=1+.7*scatter
        if clip=='form': stop=-.5*wave(.35,.67,.99,t)
    if clip=='idle':
        squint=.90*wave(.29,.36,.43,t)
    return [A*.70 if clip=='move' else A, sin(q+.41*B)-sin(.41), A*drift,(B-1)*drift,
            sin(q*2)*drift,(cos(q*2)-1)*drift,trail,stop,brace,dart,hit,scatter,mist],squint,visible
def actions():
    index=1
    yield index,'pose',0,0,[0.0]*len(NAMES),0.,1.
    for name,(cnt,period,loop) in CLIPS.items():
        for i in range(cnt):
            index+=1
            t=i/(cnt-int(not loop))
            yield index,name,i,t,*cycle(name,t)
def mode(xyz,attr,name,mat,seed):
    p=xyz.reshape(-1,3)
    uv=attr.reshape(-1,5)
    x,y,z=p.T
    dist,ca,sa,along,r=uv.T
    f01=lambda a:np.clip(a,0,1)
    def vec(a,b,c):return np.stack(np.broadcast_arrays(a,b,c),axis=1)
    base=np.array([0.,-30.,88.])
    w=f01((y+102)/126+.38*(z-130)/110)
    plume=(mat>0)*(.16+.84*along**.9)
    if mat==0:w*=.035
    else:w=f01(w*.62+plume*.69)
    a=(z*.022+y*.015+x*.008-1.5)
    b=dist*.065+seed+1.4
    g=(mat>0)*(.4+.6*along)
    # Phase differences make the stroke propagate from the root to the tip.
    swell=vec(x*.034,(y+38)*.026,-(z-95)*.043+np.sin(x*.04)*1.1)
    lift=vec(.75*(z-92)*.019,-1.8,6.8+1.1*np.sin(x*.035))
    e0=w*8.8;e1=plume*4.75
    eda=vec(e0*np.cos(a),e0*1.25*np.sin(a),e0*np.sin(a+2.1))
    edb=vec(e0*np.sin(a),-e0*1.25*np.cos(a),-e0*np.cos(a+2.1))
    ra=vec(e1*np.sin(b),e1*np.sin(b+.84),e1*np.cos(b+.22))
    rb=vec(-e1*np.cos(b),-e1*np.cos(b+.84),e1*np.sin(b+.22))
    trail=vec(-x*.063,12*w+np.maximum(z-120,0)*.21+(y-14)*.084,-6-.24*(z-70)-.068*y)
    stop=vec(np.sin(a)*w*9.4,-13*w+np.maximum(z-101,0)*.185+plume*5,2+14*w*np.cos(y*.03))
    brace=vec(((.06-.23*w)*x),18-(y+49)*.23,-24-.24*(z-100))
    dart=vec(-.134*x,-62+(y+61)*.29+15*w,9-(z-95)*.23+np.sin(y*.04)*w*7)
    shock=vec(12+w*18*np.sin(a-.6)+.068*(z-93),27-34*w,3+.05*(z-100)+w*12*np.cos(a))
    # During the two material transitions the joining points are released.
    sc=vec(-.31*(y+25)+.18*x+g*np.cos(seed)*25,.24*x+.13*(y+30)+g*14*np.sin(b),26+g*8*np.sin(a*3))
    if mat==0:
        mi=vec(-.48*x,-.44*(y+55),-.37*(z-93)+24)
    else:
        axis=np.repeat(xyz.mean(1),xyz.shape[1],axis=0)
        mi=(axis-p)*.53+vec(12*np.sin(seed)+w*6, -12*w+np.sin(b)*5,-.38*(z-110)+8*np.cos(seed))
    return np.array([swell,lift,eda,edb,ra,rb,trail,stop,brace,dart,shock,sc,mi],dtype=np.float32)
