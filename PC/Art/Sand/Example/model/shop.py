"""Hakobune / 3D pattern workshop. Rest construction points are in drawing units.
South faces -Y. Origin always lies on the ground between the contacts.
The animal volumes, raised markings and extremities are editable meshes.
"""
import bpy, math, random, numpy as np, json, struct, sys, os
from math import sin,cos,sqrt,pi,tau,radians,atan2
from mathutils import Vector as V, Euler, Quaternion, Matrix
from pathlib import Path
from mathutils.geometry import tessellate_polygon
ROOT=Path(__file__).resolve().parent
X,Y,Z=V((1,0,0)),V((0,1,0)),V((0,0,1))
O=V((0,0,0))
F=-Y
groups={}
meshes=[]
palette={}
pigments=[]
mats=[]
bindings={}
ident=Matrix.Identity(3)

def sv(c):
    return tuple(((int(c[k:k+2],16)/255+.055)/1.055)**2.4 for k in (0,2,4))+(1.,)
def start(key):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    random.seed(137)
    global scn,coll
    scn=bpy.context.scene
    scn.name=key+' | 8 views'
    scn.unit_settings.system='NONE'
    scn.render.engine='CYCLES'
    scn.cycles.samples=24
    scn.view_settings.view_transform='AgX'
    scn.render.resolution_x=scn.render.resolution_y=896
    scn.render.resolution_percentage=100
    scn.render.film_transparent=True
    scn.render.fps=24
    groups.clear();meshes.clear();palette.clear();pigments.clear();mats.clear()
    for line in (ROOT/'pigment.txt').read_text().splitlines():
        if not line or line.startswith('#'):continue
        name,*s=line.split()
        mat=bpy.data.materials.new(name)
        clr=sv(s[3] if s[-2] in ('cyan','red','amber','sparkle','lens') else s[2])
        mat.diffuse_color=clr;mat.use_nodes=True
        bs=mat.node_tree.nodes.get('Principled BSDF')
        bs.inputs['Base Color'].default_value=clr
        bs.inputs['Metallic'].default_value=.46 if s[-2] in ['steel','metal','gold'] else .09
        bs.inputs['Roughness'].default_value=.42 if s[-2] in ('gold','metal','steel','paint') else .58
        if s[-2] in ('cyan','red','amber','sparkle'):
            bs.inputs['Emission Color'].default_value=clr
            bs.inputs['Emission Strength'].default_value=3.2
        if s[-2]=='glass':
            mat.diffuse_color=(*clr[:3],.24)
            bs.inputs['Base Color'].default_value=(.26,.52,.61,1.)
            bs.inputs['Transmission Weight'].default_value=.55
            bs.inputs['Roughness'].default_value=.14
            bs.inputs['Alpha'].default_value=.32
        palette[name]=len(mats);pigments.append(name);mats.append(mat)
    coll=bpy.data.collections.new('Mechanisms | '+key)
    scn.collection.children.link(coll)
    joint('root')
def light_cam():
    lit=bpy.data.collections.new('Fixed camera and sun')
    scn.collection.children.link(lit)
    for i,(xyz,energy,color) in enumerate([((-360,-500,810),8.9,(1,.83,.57)),((470,220,533),7.3,(1,.52,.22)),((250,-500,322),1.55,(.71,.68,1))]):
        lamp=bpy.data.lights.new(['Afternoon','Warm rim','Sky fill'][i],'SUN')
        lamp.energy=energy;lamp.angle=.32;lamp.color=color
        obj=bpy.data.objects.new(lamp.name,lamp);lit.objects.link(obj);obj.location=xyz;obj.rotation_euler=(-V(xyz)).to_track_quat('-Z','Y').to_euler()
    w=bpy.data.worlds.new('skylight');w.color=(.39,.29,.31);scn.world=w
    cam=bpy.data.cameras.new('Illustration | 34.37 degrees')
    cam.type='ORTHO';cam.ortho_scale=896;cam.clip_end=5000
    obj=bpy.data.objects.new('Camera | front',cam);lit.objects.link(obj)
    a=radians(34.3721279191524);look=V((0,-cos(a),sin(a)))
    obj.location=1900*look+180*V((0,sin(a),cos(a)))
    obj.rotation_euler=(-look).to_track_quat('-Z','Y').to_euler()
    scn.camera=obj
    for area in bpy.context.screen.areas:
        if area.type=='VIEW_3D':
            view=area.spaces.active;view.clip_end=10000;view.region_3d.view_distance=1020
            view.region_3d.view_location=(0,0,264);view.overlay.show_overlays=False
            view.region_3d.view_rotation=Euler((radians(55.63),0,radians(-37))).to_quaternion()
            view.region_3d.view_perspective='ORTHO';view.shading.color_type='MATERIAL'
