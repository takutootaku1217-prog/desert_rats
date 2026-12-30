extends RefCounted
## Display-only time in 60ths of a second. Start & stop are external edges.
## A regeneration tick is *not* another cast. All emitter births are deterministic.
const S=preload("res://tide/Status.gd")
const SHIELD=120
const SINGLE=102
const JEWEL=150
const LINGER=74
var crystal_ticks:=JEWEL
var single_ticks:=SINGLE
var spells={}
var birth:=-1
var cancelled:=-1
var renewal:=false
var streams:Array[Vector3i]=[]
var last:=-1
var serial:=0
var count:=0

func _init()->void:clear()
func clear()->void:
    spells={S.ATTACK:Vector2i(-1,-1),S.GUARD:Vector2i(-1,-1),S.SPECIAL:Vector2i(-1,-1)}
    birth=-1
    cancelled=-1
    streams=[]
    renewal=false
    last=-1
    serial=0
    count=0

func _update(at:int)->void:
    assert(at>=last)
    last=at
    while streams and streams[0].y>=0 and streams[0].y+LINGER<=at:
        streams.pop_front()

func set_buff(id:int,active:bool,at:int)->void:
    _update(at)
    assert(spells.has(id))
    var q:Vector2i=spells[id]
    var playing:=q.x>=0 and q.y<0
    if active==playing:return
    spells[id]=Vector2i(at,-1) if active else Vector2i(q.x,at)

func _cross(at:int)->void:
    birth=at
    cancelled=-1
    count+=1

func heal_once(at:int)->void:
    _update(at)
    if renewal:return
    if birth==at and cancelled<0:return
    _cross(at)
    # A second real single heal refreshes the lights and starts a new cross.
    for j in streams.size():
        if streams[j].z==0 and streams[j].y>at:streams[j].y=at
    streams.append(Vector3i(at,at+clampi(single_ticks,60,120),0))
    serial+=1

func set_regen(active:bool,at:int,intro:bool=true)->void:
    _update(at)
    if active==renewal:return
    renewal=active
    if active:
        if intro and not (birth>=0 and at-birth<crystal_ticks and cancelled<0):_cross(at)
        var same:bool=not streams.is_empty() and streams.back().x==at
        if same:streams.pop_back()
        for j in streams.size():
            if streams[j].z==0 and streams[j].y>at:streams[j].y=at
        streams.append(Vector3i(at,-1,1))
        serial+=1
    else:
        # No more births after this tick, but particles already moving have their own end times.
        assert(not streams.is_empty())
        streams[streams.size()-1].y=at

func stop(at:int)->void:
    _update(at)
    for key in spells:set_buff(key,false,at)
    set_regen(false,at)
    for j in streams.size():
        if streams[j].y<0 or streams[j].y>at:streams[j].y=at
    if birth>=0 and cancelled<0:cancelled=at

func snapshot(at:int)->Dictionary:
    var phases:Dictionary={}
    for key in spells:
        var q:Vector2i=spells[key]
        phases[key]=S.relative(at,q.x,q.y)
    var ages:Array[Vector3i]=[]
    for a in streams:
        if at<a.x or (a.y>=0 and at>=a.y+LINGER):continue
        ages.append(Vector3i(at-a.x,a.y-a.x if a.y>=0 else -1,a.z))
    return describe(phases,S.relative(at,birth,cancelled),ages,crystal_ticks)

static func describe(phases:Dictionary,crossing:Vector2i,ages:Array[Vector3i],length:int)->Dictionary:
    var flags:=0
    for id in phases:
        if S.still_on(phases[id]):flags|=id
    for a in ages:
        if a.z==1 and (a.y<0 or a.x<a.y):flags|=S.HOT
    length=clampi(length,120,180)
    var t:=crossing.x
    var u:=float(maxi(t,0))/length
    # Visible at F000. Rise and opacity decay are independent of the particle schedule.
    var strength:=(1.-smoothstep(.26,1.,u))*S.level(crossing)
    if t<0 or t>=length:strength=0.
    if strength>.0001 and S.still_on(crossing):flags|=S.HEAL
    return {"FX":phases,"flags":flags,"burst":t if strength>.0001 else -1,
        "progress":clampf(u,0.,1.),"strength":strength,"streams":ages,"hold":float(bool(flags&S.HOT)),
        "aura":-1,"cross_length":length}

static func together(tick:int,mask:int,cut:int=-1,delay:int=0,jewel:int=JEWEL,one:int=SINGLE)->Dictionary:
    var phases:Dictionary={}
    for key in [S.ATTACK,S.GUARD,S.SPECIAL]:
        phases[key]=S.relative(tick,0 if mask&key else -1,cut)
    var lighting:=(mask&(S.HEAL|S.HOT))!=0 and (cut<0 or cut>delay)
    var cast:=S.relative(tick,delay if lighting else -1,cut)
    var ages:Array[Vector3i]=[]
    if lighting and tick>=delay:
        var on:=int(bool(mask&S.HOT))
        var limit:=cut-delay if cut>=0 else -1
        if not on:limit=mini(one,limit) if limit>=0 else one
        if limit<0 or tick-delay<limit+LINGER:ages.append(Vector3i(tick-delay,limit,on))
    return describe(phases,cast,ages,jewel)
