"""Volume tools. Rings with variable profiles, tapered bundles, bone socket collars,
longitudinal torso sections. Geometry of every stroke remains accessible in Edit mode."""
from shop import *
import shop as s

def sat(x):return max(0.,min(x,1.))
def sm(a,b,x):
    t=sat((x-a)/(b-a));return t*t*(3-2*t)
def lerp(a,b,t):return a*(1-t)+b*t
def pw(x,p):return math.copysign(abs(x)**p,x)
def side(i):return '.L' if i>0 else '.R'
def sx(i,x,y,z):return V((i*x,y,z))
def loopseq(vals,n=3):
    if n==1:return vals
    rows=list(map(lambda p:np.array(p,dtype=float),vals));res=[]
    for i in range(len(rows)-1):
        a,b,c,d=[rows[max(0,min(len(rows)-1,j))] for j in (i-1,i,i+1,i+2)]
        for u in range(n):
            t=u/n
            res.append(list(.5*(b*2+t*(c-a+t*(2*a-5*b+4*c-d+t*(3*(b-c)-a+d))))))
    return res+[vals[-1]]
def sweep(n,m,g,knots,wide=X,M=20,K=3,expo=1.,lobes=0,depth=0.,phase=0.,roll=0.,dent=None):
    # Each knot stores a centre and two radii. Rotation-minimising frames,
    # followed by optional local anatomical detail sculpted along the path.
    arr=loopseq([tuple(v[:4])+(v[4] if len(v)>4 else v[3],) for v in knots],K)
    pts=[V(a[:3]) for a in arr];L=len(pts);vs=[]
    a=V(wide).normalized()
    for j,(p,row) in enumerate(zip(pts,arr)):
        t=j/(L-1)
        D=(pts[min(j+1,L-1)]-pts[max(0,j-1)]).normalized()
        b=D.cross(a)
        if b.length<.0001:b=D.orthogonal()
        b.normalize();a=b.cross(D).normalized()
        u,v=max(.25,row[3]),max(.25,row[4])
        for k in range(M):
            w=k*tau/M+roll*t
            ss=1+depth*(cos(w*lobes+phase+roll*t)*.74+.26*sin(w*(lobes+2)-phase-2*t))
            h=p+a*(u*ss*pw(cos(w),expo))+b*(v*ss*pw(sin(w),expo))
            vs.append(dent(h,t,w,a,b,D) if dent else h)
    return geo(n,m,g,vs,connect(L,M))
def cord(n,m,g,locs,radii,wide=X,**kw):
    return sweep(n,m,g,[(*p,*(r if isinstance(r,(tuple,list)) else (r,))) for p,r in zip(locs,radii)],wide,**kw)
def keel(n,m,g,sections,pow0=1,keel=0,peaks=0,M=32,K=3):
    # constant Y sections | y, centre height, width, dorsal and optional ventral radius
    arr=loopseq([(*v[:4],v[4] if len(v)>4 else v[3]) for v in sections],K)
    vs=[];L=len(arr)
    for j,(y,z,u,d,b) in enumerate(arr):
        for k in range(M):
            w=tau*k/M
            x=pw(cos(w),pow0);a=pw(-sin(w),pow0)
            r=1+peaks*(.66*cos(7*w)+.33*sin(9*w+j*.19))
            h=d*(a+keel*max(0.,a)**12) if a>0 else b*a
            vs.append((x*max(u,1)*r,y,z+h*r))
    return geo(n,m,g,vs,connect(L,M))
def bead(n,m,g,p,r,spin=None,N=18):
    return ball(n,m,g,p,r,spin,N)
def chip(n,m,g,p,r,spin=None,bias=.09,T=14,exp=.78,seed=0.):
    a,b,c=r
    R=rot(spin); o=V(p)
    vs=[];P=8
    for j in range(P+1):
        el=(j/P-.5)*(pi-.002)
        for k in range(T):
            w=k*tau/T
            f=1+bias*(.44*cos(w*5+seed)+.28*sin(w*4-el*2)+.3*sin(w*3+el*4+seed))
            v=V((a*pw(cos(el)*cos(w),exp),b*pw(cos(el)*sin(w),exp),c*pw(sin(el),exp)))
            vs.append(o+R@(v*f))
    return geo(n,m,g,vs,connect(P+1,T))