def joint(name,p=(0,0,0),parent='root'):
    assert name not in groups
    node=bpy.data.objects.new('CTRL | '+name,None);coll.objects.link(node)
    node.empty_display_size=10;node.empty_display_type='ARROWS'
    org=O
    if name!='root':node.parent,org,_=groups[parent]
    node.location=V(p)-org
    groups[name]=node,V(p),len(groups)
    return node
def post(name,d=(0,0,0),r=(0,0,0),s=(1,1,1)):
    ob,at,i=groups[name]
    ob.location=at-(V(ob.parent['center']) if ob.parent else O)+V(d)
    ob.rotation_euler=Euler(r);ob.scale=s
def shift(name,d=(0,0,0)):
    ob,at,i=groups[name];ob.location+=V(d)
def rot(a=None):
    if a is None:return ident
    if isinstance(a,Matrix):return a
    if isinstance(a,Quaternion):return a.to_matrix()
    return Euler(a).to_matrix()
def axis(n):
    if isinstance(n,str):
        return {'z':ident,'y':Matrix.Rotation(pi/2,3,'X'),'x':Matrix(((0,0,1),(1,0,0),(0,1,0)))}[n]
    return Z.rotation_difference(V(n).normalized()).to_matrix()
def geo(n,m,g,points,faces,normal=None,ns=1):
    me=bpy.data.meshes.new(n)
    me.from_pydata(points,[],faces);me.update()
    ix=palette[m]
    me.materials.append(mats[ix])
    if ns:me.polygons.foreach_set('use_smooth',np.ones(len(me.polygons),dtype=bool))
    if normal:
        me.normals_split_custom_set_from_vertices(normal)
    ob=bpy.data.objects.new(n,me);coll.objects.link(ob)
    ob.parent=groups[g][0];ob.location=-groups[g][1];ob['finish']=m
    meshes.append((ob,groups[g][2],ix))
    return ob

def connect(nrows,M,bottom=True,top=True,closed=True):
    fs=[]
    for i in range(nrows-1):
        p=i*M
        for j in range(M if closed else M-1):
            a=p+j;b=p+(j+1)%M
            fs.append((a,b,b+M,a+M))
    if bottom:fs.append(tuple(reversed(range(M))))
    if top:fs.append(tuple(range(M*(nrows-1),M*nrows)))
    return fs

