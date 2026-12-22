"""23 | Aogami. Nose into the wind. X lateral, Y caudal, Z up.
Distances in drawing units. The gait and the two-part brush follow these pivots.
All stripes, dewclaws, cheeks and guard hairs are closed, editable volumes.
"""
from sculpt import *
body=V((0,-6,237))
neck=V((0,-184,253))
tail=V((0,159,245))
end=V((9,310,170))
legs={}

def plume(n,m,g,base,tip,bow,r,wide=X,thick=.57,flow=.1):
    """A guard-hair tuft, full about one third from the root.
    Narrow it toward a curved point and tuck one edge under the next bundle."""
    a,b,c=V(base),V(tip),V(bow)
    def point(t):
        return lerp(a,b,t)+c*(sin(t*pi)+.125*sin(t*tau))
    sites=[point(f) for f in (0,.17,.38,.57,.74,.9,1.)]
    radii=[(r*w,r*thick*d) for w,d in ((.5,.65),(.87,.95),(1,1),(.80,.77),(.463,.475),(.158,.188),(.018,.025))]
    return cord(n,m,g,sites,radii,wide,M=18,K=2,expo=.93,lobes=4,depth=.084,phase=.32,roll=flow)

def trunk():
    g='body'
    joint(g,body)
    keel('body • indigo','inkfur',g,[(-228,225,9,28),(-201,227,56,73,63),(-156,232,82,81,91),(-94,235,89,97,91),
         (-25,246,73,78,79),(43,253,66,77,60),(104,248,79,78,64),(152,246,76,64,70),(191,246,39,39),(201,246,5,9)],.97,.05,.017)
    keel('body • flank','wolf',g,[(-139,264,48,50),(-68,260,82,70,55),(1,252,76,76,43),(72,268,78,63,55),(119,271,79,58,56),
         (168,257,68,49,48),(194,249,16,21)],.88,.045,.021)
    span('neck • undercoat','inkfur',g,(0,-126,248),(0,-227,225),[(98,81),(103,94),(98,96),(81,69)],(0,0,13),X,1,.026)
    for i in (-1,1):
        P=lambda x,y,z:sx(i,x,y,z)
        plume('fur • flank','bluecoat',g,P(53,-43,280),P(79,121,271),P(15,0,25),31,Z,.52)
        plume('fur • flank','wolf',g,P(57,-43,248),P(87,76,229),P(13,2,7),21,Z,.68)
        plume('fur • crease','inkfur',g,P(51,-60,211),P(74,50,183),P(6,4,-6),24,Z,.69)
        plume('haunch • upper','bluecoat',g,P(21,67,297),P(70,186,279),P(4,7,21),24,X,.71)
        plume('haunch • line','wolf',g,P(45,81,298),P(90,173,265),P(14,0,14),20,X,.74)
    plume('body • spine','bluecoat',g,(0,0,320),(0,189,298),(0,0,24),46,X,.48)

def paw(g,i,a,hind):
    size=1. if hind else 1.1
    def at(x,y,z):return V((a.x+x*i*size,a.y+y*size,z*size))
    bead('sole • plane of contact','heel',g,at(0,2,10),(23*size,20*size,10*size),N=20)
    bead('arch • heel','mist',g,at(0,-6,21),(26*size,29*size,19*size),(.21,0,0),N=22)
    span('instep','moon',g,a+Z*5,at(0,-23,17),[17*size,22*size,23*size,18*size],V((0,0,2)))
    for j in (-1,0,1):
        y=6*abs(j);rot=(0,0,i*j*.176)
        bead('sole • toe pad','heel',g,at(j*17.4,-30+y,7.6),(9.6*size,15.4*size,7.6*size),rot,N=20)
        bead('digit • cream','moon' if not j else 'mist',g,at(j*17.3,-30+y,16),(11.8*size,22*size,14.1*size),(.24,0,rot[-1]),20)
        tooth(g,at(18*j,-43+y,14),at(21.8*j,-60+y,3),6.3*size,'nail',3.4*size)

