extends RefCounted
## Camera-space timings only. A STOP is an independent input and never
## follows from the opening ending. No character, movement or combat state here.
const FPS:=60.0
const ENTRY:=42
const PERIOD:=144
const EXIT:=186
const LENGTH:=240
const FIRST:=120
const CUT:=330
const END:=384
const QUICK:=12
const IDS:=["A","D","S"]
const EDITIONS:=["旧版","新B","修正版"]
const KINDS:=["攻撃強化","防御強化","特殊強化"]
const HANDOFF:=14
const SHORT_LOOP:=156
const SMALL_AT:=[0,29,75,105]
const SMALL_LIFE:=[42,40,45,39]
const SMALL_POSE:=[48,96,96,48]
const LARGE_ACCENT:=[0,0,-4,1,-2]
const LEVEL:=0
const NEW_B:=1
const ADJUST:=2
const HOLD:=-1

static func seconds_to_ticks(opening_seconds:float)->int:
    return clampi(roundi(opening_seconds*FPS),60,180)

static func cycle(n:int)->int:
    if n<ENTRY:return maxi(n,0)
    return ENTRY+posmod(n-ENTRY,PERIOD)

static func passes(span:int)->int:
    return clampi(roundi(float(span)/40.0),2,5)

static func edge(i:int,span:int,count:int)->int:
    if i==count:return span
    return roundi(float(span*i)/count)+int(LARGE_ACCENT[i])

static func marks(t:int,opening:int)->Array:
    # Vector3i (art tick, side, cycle id). The only mirroring is the decision
    # at birth. A sign cannot change sides or switch to a different motion.
    var result:Array=[]
    if t<=0:return result
    var count:=passes(opening)
    if t<opening:
        for i in count:
            var a:=edge(i,opening,count)
            var b:=edge(i+1,opening,count)
            if t<a or t>=b:continue
            var ink:=1+roundi(41.*(t-a)/float(b-a-1))
            result.append(Vector3i(ink,1 if i%2==0 else -1,i))
            break
    var u:=t-opening+4
    if u<0:return result
    # A small mark takes over the opposite flank during the last sparks.
    # A short pause at the end of the 156-tick phrase leaves just the embers.
    var at:=u%SHORT_LOOP
    for i in 4:
        var age:=at-int(SMALL_AT[i])
        var life:=int(SMALL_LIFE[i])
        if age<0 or age>=life:continue
        var ink:=int(SMALL_POSE[i])+1+roundi(43.*age/float(life-1))
        var side:=1 if (i+count)%2==0 else -1
        result.append(Vector3i(ink,side,5+i+floori(u/float(SHORT_LOOP))*4))
    return result

static func tail(method:int,cut:int)->int:
    return 54 if method!=ADJUST and cut>=EXIT and (cut-EXIT)%PERIOD==0 else QUICK

## All production and test displays sample exactly this one time function.
## Old and B retain their original outro at a planned native loop join.
## An asynchronous release never queues the next glyph.
static func sample(method:int,kind:int,tick:int,opening:int=FIRST,cut:int=HOLD,emergency:bool=false)->Dictionary:
    opening=clampi(opening,60,180)
    var n:=maxi(0,tick)
    var releasing:=cut>=0 and n>=cut
    var e:=n-cut if releasing else -1
    var stop:=QUICK if emergency else tail(method,cut)
    var off:=releasing and (e>=stop or cut==0)
    var intensity:=1.0
    if releasing and stop==QUICK:
        n=maxi(cut-1,0)
        intensity=1.0-smoothstep(0.,float(QUICK),float(e+1))
    var frame:=cycle(n)
    if releasing and stop!=QUICK:frame=mini(LENGTH-1,EXIT+e)
    var key:String=("" if method==LEVEL else "B")+IDS[kind]
    var phase:=3 if off else (2 if releasing else (0 if n<(opening if method==ADJUST else ENTRY) else 1))
    var s:={"phase":phase,"frame":frame,"gain":0.0 if off else intensity,"book":key,
            "back":frame,"front":frame,"ground":frame,"overlay":"","under":-1,"over":-1,
            "back_a":1.0,"front_a":1.0,"overlay_a":0.0,"marks":[],"sign_a":1.0,
            "protected":0.,"elapsed":e,"full":false}
    if off or method!=ADJUST:return s
    var d:=n-opening
    if kind==0:
        # Only the freshly isolated back of R_Heat can appear here.
        # The old composited A rear holds transferred pieces of the glyph. Never sample it.
        s.book="RA" if d<0 else "BA"
        s.front=-1
        s.ground=-1
        s.back=n if d<0 else cycle(ENTRY+HANDOFF+d)
        if d>=-HANDOFF and d<0:
            s.overlay="BA"
            s.under=ENTRY+HANDOFF+d
            s.overlay_a=smoothstep(-float(HANDOFF),0.,float(d))
            s.back_a=1.-s.overlay_a
        s.marks=marks(n,opening)
        s.sign_a=1.0 if not releasing else 1.-smoothstep(0.,7.,float(e+1))
        if s.sign_a<.001:s.marks=[]
        s.full=n<opening
        s.protected=smoothstep(-8.,1.,float(d))
    elif kind==1:
        # Keep the actual old glass and reflections at native speed.
        # On the last 12 ticks unwind its original contour (cells 196..207).
        # The B book starts on its *sustain* frames and cannot replay the flash.
        s.ground=-1
        var co:=cycle(ENTRY+4+d)
        if d<0:
            s.book="D"
            s.back=n
            s.front=n if d < -12 else 208+d
            s.full=true
            if d>=-HANDOFF:
                s.overlay="BD"
                s.under=cycle(ENTRY+HANDOFF+d)
                s.over=co if d>=-4 else -1
                s.overlay_a=smoothstep(-float(HANDOFF),-1.,float(d))
                s.front_a=1.-smoothstep(-4.,0.,float(d))
                s.back_a=1.-s.overlay_a
        else:
            s.book="BD"
            s.back=cycle(ENTRY+HANDOFF+d)
            s.front=co
        s.protected=smoothstep(-5.,2.,float(d))
    else:
        s.book="RS"
        # Same two arcs throughout. At the hand-over, reduce only the extra
        # initial accent. White cores remain white in the regular current.
        s.protected=smoothstep(-10.,7.,float(d))
        s.full=d<0
        s.front_a=1.-.045*s.protected
        s.back_a=1.-.057*s.protected
        if releasing:s.ground=-1 if e>2 else frame
    return s