def box(n,m,g,p,size,r=6,b=None,face='z',spin=None,N=6,taper=(1.,1.),slant=0.):
    # Stack rounded face rings. The panel's orientation is separate from its bevel.
    a,c,d=(v*.5 for v in size)
    a,c,d=max(a,.001),max(c,.001),max(d,.001)
    r=max(.01,min(a-.001,c-.001,r))
    b=min(r-.001,d-.001,r if b==None else max(b,.01))
    R=rot(spin)@axis(face);center=V(p)
    pts=[];norm=[]
    M=N+1
    rim=[]
    for q in range(4):
        for j in range(N+1):
            t=(q+j/N)*pi*.5
            rim.append(((1 if q in (0,3) else -1)*(a-r),(1 if q in (0,1) else -1)*(c-r),cos(t),sin(t)))
    L=max(2,min(6,N-1))
    profile=[(-d+b,-pi*.5+j/L*pi*.5) for j in range(L+1)]+[(d-b,j/L*pi*.5) for j in range(L+1)]
    for z0,t in profile:
        z=z0+b*sin(t); rr=r-b+b*cos(t)
        scale=1+(taper[0]-1)*(d-z)/d*.5+(taper[1]-1)*(d+z)/d*.5
        for x,y,h,v in rim:
            u,w=x+rr*h,y+rr*v
            pts.append(center+R@V((u*scale,w*scale+z*slant,z)))
            norm.append(R@V((cos(t)*h,cos(t)*v,sin(t)+cos(t)*((taper[0]-taper[1])*(u*h+w*v)/(2*d)-v*slant))).normalized())
    return geo(n,m,g,pts,connect(len(profile),M*4),norm)
def disc(n,m,g,p,r,d,face='z',b=1.5,N=36,spin=None):
    global X
    R=rot(spin)@axis(face)
    center=V(p); h=d/2
    b=max(.001,min(b,h-.001,r-.001))
    L=4 if b>1 else 2
    rings=[(-h+b,-pi/2+j*pi/2/L) for j in range(L+1)]+[(h-b,j*pi/2/L) for j in range(L+1)]
    pts=[];norm=[]
    directions=[(cos(tau*k/N),sin(tau*k/N)) for k in range(N)]
    for z0,t in rings:
        z=z0+b*sin(t);rr=r-b+b*cos(t)
        for a,c in directions:
            pts.append(center+R@V((rr*a,rr*c,z)))
            norm.append(R@V((cos(t)*a,cos(t)*c,sin(t))))
    return geo(n,m,g,pts,connect(len(rings),N),norm)
def rod(n,m,g,a,b,r,edge=1.4,N=20):
    a=V(a);b=V(b)
    return disc(n,m,g,(a+b)*.5,r,(a-b).length,b-a,edge,N)