def limb(i,hind):
    P=lambda x,y,z:sx(i,x,y,z)
    n=('rear' if hind else 'fore')+side(i)
    if hind:
        p=P(57,108,247);k=P(74,67+21*i,155);h=P(84,211+37*i,108);a=P(84,183+65*i,29)
    else:
        p=P(67,-141,236);k=P(85,-98+9*i,147);h=P(96,-181+31*i,59);a=P(100,-213+36*i,31)
    u=n+' thigh';b=n+' shin';c=n+' hock';d=n+' paw'
    joint(u,p,'body');joint(b,k,u);joint(c,h,b);joint(d,a,c)
    legs[n]=(p,k,a,i,hind,h)
    if hind:
        bead('broad hindquarters','wolf',u,p,(54,72,65),(-.25,.08*i,.16*i),N=28)
        span('hind • haunch','wolf',u,p,k,[(48,59),(56,60),(51,54),(42,46),(31,32)],P(6,1,1),X,.96,.016,24)
        plume('haunch • blue seam','bluecoat',u,p+P(23,-37,9),p+P(45,33,-101),P(23,0,9),33,Y,.54)
        plume('haunch • high seam','bluecoat',u,p+P(17,-59,12),p+P(59,23,-47),P(21,0,5),29,Y,.47)
        plume('haunch • low seam','inkfur',u,p+P(36,25,7),p+P(36,70,-78),P(2,11,0),23,Y,.57)
        span('shin • copper','mist',b,k,h,[28,26,24,17,16],P(0,0,-8),X,.94,.023)
        bead('haunch • knee','wolf',b,k,(32,35,34),(.3,0,0),N=22)
        plume('fur • fringe','inkfur',u,k+P(6,-13,12),k+P(1,23,-31),P(8,-16,-2),17,X,.80)
        span('knee • dapples','wolf',b,k,k.lerp(h,.51),[32,32,27,17],P(0,4,-3))
        for j in range(3):
            q0=k.lerp(h,.48+.065*j)+P(18,1,9*j-13)
            q1=k.lerp(h,.14+.092*j)+P(31-3*j,0,14+8*j)
            plume('ankle • burst','moon' if j==1 else 'mist',b,q0,q1,P(5,-8,-1),13,Z,.66)
        for j in range(3):
            q0=p+P(49,-31+16*j,-27+j*12)
            q1=p+P(58,7+17*j,-70+j*15)
            plume('haunch • dapple','bluecoat' if j==1 else 'wolf',u,q0,q1,P(5,-1,6),9,Y,.52)
        plume('hind • feathers','mist',b,k+P(15,54,-6),h+P(12,12,10),P(0,0,4),13,Z,.6)
        bead('heel • joint','mist',c,h,(20,19,21))
        span('hind • long metatarsus','mist',c,h,a,[19,15,13,15,18],P(0,-3,0))
        plume('ankle cuff','moon',c,a+P(3,0,2),h+P(12,-8,-16),P(7,-1,2),13,Y,.8)
        plume('tuft • hock','mist',c,h+P(0,5,0),h+P(3,28,-22),P(1,3,0),12,X,.67)
    else:
        bead('scapula • upper','inkfur',u,p,(55,79,80),(.25,.1*i,.08*i),N=24)
        span('scapula • arm','wolf',u,p,k,[48,51,49,38,31],P(1,-7,0),X,.90,.02)
        span('forearm • warm','moon',b,k,h,[(30,34),(31,35),(28,32),(21,24),(18,19)],P(1,0,-2),X,.95,.023)
        bead('elbow','mist',b,k,(32,31,33),(.37,0,0))
        plume('tuft • heel of elbow','moon',b,k+P(8,-6,5),k+P(20,39,-37),P(9,11,-1),19,Z,.63)
        for j in range(3):
            p0=k+P(24-5*abs(j-1),-18+17*j,-18+4*j)
            p1=k+P(33+7*(j%2),-22+18*j,49-7*j)
            plume('fore • half stocking','mist' if j==2 else 'moon',u,p0,p1,P(6,-7,1),12,Y,.61)
        bead('wrist','moon',c,h,(19,19,20))
        span('cannon • cream','moon',c,h,a,[18,17,17,21],P(1,1,0))
        tooth(c,h+P(-11,0,0),h+P(-22,5,-10),6,'nail',3)
    paw(d,i,a,hind)