def slice_path(n,m,g,p,q,bend,r,wide=X,basis=0.65,tip=1,M=16,flute=.02):
    p,q=V(p),V(q);offset=V(bend)
    return cord(n,m,g,[p,lerp(p,q,.23)+offset*.72,lerp(p,q,.52)+offset,lerp(p,q,.81)+offset*.64,q],
        [(r*.64,r*.57*basis),(r,r*basis),(r*.73,r*.74*basis),(r*.37,r*.36*basis),(tip,tip)],wide,M=M,K=2,expo=.85,lobes=4,depth=flute)
def scaled(p,r):return p if type(r) in (int,float) else tuple(x*y for x,y in zip(p,r))
def eye(g,i,where,outward,r,slope,style='hunt'):
    # Sculpt a bezel, a shaded iris with golden lens and a pinprick of reflected sky.
    p=V(where);n=V(outward).normalized()
    parent=g;g='gaze'+side(i)
    joint(g,p,parent)
    a=Z.cross(n).normalized()*i
    b=n.cross(a).normalized()*i
    U=(a*cos(slope)+b*sin(slope)).normalized()
    W=(-a*sin(slope)+b*cos(slope)).normalized()
    # U points toward the ear on both sides. Right-handed local X, Y normal, Z up.
    R=Matrix((U,-n*i,W)).transposed()
    def orb(name,mat,x,y,z,dims):
        return bead(name,mat,g,p+U*x*r+n*y*r+W*z*r,tuple(r*x for x in dims),R,24)
    big=style=='wall';soft=style=='hare'
    orb('orbit • deep ink','coal',0.,0.,0.,((1.26 if soft else 1.41) if not big else 1.15,.49,1 if big else .66 if style=='wolf' else .78))
    if not big:
        for v in (-1,1):
            tail=p+U*v*r*(2.02 if style=='wolf' else 1.75)+W*r*(.21 if v==1 else -.2)
            slice_path('point of kohl','coal',g,p+U*v*r*.62,tail,W*r*.02,r*.48,W,.48,1.,12)
    orb('saffron iris','shine',-.095,.433,-.055,(.64 if soft else .45 if style=='wolf' else .52,.21,.71 if big else .462 if style=='wolf' else .57))
    if soft:orb('oval pupil','nostril',-.17,.562,-.06,(.2,.115,.365))
    elif style=='wolf':orb('oval pupil','nostril',-.18,.63,-.053,(.189,.06,.318))
    elif not big:orb('vertical slit','dust',-.165,.63,-.04,(.168,.055,.391))
    orb('catchlight','snow',-.24,.63,.13,(.124,.064,.139))
    if soft:orb('sun fleck','snow',.155,.596,-.235,(.091,.047,.092))
    return U,W,n
def links(n,g,p0,p1,p2):
    joint(n+' thigh',p0,g)
    joint(n+' shin',p1,n+' thigh')
    joint(n+' paw',p2,n+' shin')
def span(n,m,g,p,q,widths,bulge=(0,0,0),wide=X,expo=.95,bias=0.,N=20):
    p,q=V(p),V(q);knots=[]
    for j,r in enumerate(widths):
        t=j/(len(widths)-1)
        c=lerp(p,q,t)+V(bulge)*sin(pi*t)
        knots.append((*c,*(r if type(r) in (tuple,list) else (r,))))
    return sweep(n,m,g,knots,wide,N,3,expo,5,bias,.24,.09)
def ridge(n,m,g,sites,r=3,**kw):
    tube(n,m,g,sites,lambda t:r*(.2+.84*max(0,sin(pi*t))**.7),3,kw.get('M',8))
