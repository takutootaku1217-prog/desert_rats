extends RefCounted
## Pure clock. No engine time, angle, stat, save, HP, or inventory dependency.
## Timings in ticks, f=60. Single and HOT share one, independently triggered opening.
const ATTACK:=1
const GUARD:=2
const SPECIAL:=4
const HEAL:=8
const HOT:=16
const FAMILY:=ATTACK|GUARD|SPECIAL
const ALL:=FAMILY|HEAL|HOT
const GUARD_EDGE:=60
const ONE_END:=96
const LOOP:=96
const FADE:=12
const HOLD:=-1
var phase:Dictionary={}
var cast:=HOLD
var cancel:=HOLD
var spring:=HOLD
var drain:=HOLD
var rejuvenation:=false
var _last:=0

func clear()->void:
    _last=0
    phase={ATTACK:Vector2i(-1,-1),GUARD:Vector2i(-1,-1),SPECIAL:Vector2i(-1,-1)}
    cast=-1
    cancel=-1
    spring=-1
    drain=-1
    rejuvenation=false
func _init()->void:clear()

## Pass the authoritative rising/falling edge. Refreshing an active buff does not re-arm it.
func set_buff(id:int,active:bool,at:int)->void:
    assert(id in phase and at>=_last)
    _last=at
    var pair:Vector2i=phase[id]
    var on:=pair.x>=0 and pair.y<0
    if on==active:return
    phase[id]=Vector2i(at,-1) if active else Vector2i(pair.x,at)

## Trigger an actual single-heal event. Ticks of a sustained heal don't call this.
func heal_once(at:int)->void:
    assert(at>=_last)
    _last=at
    if rejuvenation:return
    cast=at
    cancel=-1

## True once starts a HOT, repeated True does absolutely nothing. Set intro=false for restore.
func set_regen(active:bool,at:int,intro:bool=true)->void:
    assert(at>=_last)
    _last=at
    if active==rejuvenation:return
    if active:
        var playing:=cast>=0 and cancel<0 and at<cast+ONE_END
        if intro and not playing:heal_once(at)
        spring=at
        drain=-1
    else:
        drain=at
        if cast>=0 and at<cast+ONE_END:cancel=at
    rejuvenation=active

func stop(at:int)->void:
    for id in phase:set_buff(id,false,at)
    set_regen(false,at)
    if cast>=0 and cancel<0:cancel=at

## Time-relative snapshot. The four activation times can differ.
func snapshot(at:int)->Dictionary:
    var rows:Dictionary={}
    for id in phase:
        var a:Vector2i=phase[id]
        rows[id]=relative(at,a.x,a.y)
    return compose(rows,relative(at,cast,cancel),relative(at,spring,drain))

static func relative(at:int,start:int,stop_at:int)->Vector2i:
    if start<0 or at<start:return Vector2i(-1,-1)
    return Vector2i(at-start,stop_at-start if stop_at>=0 else -1)
static func level(q:Vector2i)->float:
    if q.x<0 or q.y==0:return 0.
    if q.y<0 or q.x<q.y:return 1.
    return 1.-smoothstep(0.,float(FADE),float(q.x-q.y+1))
static func still_on(q:Vector2i)->bool:return q.x>=0 and (q.y<0 or q.x<q.y)
static func frozen(q:Vector2i)->int:
    return q.x if q.y<0 else mini(q.x,q.y-1)

static func compose(events:Dictionary,one:Vector2i,hot:Vector2i)->Dictionary:
    var mask:=0
    for id in events:
        if still_on(events[id]):mask|=int(id)
    if still_on(hot):mask|=HOT
    var a:=frozen(one)
    var b:=frozen(hot)
    var act:=level(one) if a>=0 and a<ONE_END else 0.
    var glow:=level(hot)*smoothstep(0.,17.,float(b))
    # Delayed cross-fade if HOT and the one-off are born together.
    if act>0. and b==a:glow*=smoothstep(26.,61.,float(a))
    if act>0. and still_on(one):mask|=HEAL
    return {"FX":events,"burst":a if act>0. else -1,"strength":act,
            "aura":1+posmod(b,LOOP) if glow>0. else -1,"hold":glow,"flags":mask}

## Offline shortcut for simultaneous fixtures. Same compose() as the external API.
static func together(frame:int,flags:int,cut:int=-1,heal_delay:int=0)->Dictionary:
    var rows:Dictionary={}
    for id in [ATTACK,GUARD,SPECIAL]:
        rows[id]=relative(frame,0 if flags&id else -1,cut)
    var heal:=relative(frame,heal_delay if flags&HEAL else -1,cut)
    var hot:=relative(frame,heal_delay if flags&HOT else -1,cut)
    return compose(rows,heal,hot)