def ear(i):
    P=lambda x,y,z:sx(i,x,y,z)
    g='pinna'+side(i);p=P(71,-228,300);q=P(162,-165,435);joint(g,p,'skull')
    D=(q-p).normalized()
    N=P(.80,-.94,.23);N=(N-D*N.dot(D)).normalized()
    U=N.cross(D)
    def at(t,u=0,h=0):
        return lerp(p,q,t)+U*(u*i+8*i*sin(t*pi))+N*(h-5*sin(pi*t)+3*sin(tau*t))
    def fold(n,m,prof):
        rows=loopseq(prof,3);pts=[]
        for t,u,z,w,b in rows:
            for j in range(20):
                a=j*tau/20;x=pw(cos(a),.93)
                pts.append(at(t,u+w*i*x,z+b*pw(sin(a),.89)+(x*x)*min(9,w*.26)))
        geo(n,m,g,pts,connect(len(rows),20))
    fold('pinna • outer','inkfur',[(0,0,0,32,16),(.22,0,0,45,23),(.47,0,0,35,16),(.75,0,0,17,10),(1,0,0,1,1)])
    fold('ear • ochre rim','moon',[(.04,0,10,20,10),(.24,0,12,40,17),(.47,0,12,34,12),(.75,0,7,16,8),(.99,0,2,1.4,1.4)])
    fold('inner • deep','bark',[(.12,1,25,11,3),(.27,1,28,29,8),(.54,0,22,22,7),(.79,0,12,9,3),(.945,0,5,1,1)])
    fold('inner • echo','sorrel',[(.2,-4,28,9,3),(.33,-5,32,20,5),(.56,-4,25,13,5),(.855,-1,11,1,1)])
    for j in range(3):
        plume('ear • lining','mist' if j==1 else 'moon',g,at(.14,15-12*j,27),at(.41+.04*j,14-8*j,32),N*4,9.5,U,.6)
    plume('ear • fringe','mist',g,at(.17,-30,16),at(.4,-52,12),N*8,15,U,.61)
def face():
    g='skull'
    joint(g,neck,'body')
    keel('jaw • lower','moon',g,[(-435,158,7,6),(-408,159,32,11),(-373,167,44,15),(-318,178,59,20),(-269,193,66,26),(-226,210,54,27),(-198,236,47,19)],.88)
    keel('mouth • taper','coal',g,[(-440,160,9,3),(-421,162,29,2),(-382,171,45,4),(-338,181,56,4),(-310,185,61,4),(-275,199,64,4)],.87)
    keel('head • pale mask','moon',g,[(-439,165,9,9),(-422,171,30,13,11),(-377,190,45,24,20),(-347,202,56,33,27),(-302,225,73,54,37),
           (-261,246,86,72,57),(-218,249,89,83,73),(-181,248,68,59,58),(-166,240,42,40)],.965,.04,.011)
    keel('bridge • blue mask','bluecoat',g,[(-431,173,12,8,6),(-412,188,19,8),(-356,220,32,17),(-326,242,42,18),(-286,272,63,24),
        (-246,283,86,49,31),(-197,282,88,57,39),(-158,255,60,54,51)],.91,.073,.021)
    chip('nose • pad','sniffer',g,(0,-434,172),(23,15,11),(.37,0,0),.035,T=22)
    for i in (-1,1):
        P=lambda x,y,z:sx(i,x,y,z)
        bead('nostril','coal',g,P(14,-445,172),(7,4,4),(.49,0,i*.22),N=14)
        ridge('mouth • cheek crease','bark',g,[P(43,-383,170),P(57,-339,181),P(64,-306,190),P(58,-280,205)],2.6)
        for j in range(3):
            bead('whisker pit','sorrel',g,P(42+3.5*j,-381+10*j,184+6*(j%2)),(2.6,3.1,2.35),N=10)
        plume('cheek • blade','moon',g,P(43,-347,199),P(126,-155,282),P(13,-8,-5),25,Z,.68)
        plume('cheek • floating','moon',g,P(64,-288,198),P(125,-146,248),P(9,0,-14),22,Z,.59)
        plume('cheek • under','mist',g,P(60,-260,195),P(105,-149,195),P(8,0,-11),18,Z,.58)
        plume('cheek • ear line','moon',g,P(75,-267,236),P(126,-171,300),P(9,2,-1),16,Z,.64)
        plume('brow • light','moon',g,P(50,-335,250),P(92,-215,306),P(19,-2,7),12,Z,.68)
        eye(g,i,P(63,-317,244),P(.71,-.78,.54),24,.473,'wolf')
        plume('brow • ink','inkfur',g,P(50,-339,257),P(96,-222,313),P(18,0,10),13,Z,.80)
        plume('crest • temple','blade',g,P(62,-288,281),P(96,-163,359),P(10,-7,10),20,Z,.66)
        plume('crest • face','bluecoat',g,P(14,-378,207),P(51,-234,331),P(9,2,9),18,X,.73)
        plume('cheek • thin','moon',g,P(71,-277,215),P(110,-182,219),P(10,1,-9),9,Z,.7)
        plume('cheek • edge','moon',g,P(74,-248,238),P(122,-184,267),P(13,-1,7),11,Z,.59)
        ear(i)
    plume('bridge • high ridge','wolf',g,(0,-407,189),(0,-235,347),(0,-8,6),16,X,.74)
    plume('chin • swept','moon',g,(0,-276,177),(0,-202,141),(0,0,-21),26,X,.65)