def ball(n,m,g,p,r,spin=None,N=26):
    a,c,d=r if type(r) in (tuple,list,V) else (r,)*3
    R=rot(spin);L=max(7,N//2)
    pts=[];norm=[]
    for j in range(L+1):
        t=(j/L-.5)*(pi-.0005)
        for k in range(N):
            u=tau*k/N;x=cos(t)*cos(u);y=cos(t)*sin(u);z=sin(t)
            pts.append(V(p)+R@V((x*a,y*c,z*d)));norm.append(R@V((x/a,y/c,z/d)).normalized())
    return geo(n,m,g,pts,connect(L+1,N),norm)
def torus(n,m,g,p,r,t,face='z',N=40,K=10,spin=None):
    R=rot(spin)@axis(face);pts=[];norm=[]
    for j in range(K+1):
        v=tau*j/K
        for k in range(N):
            u=tau*k/N;ray=V((cos(u),sin(u),0))
            h=ray*cos(v)+Z*sin(v)
            pts.append(V(p)+R@(ray*r+h*t));norm.append(R@h)
    return geo(n,m,g,pts,connect(K+1,N,False,False),norm)
def curve(points,n):
    p=[V(x) for x in points];res=[]
    for i in range(len(p)-1):
        a,b,c,d=p[max(i-1,0)],p[i],p[i+1],p[min(i+2,len(p)-1)]
        for q in range(n):
            t=q/n
            res.append(.5*((2*b)+(-a+c)*t+(2*a-5*b+4*c-d)*t*t+(-a+3*b-3*c+d)*t*t*t))
    return res+[p[-1]]
def tube(n,m,g,points,r,smooth=4,N=12):
    p=curve(points,smooth) if smooth>1 else [V(t) for t in points]
    pts=[];norm=[]
    for j,o in enumerate(p):
        t=(p[min(j+1,len(p)-1)]-p[max(j-1,0)]).normalized()
        if not j:v=t.orthogonal().normalized()
        w=t.cross(v).normalized();v=w.cross(t).normalized()
        rad=r if not callable(r) else r(j/(len(p)-1))
        for k in range(N):
            u=tau*k/N;h=v*cos(u)+w*sin(u)
            pts.append(o+rad*h);norm.append(h)
    return geo(n,m,g,pts,connect(len(p),N),norm)
def panel(n,m,g,outline,p,th,face='y',spin=None):
    # Extrude a concave sketch (e.g. open spanner or notched paper).
    R=rot(spin)@axis(face)
    q=[V((a,b,0)) for a,b in outline]
    if sum(a.x*b.y-b.x*a.y for a,b in zip(q,q[1:]+q[:1]))<0:q.reverse()
    pts=[V(p)+R@(v+Z*e*th*.5) for e in (-1,1) for v in q]
    M=len(q)
    tri=tessellate_polygon([q])
    fs=connect(2,M,False,False)+[tuple(reversed(t)) for t in tri]+[tuple(i+M for i in t) for t in tri]
    return geo(n,m,g,pts,fs,ns=0)
def pin(g,p,face='y',m='brass',r=4.4,cross=True):
    v=axis(face)
    disc('riveted socket','line',g,p,r*1.22,r*.52,face,.55,16)
    disc('brass rivet',m,g,V(p)+v@Z*r*.26,r,r*.68,face,r*.29,20)
    if cross and r>=3.5:box('driver slot','belt',g,V(p)+v@Z*(r*.62),(1.2*r,.32*r,.53),.5,.2,spin=v@Matrix.Rotation(.57,3,'Z'),N=2)
def band(n,g,p,sz,axis='y',metal='brass',back='oxblood',scale=1.):
    x,y=sz;r=scale
    box(n+' seam','line',g,p,(x+4*r,y+5*r,7*r),8*r,2*r,axis)
    dx=globals()['axis'](axis)@Z
    box(n+' gilt edge',metal,g,V(p)+dx*(4*r),(x,y,10*r),7*r,2.2*r,axis)
    box(n+' leather',back,g,V(p)+dx*(9*r),(x-12*r,y-11*r,2*r),3*r,.85*r,axis)
    box(n+' tongue',metal,g,V(p)+dx*(10*r),(4.6*r,y-7*r,3*r),1.6*r,1.3*r,axis)
def grill(g,p,w,h,num=3,front=Y,m='brass',inner='belt'):
    Q=axis(front);d=V(p)
    # Coordinates of vertical front/back plates use horizontal +X, vertical +Z.
    if V(front).dot(Y)>.8:Q=Matrix.Rotation(-pi*.5,3,'X')
    def at(x,y,t):return d+Q@V((x,y,t))
    box('vent piping','line',g,d,(w+5,h+4,6),.20*h,2,spin=Q)
    box('vent surround',m,g,at(0,0,4),(w,h,9),.18*h,3.5,spin=Q)
    for i in range(num):
        u=((i+.5)/num-.5)*h*.76
        box('shadow inside vent','line',g,at(0,u,8.3),(w*.72,h*.52/num,2.5),h*.237/num,1.,spin=Q)
        box('bevel of vent',inner,g,at(0,u-h*.114/num,9.1),(w*.69,h*.19/num,1.5),.55,.45,spin=Q)
    if w>85:
        for i in (-1,1):
            for j in (-1,1):pin(g,at(.429*w*i,.346*h*j,8.6),front,'brass',3.8,False)

def hose(n,g,points,width,bands=10,shade='plum',trim='ochre'):
    pts=curve(points,6)
    tube(n+' shell',shade,g,pts,width,1,20)
    for j in range(0,bands,2):
        a=int((len(pts)-1)*j/bands);b=int((len(pts)-1)*(j+1)/bands)
        tube(n+' sleeves',trim,g,pts[a:b+1],width*1.04,1,20)
