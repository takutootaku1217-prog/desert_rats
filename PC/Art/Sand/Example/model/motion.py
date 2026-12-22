"""Aogami. Three crests, keyed body movement and a two-link solve for planted feet."""
from sculpt import *
stride={'aogami':222}
span_units={'aogami':.847}
dot_pixels={'aogami':164}
timing={'aogami':[2.56,1.04,2.56]}
def impulse(t,a,b,c,d):return sm(a,b,t)*(1-sm(c,d,t))
def bump(t,a,c,d):return impulse(t,a,c,c,d)
def arc(t,a,b):
    q=sat((t-a)/(b-a))
    return 4*q*(1-q)
def cruise(t,start,stop,edge):
    a=t-start;d=stop-start
    if a<=0:return 0.
    if a>=d:return 1.
    if a<edge:return .5*a*a/(edge*(d-edge))
    if a>d-edge:return 1.-.5*(d-a)**2/(edge*(d-edge))
    return (a-.5*edge)/(d-edge)
def arc_shift(t):return (t+.5)%1-.5
def cyclic(t):return (t%1.) if t%1.<.999999 else 0.
def basis(v):return v if type(v)==Quaternion else Euler(v).to_quaternion()
class Pose:
    def __init__(self,key,maker,clip,j):
        self.key=key;self.maker=maker;self.clip=clip;self.j=j
        self.ops={};self.travel=0.;self.air=0.;self.feet={};self.maxoffset=0.
        self.body(V((0,0,0)),(0,0,0))
        if clip=='move':self.walk(j/16)
        elif clip=='act':getattr(self,'do_'+key)(j/31)
        elif clip=='idle':self.breathe(j/16)
        if clip in ('pose','idle'):
            for n in maker.legs:self.foot(n)
        self.control('root',(0,-self.travel,0))
    def control(self,n,d=O,a=(0,0,0),scale=(1,1,1)):
        assert n in groups,n
        self.ops[n]=(V(d),basis(a),V(scale))
    def body(self,d,r):
        self.trunk=V(d)
        self.Q=basis(r)
        self.control('body',d,self.Q)
    def body_at(self,pt):
        pivot=groups['body'][1]
        return pivot+self.trunk+self.Q@(pt-pivot)
    def neck(self,pitch=0,yaw=0,roll=0,d=O):
        self.control('skull',d,(pitch,roll,yaw))
    def blink(self,h):
        for i in (-1,1):
            self.control('gaze'+side(i),scale=(1.,1.,max(.11,1-h*.92)))
    def foot(self,n,dx=0,dy=0,dz=0,toe=0,hock=0):
        """Keep soles level and fixed during all support phases. Pole direction
        is transported with the cant of the torso. Shoulder glide handles only a
        possible overreach. No bone is ever stretched to reach the floor."""
        p,k,a,i,hind,*heel=self.maker.legs[n]
        A=a+V((dx,dy,dz))
        start=self.body_at(p)
        H=heel[0] if heel else a
        Qh=Quaternion(X,hock)
        end=A+Qh@(H-a)
        distance=(end-start).length
        d=(end-start).normalized()
        l1=(k-p).length;l2=(H-k).length
        slide=max(0,distance-(l1+l2-1.))
        if distance<abs(l1-l2)+1:slide=distance-(abs(l1-l2)+1)
        start+=d*slide;distance-=slide
        off=d*slide
        self.maxoffset=max(self.maxoffset,abs(slide))
        # Minimal rotation transports the bend plane without a pole flip.
        rest=(H-p).normalized();pole=rest.rotation_difference(d)@(k-p)
        pole=(pole-d*pole.dot(d)).normalized()
        along=(l1*l1-l2*l2+distance*distance)/(2*distance)
        mid=start+d*along+pole*sqrt(max(0,l1*l1-along*along))
        qa=(k-p).rotation_difference(mid-start)
        qb=(H-k).rotation_difference(end-mid)
        self.control(n+' thigh',self.Q.inverted()@off,self.Q.inverted()@qa)
        self.control(n+' shin',a=qa.inverted()@qb)
        if heel:
            self.control(n+' hock',a=qb.inverted()@Qh)
            qb=Qh
        self.control(n+' paw',a=qb.inverted()@Quaternion(X,toe))
        self.feet[n]={'p':list(A),'support':dz<.001,'socket':round(slide,4),'toe':toe}

    def fringe(self,front,middle,rear,bank,sway=0.):
        for n,j,k in [('mane brow',front,.5),('mane fan',middle,1.),('mane ridge',rear,1.37)]:
            self.control(n,a=(j,k*bank,k*sway))
        self.control('ruff',a=(-.7*middle,-.3*bank,-.25*sway))
    def brush(self,up,sideways,tip,lateral):
        self.control('tail',a=(up,0,sideways))
        self.control('tail tip',a=(tip,0,lateral))
    def breathe(self,t):
        a=t*tau
        self.body((1.6*sin(a),0,4.4*sin(a)),(-.014*sin(a),.006*cos(a),.009*cos(a)))
        self.neck(-.024*sin(a-.48),.044*sin(a-.87),.017*cos(a))
        self.fringe(.024*sin(a-.66),.026*sin(a-.95),.032*sin(a-1.61),.014*cos(a))
        self.brush(.044*sin(2*a),.235*cos(a),.079*sin(2*a-1.06),.164*cos(a-1.32))
        for i in (-1,1):
            k=bump(t,.07,.18,.35) if i>0 else bump(t,.48,.559,.68)
            self.control('pinna'+side(i),a=(-.154*k+.035*sin(a),.052*i*k,i*.164*k))
        self.blink(bump(t,.422,.500,.59))
    def walk(self,t):
        # Four distinct toe plants in a lateral sequence. Only the raised foot
        # advances in world coordinates; the root travels linearly under it.
        p=t*tau
        L=stride[self.key]
        self.travel=L*t
        self.body((-9*sin(p-.28),0,-11+5.4*sin(2*p-.7)),(.036+.028*sin(2*p+.8),-.043*cos(p-.7),-.064*cos(p+.39)))
        self.neck(.054-.045*sin(2*p-.17),.113*cos(p+.48),.036*cos(p+.5))
        self.fringe(.038*sin(2*p-.24),.062*sin(2*p-.89),.075*sin(2*p-1.57),.045*cos(p-.46),.034*sin(p))
        self.brush(.021+.054*sin(2*p-.41),.221*sin(p-.67),.073*sin(2*p-1.18),.194*sin(p-2.1))
        for i in (-1,1):
            self.control('pinna'+side(i),a=(-.068+.045*cos(2*p+.14*i),.012*i,.069*i+.023*cos(p)))
        for n,(s,k,a,i,hind,*_) in self.maker.legs.items():
            phase=cyclic(t-(.5 if i>0 else 0)-(.75 if hind else 0))
            duty=.625
            u=sat((phase-duty)/(1.-duty))
            lift=sin(pi*u)**2
            y=L*(phase-.5*duty-sm(0,1,u))
            angle=(.19*cos(pi*u)+.084)*lift
            heel=-.21*lift+.0019*y if hind else -.16*lift+.0016*y
            self.foot(n,7*i*lift,y,(44 if hind else 57)*lift,angle,heel)
    def do_aogami(self,t):
        # First one ear, then the muzzle. Two sniffs at the apex.
        listen=bump(t,0,.137,.404)
        search=impulse(t,.031,.176,.214,.43)
        alert=impulse(t,.155,.455,.644,.902)
        pulse=(bump(t,.411,.492,.552)+.86*bump(t,.542,.625,.702))
        lock=impulse(t,.126,.333,.619,.964)
        lower=bump(t,.708,.862,1)
        paw=impulse(t,.22,.401,.634,.838)
        self.body((11*lock,6*alert-8*search,-16*search+13*alert-5*lower),(.032*search-.07*alert+.014*lower,.056*lock,.067*lock))
        self.neck(.145*search-.552*alert-.067*pulse+.068*lower,-.212*search+.39*lock-.065*pulse,.115*alert-.066*search,(0,-5*search,6*alert+6*pulse))
        self.blink(.92*bump(t,.44,.501,.568)+.78*bump(t,.735,.78,.841))
        for i in (-1,1):
            e=bump(t-.047*(i<0),0,.097,.348)
            self.control('pinna'+side(i),a=(.256*e+.14*alert,-i*.113*listen+.079*lock,.31*listen+.26*i*lock+.16*pulse))
        def gust(lag):return bump(t-lag,.222,.426,.619)+.73*bump(t-lag,.49,.581,.78)
        self.fringe(.30*alert-.122*gust(0),.091*alert-.125*gust(.057),-.189*gust(.124),.049*lock,-.102*lock)
        self.brush(.086*lock-.045*lower,.225*search+.352*lock, .19*gust(.161)-.04*lower,.193*listen+.298*gust(.187))
        for n,(s,k,a,i,hind,*_) in self.maker.legs.items():
            if n=='fore.R':
                self.foot(n,-5*paw,-13*paw,86*paw,.50*paw,-.373*paw)
            else:self.foot(n)