def mantle():
    # Four overlapping fans. The front runs with the muzzle, the rear anchors
    # at the withers, even when the wolf lifts its head to sample the wind.
    f='mane brow';m='mane fan';r='mane ridge';t='ruff'
    joint(f,(0,-241,312),'skull');joint(m,(0,-149,300),'body')
    joint(r,(0,-82,292),'body');joint(t,(0,-146,205),'body')
    keel('mane • dark roots','inkfur',m,[(-237,290,54,46),(-191,315,84,47),(-151,332,96,67),(-100,342,110,72),
        (-56,323,99,61),(16,310,70,26)],1,.07,.04)
    # Highest tuft is deliberately a little off the centre line.
    plume('crest • sky','tide',m,(0,-156,320),(-22,5,596),(-7,-53,36),44,X,.62)
    plume('crest • backsweep','blade',r,(0,-79,321),(-4,156,456),(-6,-25,86),54,X,.68)
    plume('crest • lee','tide',r,(0,-28,315),(7,163,382),(0,-2,70),49,X,.68)
    plume('crest • nape','bluecoat',r,(1,-43,301),(8,158,342),(0,-3,44),51,X,.65)
    plume('crest • blaze','tide',f,(0,-274,289),(10,-146,510),(-5,-31,22),25,X,.58)
    plume('crest • forelock','blade',f,(0,-309,265),(5,-232,440),(-6,-27,8),25,X,.61)
    for i in (-1,1):
        P=lambda x,y,z:sx(i,x,y,z)
        for a,(group,mat,p,q,bow,w) in enumerate([
            (f,'bluecoat',(28,-258,296),(90,-212,388),(6,-26,17),27),
            (f,'blade',(27,-253,311),(75,-179,468),(9,-28,23),29),
            (f,'tide',(8,-223,305),(62,-75,563),(16,-38,37),36),
            (m,'bluecoat',(39,-174,315),(106,-30,517),(15,-33,56),38),
            (m,'blade',(35,-157,332),(75,68,556),(15,-20,39),39),
            (r,'tide',(23,-81,319),(93,141,436),(24,-6,70),38),
            (r,'bluecoat',(23,-29,324),(86,142,398),(26,-7,46),31),
            (r,'blade',(31,7,302),(83,134,330),(26,0,38),23),
            (m,'tide',(57,-162,313),(157,30,449),(14,-8,47),37),
            (m,'blade',(75,-158,281),(166,32,372),(22,-4,39),34),
            (m,'bluecoat',(69,-114,273),(163,96,320),(28,-7,56),30),
            (m,'cedar',(75,-184,279),(154,-39,381),(16,2,28),30),
            (m,'bluecoat',(78,-168,253),(170,-3,305),(22,0,28),27),
            (m,'blade',(83,-162,234),(153,-39,245),(19,3,24),25),
            (m,'inkfur',(68,-130,216),(141,-28,188),(20,1,13),26),
            (r,'tide',(81,-79,256),(148,40,247),(13,-2,19),24),
            (t,'bluecoat',(79,-201,206),(152,-91,212),(18,4,2),29),
            (t,'inkfur',(83,-198,210),(153,-99,167),(10,0,-4),27),
            (t,'blade',(61,-205,186),(132,-117,122),(18,2,-13),28),
            (t,'bluecoat',(51,-187,180),(100,-128,106),(9,6,-12),24)
        ]):
            q=P(*q)+V((4*sin(7*a),14*i*sin(11*a),18*i*cos(3.5*a)))
            x=P(*p);B=P(*bow)
            wide=V((.74*i,-.4,.76)) if a<8 else Z
            plume('mane • %02d'%a if group!=t else 'ruff • hem',mat,group,x,q,B,w,wide,.63,.21*i)
        # Secondary tufts are shorter, thinner and end on a different arc.
        for j,(p0,q0,B,mat) in enumerate([
            ((16,-230,325),(29,-187,502),(9,-18,24),'sprout'),
            ((43,-186,344),(90,-97,520),(13,-19,18),'cedar'),
            ((42,-145,393),(114,-24,481),(13,-26,25),'sprout'),
            ((58,-135,326),(127,23,412),(20,-16,26),'blade'),
            ((111,-100,289),(180,18,352),(8,4,23),'cedar'),
            ((104,-104,243),(167,-25,292),(23,1,12),'bluecoat'),
            ((72,-35,354),(113,112,385),(14,-3,36),'cedar'),
            ((42,1,339),(80,135,399),(8,-6,39),'tide'),
            ((106,-104,259),(166,-51,216),(17,5,9),'tide'),
            ((94,-130,211),(155,-83,189),(6,5,8),'bluecoat'),
        ]):
            plume('lance • %02d'%j,mat,f if j<2 else r if j in (6,7) else m,P(*p0),P(*q0),P(*B),16 if j!=5 else 12,X if j<4 else Z,.60)
        # The wind catches two free outer wisps above a quieter inner row.
        plume('crest • outer edge','cedar',r,P(13,-45,363),P(98,181,447),P(16,-4,64),23,X,.74)
        plume('crest • ray','tide',r,P(61,-53,314),P(144,122,355),P(18,-6,48),25,X,.72)
        plume('lance • dark split','bluecoat',m,P(85,-124,318),P(155,49,308),P(22,1,31),29,Z,.78)
        plume('lance • dew','sprout',m,P(55,-155,374),P(110,-36,485),P(18,-23,35),17,X,.66)
        plume('lance • stream','bluecoat',m,P(47,-179,348),P(82,-50,559),P(18,-32,28),23,X,.69)
        plume('crest • temple','blade',f,P(48,-230,313),P(70,-118,456),P(12,-35,2),18,X,.6)
    for j in range(-2,3):
        plume('ruff • bib','inkfur' if abs(j)!=1 else 'bluecoat',t,(j*31,-195,218),
              (j*41,-179,102+abs(j)*16),(j*4,-24,0),28,X,.67)
