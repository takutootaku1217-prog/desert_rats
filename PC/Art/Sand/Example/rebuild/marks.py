"""Brush layouts fitted to original named pieces in Blender bind space.
No image, model or animation changes. Every stamp stays on its own part."""
import numpy as np
def layout(key,label,role,m,center,normal,d,radii,i):
    out=[]
    def unit(v):
        return v/max(1e-8,np.linalg.norm(v))
    side=np.sign(center[0]) or 1
    P=lambda x,y,z:np.array([side*x,y,z],float)
    X,Y,Z=np.eye(3)
    def aim(n,along,length,girth,strength,family,drift=.11,shift=None):
        # Fit a tangent frame at the nominated point of the figure.
        n=unit(np.array(n));pt=(m-center)@n
        if shift is None:shift=0
        u=m-center-shift
        pos=pt.max()
        distance=np.linalg.norm(u-pt[:,None]*n,axis=-1)
        bias=distance/(pos+1)
        target=(pt-pos)*.066+2*((normal@n)-1)-bias*1.38
        choice=int(target.argmax())
        a=m[choice];N=unit(normal[choice]*.76+n*.24)
        line=unit(along-N*(along@N));perp=unit(np.cross(N,line))
        if np.linalg.norm(line)<.99:return
        out.append([family,*a,*line,*perp,*N,length,girth,strength,drift])
    if role=='claw':
        aim(P(.22,-.52,1),d,6.5,1.9,.66,3)
    if label.startswith(('mane','crest','brush','ruff','lance')):
        f=np.clip(radii[0]/83,.33,1.52)
        aim(P(.82,-.37,.58),d,22*f,3.5*f,.82,1,.08)
        if f>.75:aim(P(.6,.49,.57),d,17*f,3.1,.78,1,.135)
        if f>.88:aim(P(-.8,-.16,.63),d,15*f,3.3,.71,1,.07)
    if role=='velvet' and 'shell' in label:
        aim(P(.72,-.59,.24),d,26,3.9,.69,1,.025)
    if label.startswith(('haunch','broad hindquarters','hind • haunch','scapula','body • tawny','neck','hind • long','lock • elbow')):
        f=np.clip(radii[0]/59,.65,1.16)
        aim(P(.87,-.45,.85),P(.13,.83,-.43),16.8*f,4.5*f,.94,1,.11)
        aim(P(.86,.64,.14),P(-.03,.72,-.78),14*f,3.7*f,.83,1,.17)
        if f>.86:aim(P(.32,.38,.85),P(.27,.91,-.61),17,3.1,.8,1,.05)
    if label.startswith(('silk cheek','forelock','tuft below','brush • fan','brush • curl','fur • flank')):
        aim(P(.86,-.22,.53),d,12.4,2.7,.85,1,.075)
    if label.startswith('head • pale mask'):
        for v in [-1,1]:aim([.6*v,-1,.59],np.array([v*.093,1,.34]),17,2.5,.63,1,.12)
    return out