def tooth(g,p,q,r,m='fang',curl=0.):
    p,q=V(p),V(q)
    cord('curved nail',m,g,[p,lerp(p,q,.3)+Z*curl,lerp(p,q,.7)+Z*curl*.88,q],[r*.83,r,r*.64,1.15],X,K=2,M=14)

def rocky_paw(g,i,loc,r=1,large=False,hind=False):
    p=V(loc)
    def pt(x,y,z):return V((p.x+i*x*r,p.y+y*r,z*r))
    base='pumice' if large else 'sand'
    chip('heel pad','husk',g,pt(-2,2,19),(35*r,36*r,16*r),bias=.04)
    chip('arch block',base,g,pt(0,-2,31),(43*r,43*r,28*r),bias=.045)
    size=1.17 if large else 1.
    for j in (-1,0,1):
        dy=6*abs(j);len0=(1-.1*abs(j))
        q=pt(29*j,-37+dy,16)
        rotz=i*j*.17
        bead('sole • plane of contact','husk',g,pt(29*j,-34+dy,9),(15*r,24*r,9*r),(0,0,rotz),N=20)
        chip('digit shield',base if j else ('biscuit' if large else 'sunbone'),g,pt(30*j,-33+dy,22),(16.8*r,25.4*r,19*r),(.32,0,rotz),bias=.035)
        tooth(g,pt(31*j,-45+dy,18),pt(39*j,-47-35*len0*size+dy,3),r*(16.8 if large else 12.3),m='fang',curl=5.1*r)
    if not hind:
        tooth(g,pt(-31,5,36),pt(-53,0,15),r*9,'fang',r*3)
def rebase(name,delta=(0,0,0),angles=(0,0,0),separate=()):
    """Pose the maquette, then apply the pose in its own coordinates.
    This keeps all animation channels zero in the stand position."""
    center=V(groups[name][1]);d=V(delta);R=Euler(angles).to_matrix()
    which={v[0]:k for k,v in groups.items()}
    def ancestor(ob):
        while ob:
            if ob in which:
                if which[ob] in separate:return which[ob]
                if which[ob]==name:return True
            ob=ob.parent
        return False
    rm=Matrix.Translation(center+d)@R.to_4x4()@Matrix.Translation(-center)
    for ob,idx,m in meshes:
        flag=ancestor(ob.parent)
        if flag==True:ob.data.transform(rm)
        elif flag:
            p=groups[flag][1]
            ob.data.transform(Matrix.Translation(rm@p-p))
    roots={k:(rm@p if ancestor(ob) else p) for k,(ob,p,i) in groups.items()}
    for k,(ob,p,i) in groups.items():
        groups[k]=ob,roots[k],i
        if ob.parent:ob.location=roots[k]-roots[which[ob.parent]]
    for ob,idx,m in meshes:ob.location=-roots[which[ob.parent]]
def attach_marks():
    """Mount tiny sculpted inclusions on the local surface, not in free space.
    The entire visible part stays within its own editable bone's coordinate system."""
    from mathutils.bvhtree import BVHTree
    def bvh(o):
        key=o.name
        if key not in trees:
            trees[key]=BVHTree.FromPolygons([v.co for v in o.data.vertices],[list(p.vertices) for p in o.data.polygons])
        return trees[key]
    trees={}
    targets={'lateral pore':'long prow','whisker pit':'head • pale mask','gravel fleck':'torso • flexible hide',
        'growth • iron-stain':'spine • curved bone','cheekbones':'cheek • windward'}
    for ob,bone,mat in meshes:
        base=ob.name.split('.')[0]
        if base not in targets:continue
        center=sum((v.co for v in ob.data.vertices),V((0,0,0)))/len(ob.data.vertices)
        objects=[other for other,b,m in meshes if b==bone and other.name.split('.')[0]==targets[base]]
        assert objects
        at,n,face,dist=min((bvh(o).find_nearest(center) for o in objects),key=lambda a:a[3])
        ob.data.transform(Matrix.Translation(at-center))