def brush():
    g='tail';f='tail tip'
    joint(g,tail,'body');joint(f,end,g)
    cord('brush • root','inkfur',g,[tail,(0,211,225),(4,258,185),(13,303,167),(12,348,157)],
        [(32,29),(36,41),(43,39),(58,50),(30,28)],M=24,lobes=5,depth=.038)
    plume('brush • arch','bluecoat',g,(0,163,270),(4,329,194),(2,-6,-25),42,X,.74)
    for i in (-1,1):
        P=lambda x,y,z:sx(i,x,y,z)
        plume('brush • curl','bluecoat',g,P(11,178,246),P(52,348,161),P(13,10,-27),36,Z,.78)
        plume('brush • root lock','inkfur',g,P(6,207,224),P(49,333,110),P(15,0,-26),35,Z,.64)
        plume('brush • curl','blade',g,P(2,221,249),P(53,357,192),P(13,0,-12),32,X,.81)
    cord('brush • heart','bluecoat',f,[(8,248,187),(7,307,178),(7,351,161),(13,402,135),(10,449,92)],
        [(33,26),(61,51),(66,59),(44,45),(2,2)],M=24,lobes=6,depth=.038)
    plume('brush • fall','inkfur',f,(8,272,158),(8,428,51),(0,3,-12),45,X,.78)
    # One sweeping parting with a broken cream rim on the dorsal side.
    cord('brush • silk','palefoam',f,[(20,268,244),(13,305,236),(19,337,244),(24,380,206),(14,413,172),(21,449,135)],
         [1.2,(19,12),(31,22),(35,25),(28,14),2.],M=20,lobes=3,depth=.063)
    plume('brush • loose curl','palefoam',f,(11,360,239),(19,262,223),(1,-3,21),18,X,.79)
    plume('brush • gust','sprout',f,(9,364,233),(-15,278,237),(6,5,25),15,X,.7)
    for i in (-1,1):
        P=lambda x,y,z:sx(i,x,y,z)+X*10
        plume('brush • shadow','inkfur',f,P(12,279,148),P(42,419,49),P(13,0,-9),36,Z,.73)
        plume('brush • lower','bluecoat',f,P(19,263,144),P(61,442,75),P(23,-3,-7),33,Z,.64)
        plume('brush • fan','blade',f,P(21,267,179),P(69,456,94),P(27,12,22),44,Z,.63)
        plume('brush • crest','tide',f,P(17,299,207),P(52,466,120),P(27,2,25),31,X,.66)
        plume('brush • velvet','blade',g,P(14,211,223),P(64,349,137),P(19,3,-15),36,X,.62)
        plume('brush • dart','blade',f,P(30,291,147),P(76,413,53),P(19,-8,12),20,Z,.76)
        plume('brush • winding','cedar',f,P(31,322,220),P(56,461,127),P(17,1,14),15,Z,.73)
        plume('brush • stream','tide',f,P(39,317,159),P(95,440,80),P(13,2,31),16,X,.69)
        plume('brush • loose tip','cedar',f,P(18,332,181),P(39,421,164),P(12,7,30),24,X,.53)
        plume('brush • lick','blade',f,P(6,337,137),P(85,462,61),P(31,12,8),18,X,.66)
        plume('brush • strand','tide',f,P(25,319,212),P(45,403,174),P(14,12,26),16,X,.65)
def stand():
    # Final arch of the back, angle of the hind pastern, and the asymmetric
    # sweep are sculpt adjustments in bind space. Refit the sockets as well.
    def fit(v,brush):
        x,y,z=v
        if brush:
            z+=sm(31,202,z)*80*(1-sm(186,343,y)) + 52*sm(258,400,y) - 32*sm(400,466,y)
            x-=sm(193,372,y)*30+24*sm(364,476,y)
            y-=sm(272,467,y)*19
        else:
            z+=sm(31,202,z)*(42+42*sm(-92,107,y))
        return V((x,y,z))
    which={v[0]:k for k,v in groups.items()}
    roots={k:fit(p,k.startswith('tail')) for k,(ob,p,i) in groups.items()}
    for k,(ob,p,i) in groups.items():
        groups[k]=ob,roots[k],i
        if ob.parent:ob.location=roots[k]-roots[which[ob.parent]]
    for ob,idx,m in meshes:
        brush=which[ob.parent].startswith('tail')
        for v in ob.data.vertices:v.co=fit(v.co,brush)
        ob.data.update()
        ob.location=-roots[which[ob.parent]]
    for n,(p,k,a,i,h,hock) in legs.items():
        legs[n]=fit(p,0),fit(k,0),fit(a,0),i,h,fit(hock,0)
def build():
    trunk()
    for i in (-1,1):
        for hind in (False,True):limb(i,hind)
    face()
    mantle()
    brush()
    stand()
