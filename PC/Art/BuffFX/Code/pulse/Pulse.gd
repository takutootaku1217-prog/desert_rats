extends Node2D
## Only special-buff art. All times are local ticks at 60 Hz.
## submit() is seekable. A game may instead send set_effect() edges and advance().
## Skin supplies a projected moving set of pegs. No species, facing or action table here.
const F=preload("res://pulse/Folio.gd")
const Holdout=preload("res://pulse/Veil.gdshader")
const Radiance=preload("res://pulse/Light.gdshader")
const Contact=preload("res://pulse/Contact.gdshader")
const ACCENTS=[106,86,115,94,109,84,103,91]
const TOTAL=788
const TAIL=40
const FLOOR=1
const BACK=2
const FRONT=4
const RIM=8
const ALL=15
var layers:int=ALL
var ink:Dictionary
var stamp:Sprite2D
var pool:Sprite2D
static var disk:ImageTexture
var ground:=ShaderMaterial.new()
var reflect:=ShaderMaterial.new()
var veil:=ShaderMaterial.new()
var sheets:Array[Sprite2D]=[]
var codes:=PackedStringArray()
var count:int=0
var sector:int=-1
var beat:int=-1
var flash:bool=false
var snap:int=-1
var coating:float=1.
var heat:PackedVector4Array=PackedVector4Array()
var _age:float=-1.
var _off:int=-1
var _sent:int=-1
var _active:bool=false
var _elapsed:int=0
var transparent_pass:bool=false
var _small:float=0.
var _skin:Dictionary
var _actor:Sprite2D
var _seed:int=0
var _seed_now:int=0

func _ready()->void:
    ink=F.open("Ink")
    veil.shader=Holdout
    reflect.shader=Contact
    stamp=F.sprite(self,"Reflection",7)
    stamp.material=reflect
    if not disk:
        var im=Image.create(2,2,false,Image.FORMAT_RGBA8)
        im.fill(Color.WHITE)
        disk=ImageTexture.create_from_image(im)
    pool=Sprite2D.new()
    pool.name="LocalBounce"
    pool.texture=disk
    pool.z_index=1
    add_child(pool)
    ground.shader=Radiance
    pool.material=ground
    heat.resize(8)
    _unset()

func set_effect(active:bool,variant:int=0)->void:
    if active==_active:return
    _active=active
    if active:
        _seed=variant
        _off=-1
        _sent=-1
        _age=0.
    elif _age>=0.:
        _off=_sent+1
        if _off==0:_unset()

func advance(seconds:float,skin:Dictionary,actor:Sprite2D)->void:
    if _age<0.:return
    _sent=floori(_age+1.e-7)
    submit(_sent,_off,skin,actor,_seed)
    _age+=maxf(0.,seconds)*60.
    if not _active and _off>=0 and _sent>=_off+TAIL:_age=-1.

static func accent(age:int)->Vector3i:
    if age<0:return Vector3i(-1,-1,0)
    var rest:=age%TOTAL
    var serial:=floori(age/float(TOTAL))*ACCENTS.size()
    for n in ACCENTS:
        if rest<n:return Vector3i(serial,rest,n)
        rest-=n
        serial+=1
    return Vector3i(-1,-1,0)

static func step(at:int)->int:
    if at<0:return -1
    if at<9:return 1
    if at<17:return 2
    if at<19:return 3
    if at<29:return 4
    if at<45:return 5
    if at<61:return 6
    if at<78:return 7
    return 8

static func noise(index:int,seed_id:int=0)->float:
    # Stateless irregular offsets for each tuft. No random seek differences.
    var q:=posmod(672123+index*73841+seed_id*192971,15485863)
    var b:=((q ^ (q>>11))*7933)%15485863
    return (((b ^ (b>>7))*5669)%15485863)/15485863.

func _unset()->void:
    for j in count:sheets[j].hide()
    count=0
    stamp.hide()
    pool.hide()
    sector=-1
    flash=false
    beat=-1
    snap=-1

func _val(root:int,bias:float=0.)->Vector2:
    var q:Array=_skin.root[root]
    return F.xy(q).lerp(F.xy(q,2),bias)

func _peg(root:int)->Vector2:
    return _val(root,.22)

func _shoe(side:int)->Vector2:
    # RGBA-only surfaces can use the low pair if there are no shoe markers.
    if _skin.has("sole"):return F.xy(_skin.sole[side])
    return _val(6+side,.51)

func _bind(skin:Dictionary,actor:Sprite2D)->void:
    _actor=actor
    _skin=skin
    var undo:=global_transform.affine_inverse()
    var eyes:=F.eyes(skin)
    var radius:=clampf(float(skin.unit)*5.95,5.2,7.6)
    veil.set_shader_parameter("horizontal",Vector3(undo.x.x,undo.y.x,undo.origin.x))
    veil.set_shader_parameter("vertical",Vector3(undo.x.y,undo.y.y,undo.origin.y))
    var focus:=Vector2(eyes.x+eyes.z,eyes.y+eyes.w)*.5
    var low:float=smoothstep(-13.,-4.,focus.y-float(skin.belt[1]))
    var breadth:float=absf(eyes.x-eyes.z)*.55
    var zone:=Vector4(focus.x,focus.y-2.7*low,breadth+radius*(1.62+.62*low),radius*(1.62+.91*low))
    veil.set_shader_parameter("face_zone",zone)
    veil.set_shader_parameter("gaze",eyes)
    veil.set_shader_parameter("radius",radius)
    _small=1.-smoothstep(.7,1.84,absf(get_global_transform_with_canvas().get_scale().x))
    veil.set_shader_parameter("contrast",_small*.95)
    reflect.set_shader_parameter("gaze",eyes)
    reflect.set_shader_parameter("eye_radius",radius)

func _bounce(t:int,u:float,strength:float)->void:
    pool.visible=(layers&FLOOR)!=0 and not transparent_pass
    if not pool.visible:return
    var open:float=smoothstep(1.,16.,t)
    var pressure:float=1.-smoothstep(17.,45.,t)
    var fall:float=1.-smoothstep(12.,36.,_elapsed)
    var second:float=exp(-pow((t-64.)/9.,2.))
    var amount:float=.084+.46*open*pressure+.153*second
    pool.position=Vector2(.0,1.3*u)
    var reach:float=clampf(_skin.waist/21.,.88,1.63)
    pool.scale=Vector2(42.*lerpf(u,reach,.53),13.*u)
    ground.set_shader_parameter("strength",amount*strength*fall)

func _shine(t:int,strong:float,g:int)->void:
    if not (layers&RIM) or not is_instance_valid(_actor) or not _actor.visible:
        stamp.hide()
        return
    var u:float=_skin.unit
    var after:=1.-smoothstep(.0,16.,float(_elapsed))
    var gather:=smoothstep(-1.,13.,t)
    var top:=1.-smoothstep(17.,25.,t)
    var coast:=1.-smoothstep(20.,55.,t)
    var pinch:=1.-smoothstep(18.,20.,t) if t>=17 else .0
    stamp.visible=after>.005
    if not stamp.visible:return
    stamp.texture=_actor.texture
    stamp.region_rect=_actor.region_rect
    stamp.offset=_actor.offset
    stamp.transform=_actor.transform
    var width:float=clampf(_skin.waist/21.,.88,1.47)
    for j in 8:
        var k:=_val(j,.12)
        var drift:float=sin(t*.128+g+j*2.56)
        var crest:float=[1.,.93,.86,.70,.62,.54,.83,.71][j]
        var push:float=.27+.105*drift+crest*(gather*top*.25+coast*.44*gather+.41*pinch)
        heat[j]=Vector4(k.x,k.y,(12.4 if j<=1 else 9.7)*u*sqrt(width),push*strong*after)
    var soles:=_shoe(0)
    var sole2:=_shoe(1)
    var contact:=smoothstep(6.,16.,t)*(1.-smoothstep(20.,44.,t))
    reflect.set_shader_parameter("laces",Vector4(soles.x,soles.y,sole2.x,sole2.y))
    reflect.set_shader_parameter("instep",contact*strong*after)
    # Localized reflected light moves across the upper silhouette, following the wing.
    var span:=smoothstep(22.,34.,t)*(1.-smoothstep(42.,62.,t))
    var sweep:=smoothstep(22.,56.,t)
    var bank:=_leading(beat,_seed_now)
    var side:=float(bank*2-1)
    var crown:=Vector2(lerpf(_skin.bbox[0],_skin.bbox[2],.5+side*(.47-.77*sweep)),_skin.bbox[1]+u*(14.-9.*span))
    var overhead:=1. if beat%2==0 else .41
    reflect.set_shader_parameter("arc",Vector4(crown.x,crown.y,22.*u,.83*span*overhead*after))
    reflect.set_shader_parameter("pegs",heat)
    reflect.set_shader_parameter("unit",u)
    reflect.set_shader_parameter("hue",(.07+.29*pinch+.085*coast*gather)*strong*after)
    reflect.set_shader_parameter("scale",_actor.scale.x)
    reflect.set_shader_parameter("shift",_actor.position)

func _ink(group:String,a:int,z:int,loc:Vector2,sx:float,sy:float,k:float=1.,rot:float=.0)->void:
    # a is the local age at the last live tick. Never spawn after a negative edge.
    if a<0 or k<=.004:return
    if not (layers & (FLOOR if z<=2 or group=="Skid" else BACK if z<6 else FRONT)):return
    var book:Dictionary=ink.groups[group]
    var frame:=a
    if frame>=book.strip.size():return
    if _elapsed:
        var peak:int=0
        match group:
            "Wing","Roll":peak=16
            "Billow","Clove":peak=15
            "Cuff","Belt","Wake":peak=17
            "Pierce","Lift":peak=2
            "Instep":peak=11
            "Sole","Star","Scale","Skid":peak=6
            "Bind":peak=13
            "Bract":peak=9
        if a<peak and group in ["Wing","Clove","Roll","Billow"]:
            # Early release. Transfer the energy in this *existing* plume to
            # the fraying track. Its footprint comes from the captured brush.
            var box:Array=ink.sizes[book.strip[a]]
            var amount:=smoothstep(0.,5.,_elapsed)
            var reach:=.36+.64*smoothstep(0.,7.,a)
            if amount>.01:
                var edge:Dictionary=ink.groups.Fray
                var out:=int((_elapsed-1)*lerpf(1.31,1.,reach))
                var power:=k*amount*reach*(1.-smoothstep(11.,35.,_elapsed))
                if out<edge.strip.size() and power>.002:
                    var x:float=clampf(box[0]/32.,.17,1.28)
                    var y:float=clampf(box[1]/24.,.19,1.96)
                    _cel(edge.strip[out],z,loc,sx*x,sy*y,power,rot)
            k*=1.-amount
            if k<=.003:return
        elif a<peak:
            if group in ["Pierce","Lift"]:
                if a<=0:return
                frame=mini(11,3+_elapsed)
            elif group=="Instep":
                # A release before the peak may never create a flash.
                frame=mini(8,a+_elapsed) if a<9 else mini(44,11+_elapsed)
                if a<9:k*=1.-smoothstep(0.,7.,_elapsed)
            elif group=="Cuff":
                frame=clampi(32+_elapsed,32,52)
                k*=.34+.59*smoothstep(0.,13.,a)
            elif group=="Bract":
                frame=mini(43,19+_elapsed)
                k*=.46+.51*smoothstep(0.,9.,a)
            elif group in ["Sole","Skid","Belt","Bind","Wake"]:
                # Do not cut to the full-width stroke when the mark barely began.
                frame=mini(a+mini(_elapsed,2),peak-1)
                loc+=Vector2(.0,-.19*_elapsed*absf(sy))
            else:
                frame=mini(30,12+_elapsed)
                k*=.63
            var life:=clampf(5.+11.*a/peak,4.,15.)
            k*=1.-smoothstep(0.,life,_elapsed)
        else:
            frame+=floori(_elapsed*maxf(1.,(float(book.end)-a)/39.))
            k*=1.-smoothstep(12.,float(TAIL),_elapsed)
    if frame>=book.strip.size() or k<=.003:return
    _cel(book.strip[frame],z,loc,sx,sy,k,rot)

func _cel(id:String,z:int,loc:Vector2,sx:float,sy:float,k:float,rot:float)->void:
    var r:Array=ink.frames[id]
    if count==sheets.size():
        sheets.append(F.sprite(self,"Paint%02d"%count))
        codes.append("")
    var p:=sheets[count]
    if codes[count]!=id:
        F.mount(ink.textures[int(r[0])],p,r)
        codes[count]=id
    p.z_index=z
    p.material=veil if z>=6 else null
    p.transform=Transform2D(Vector2(sx/r[7],0.),Vector2(0.,sy/r[7]),loc)
    if rot!=0.:
        p.transform=Transform2D(Vector2.from_angle(rot)*(sx/r[7]),-Vector2.from_angle(rot).orthogonal()*(sy/r[7]),loc)
    p.modulate.a=clampf(k*coating,0.,1.)
    p.show()
    count+=1

func _arc(anchor:Vector2,t:int,side:float,w:float,h:float,amount:float=1.)->void:
    _ink("Wake",t,5,anchor,side*w,h,amount*.97)
    _ink("Belt",t,10,anchor,side*w,h,amount)

func _gather(t:int,u:float,g:int)->void:
    # Small teardrops run against the outward strokes, then collapse into a joint.
    if t>22:return
    for j in 7:
        var k:int=[0,1,2,7,4,6,3][j]
        var at:=t-(j*3)%8
        if at<0 or at>15:continue
        var d:=float(2*(k%2)-1)
        var r:float=noise(g*11+j)
        var x:=_peg(k)
        var a:=Vector2(d*(8.+r*14.),-4.-r*12.)*u
        var f:=1.-smoothstep(1.,14.,at)
        var rise:=float(at)*.75
        var loc:=x+a*f+Vector2(d*3.*sin(f*PI),u*rise*.68)
        var power:=1.-smoothstep(11.,15.,at)
        _ink("Star" if j%3!=1 else "Scale",at+2,9,loc,d*u*.87,u*.74,power)

func _small_cuffs(t:int,u:float,g:int,id:int)->void:
    # Follow projected inner pegs on the near side, not a circular emitter.
    for i in 8:
        var d:=float(2*(i%2)-1)
        var front:bool=_skin.root[i][4]>=-1.
        var mount:=_val(i,.67 if front else .29)
        var v:=u*(.95 if i<2 else .74 if i<6 else .7)
        var main:int=(g+i)%3
        var a:int=t-[0,1,4,6,7,3,1,5][i]
        var weight:float=.99 if front else .68
        if t>18 and i<=4:weight*=1.-.72*smoothstep(18.,23.,t)*(1.-smoothstep(36.,48.,t))
        if i==4 or i==5:weight*=.51
        var border:=smoothstep(0.,12.,t)
        var shrink:float=1.-.14*border*(1.-smoothstep(13.,17.,t))
        _ink("Cuff",a,9,mount,d*v*shrink,v*shrink,weight)
        # A return cuff travels through a quieter exposure on the other hand.
        var lag:int=47+i*3+int(noise(i+g*15)*5.)
        if main==1 or i==0 or i==3:
            var tweak:=t-lag
            _ink("Cuff",tweak,9,mount,d*.65*v,.72*v,.69*weight)
        if i in [0,1,6,7]:
            var from:=_val(i,.36) if i<2 else _shoe(i-6)
            var fade:=1.-smoothstep(17.,25.,t)
            if t<15 and i>=6:continue
            var size:float=u*(.76 if i<2 else .57)
            var impulse:=t-16
            var local:=impulse
            var gain:=1.
            if id>0:
                var pick:=noise(g*8+i,73)
                if id%2==1 and (i+g)%2!=0:continue
                if pick<.25:local+=1
                if pick>.66:local-=1
                if id%2==1:
                    size*=.73
                    gain=.87
                elif i>1:size*=.91
            _ink("Pierce" if i<2 else "Lift",local,11,from,d*size,size,gain if fade>.1 else .82)

func _sparkles(tick:int,u:float,g:int)->void:
    # Each glimmer is its own changing cel. Their clocks run through the pulse seam.
    for j in 10:
        var repeat:int=[43,59,51,74,46,69,65,56,77,53][j]
        var when:=tick-(j*9+7)%24
        if when<0:continue
        var a:=when%repeat
        if a>=32:continue
        var transit:=floori(when/float(repeat))
        var id:=j*7121+transit
        var r:=noise(id,g)
        var s:=noise(id+8931,g)
        var d:=float(2*(j%2)-1)
        var region:int=(j*2)%8+j%2
        var pin:=_peg(region)
        var loc:=pin+u*Vector2(d*(1.+r*17.),-s*(24. if j<6 else 7.))
        var v:float=u*(.47+r*.61)*(.96+.27*_small)
        _ink("Star" if j%3==0 else "Scale",a,11 if j%4!=2 else 5,loc,d*v,v,.84+.16*s)

func _lock(phase:int,t:int,u:float,salt:int,strong:float)->void:
    # Project a short row of hand-inked strokes onto the chord between moving joints.
    # Use the same numbered screen side throughout a beat, including fast turns.
    var hand:=phase
    var d:=float(hand*2-1)
    var near_side:=_val(hand,.66)
    var arm:=_val(hand+2,.87)
    var leg:=_val(6+hand,.69)
    var front:bool=_skin.root[2+hand][4]>-2.
    var cross:=_val(1-hand,.58)
    var chord:Vector2=cross-arm
    var span:float=clampf(chord.length()/36.,.62*u,1.4*u)
    var drawangle:float=clampf(Vector2(-d*chord.x,chord.y).angle(),-.73,.18)*(-d)
    var force:=1. if front else .80
    # The shoulder bloom masks the seam of the trailing plume, then breaks at the tip.
    _ink("Bract",t-17,9,near_side,d*.91*u,u*.88,minf(1.,strong+.24)*force,-d*.16)
    _ink("Bract",t-19,9,arm,d*.69*u,u*.68,.96*force,-.19*d)
    _ink("Bract",t-30,9,leg,d*.62*u,u*.61,.94,.18*d)
    _ink("Bract",t-38,9,cross,-d*.69*u,.68*u,.91)
    var cross_dir:float=smoothstep(4.,13.,arm.y-cross.y)
    var lean:float=.51+.47*cross_dir
    _ink("Bind",t-22,10,arm,-d*span,u*(.63+.24*cross_dir),lean,drawangle)
    if t>45:
        _ink("Bract",t-56-int(noise(salt)*6.),9,_val(3-hand,.76),-d*.54*u,u*.53,.83,-.17*d)
    # Local contact paths are shorter on the far shoulder.
    if t>24:
        var ankle:=_val(7-hand,.52)
        _ink("Cuff",t-25,8,ankle,d*.79*u,u*.76,.86)

# Four different shoulder attacks, each answered by a quieter gesture.
# Keep the original onset for all actors. On sustained passes change the
# starting shoulder and the order of the smaller and larger calls. The pulse
# durations cycle separately. No global random state or changes on turning.
static func phrase(id:int,variant:int)->int:
    if id<=0:return 0
    # Reserve the shared first stroke in the first bar. Shuffle only the
    # remaining three strong attacks, so every actor sees all eight designs.
    if id<8 and (id&1)==0:return 2+posmod(id-2+2*variant,6)
    return posmod(id+2*(3*(id>>3)+variant),8)

static func _leading(id:int,variant:int)->int:
    if id==0:return 0 if variant==0 else int(noise(variant*59+3)>.52)
    var part:=phrase(id,variant)
    var hand:int=[0,1,1,0,0,1,1,0][part]
    return hand ^ ((variant+(id>>3))&1)

# Keys of one tuft run close together at release, then its curls hang in
# the air for a few extra ticks. Only the spacing between authored cels changes.
static func _rush(at:int,extra:int)->int:
    if at<2 or extra<=0:return at
    var run:=smoothstep(2.,15.,at)
    var drift:=1.-smoothstep(20.,44.,at)
    return at+roundi(run*drift*extra)

func _burst(id:int,t:int,size:int,u:float,g:int)->void:
    var salt:=id*15263+g*59
    var most:bool=(id&1)==0
    var hand:int=_leading(id,g)
    var d:float=float(2*hand-1)
    var h:float=1. if id==0 else (.9+noise(salt+27)*.16 if most else .69+noise(salt+31)*.14)
    var w:float=clampf(.49*u+.51*_skin.waist/18.,.74,1.64)
    var torso:=F.xy(_skin.belt)
    var gap:float=absf(float(_skin.root[1][0]-_skin.root[0][0]))
    var curl_width:float=clampf(.8*u+.2*gap/40.,.71,1.48)
    var pitch:float=u*(1.+(noise(salt+9)-.46)*.11)
    var stem:=_peg(hand)
    var high:float=clampf((stem.y-_skin.bbox[1]+16.*u)/64.,u*.75,u*1.16)
    # One leading crest. The other side originates lower and turns inwards later.
    _lock(hand,t,u,salt,h)
    var part:=phrase(id,g)
    var next:=1-hand
    var rooted:=_val(next,.20)
    var wave:=_peg(2+hand)
    var early:int=[0,1,8,0,4,3,0,6][part]
    var late:int=[0,2,0,7,1,4,8,1][part]
    var wing:=_rush(t-17-late,early)
    var lift:=smoothstep(22.,48.,float(wing+_elapsed))
    var stable:=Vector2(d*20.*u,_skin.bbox[1]+43.*u)
    var length:float=[1.,.68,.94,.84,.94,.74,.99,.80][part]
    var height:float=[1.,.84,1.,.82,.96,.74,.98,.83][part]
    var xs:=curl_width*(.95+.10*h)*h
    if part==1:
        # Hand closes over the first spiral. The next crescent peels off below the wrist.
        _ink("Billow",_rush(t-18,8),4,stem,d*.88*curl_width,u*.84)
        _ink("Wing",t-26,4,wave,d*.73*curl_width,u*.53,.83)
    elif part==5:
        # A breath from the shin. A shorter curl answers from the distant upper arm.
        _ink("Wing",wing,4,_val(6+hand,.24),d*.82*xs,high*.55,.93)
        _ink("Roll",_rush(t-18,4),4,rooted,-d*.73*curl_width,high*.90)
    else:
        _ink("Wing",wing,4,stem.lerp(stable,.76*lift),d*xs*length,high*h*height,.99)
    var rest:int=[21,27,24,17,25,20,17,29][part]
    var turn:=_rush(t-rest,4 if part in [3,6] else 0)
    if part in [2,6]:
        # The strong stroke crosses the back before the other shoulder answers.
        _ink("Roll",turn,4,rooted,-d*.88*curl_width*h,high*h*(.99 if part==6 else .84),.96)
    elif part==4:
        # Two crests with independent heights and tips. No mirrored simultaneous hits.
        var twin:=t-24
        _ink("Wing",twin,4,rooted,-d*.81*curl_width,high*.80,.92)
        _ink("Roll",turn,4,wave,d*.73*curl_width,high*.76,.88)
    else:
        _ink("Roll",turn,4,_val(hand,.19),d*.92*curl_width*h,high*.89*h,.97)
    var far_lag:int=[0,3,0,5,5,3,0,1][part]
    var delayed:=_rush(t-20-int(noise(salt)*6.)-far_lag,7 if part in [2,7] else 0)
    var split:float=smoothstep(22.,50.,delayed+_elapsed)
    var low:float=h*pitch
    var fold_at:=Vector2(-d*18.*u,torso.y-6.*u)
    _ink("Billow",delayed,4,rooted.lerp(fold_at,.43*split),-d*curl_width*.86*h,low*.89)
    if not most:_ink("Clove",t-20,3,wave,d*curl_width*.83*h,.68*low,.96)
    var lag:int=27+int(7.*noise(salt+104))
    var arm:=_val(2+next,.56)
    var up:float=_skin.root[2+next][4]
    var z:=9 if up>0. else 5
    _ink("Clove",t-lag,z,arm,-d*curl_width*.82*h,.81*low,.91)
    if most:
        var foot_time:int=[21,21,31,21,19,21,28,21][part]
        _ink("Billow",_rush(t-foot_time,5 if part==4 else 0),3,_peg(6+hand),d*curl_width*.99,.98*u,.98)
        _ink("Clove",t-(18 if part==2 else 24),4,_val(7-hand,.28),-d*curl_width*.92,u*.85,.91)
    elif part in [3,5]:
        _ink("Clove",t-22,4,_val(7-hand,.28),-d*curl_width*.73,u*.64,.89)
    # One linked orbit is anchored on the waist. The return stroke arrives out of phase.
    var lean:float=clampf(absf(_skin.neck[1]-torso.y)/18.,.76,1.2)
    var root:=torso+Vector2(.0,u*8.1)
    var eye_level:float=(float(_skin.eyes[0][1])+float(_skin.eyes[1][1]))*.5
    var forward:float=smoothstep(-10.,2.,eye_level-torso.y)
    var spool:int=[15,21,17,16,22,14,19,25][part]
    var coil:float=[1.,.78,.92,.89,.86,.73,1.,.88][part]
    var bias:float=[0.,-3.,3.,-5.,-7.,6.,2.,-4.][part]
    var underhand:=part in [2,3,7]
    var move:=d if underhand else -d
    var first:=_rush(t-spool,6 if part in [2,5] else 0)
    _arc(root+Vector2(0.,u*bias),first,move,w*(.81+.132*h)*coil,pitch*1.04*lean*coil)
    if most:
        var echo:int=[34,34,26,34,17,34,36,34][part]
        var level:=9. if part==4 else -3.25
        _arc(torso+Vector2(0.,(level+14.*forward)*u),t-echo,-move,w*.76,u*.53*lean,.76-.28*forward)
    # As the upper ink splits, a much smaller winding roll arises at the other leg.
    var spot:=_val(6+next,.38)
    var light:=t-51-int(noise(salt+51)*9.)
    _ink("Billow",light,8,spot,-d*w*.52,u*.49,.91)
    var ember:=t-52-int(noise(salt+573)*16.)
    _ink("Clove",ember,4,_val(hand,.34),d*curl_width*.5,u*.38,.86)
    _arc(torso+Vector2(0.,u*4.),t-(size-37),d,w*.64,u*.41,.77)
    var under:=sqrt(w*u)
    # A broad downbeat and a short after-tap do not always meet the ankle at once.
    var offbeat:int=[0,3,1,2,0,4,2,5][part]
    var bounce:float=[1.,.83,.96,.72,.89,.77,.98,.84][part]
    var down:int=t-offbeat
    _ink("Sole",down-16,2,Vector2.ZERO,under*.71*h*bounce,u*.82*h,.91*(1.-smoothstep(21.,32.,down)))
    _ink("Skid",down-18,8,Vector2(0.,1.9*u),under*.91*bounce,u*.87*bounce,.97)
    if id%3!=1:
        _ink("Sole",t-58,2,Vector2.ZERO,w*.57,u*.56,.66)
    # Independent foot reflection. A shorter echo at the further foot.
    var near_foot:=0 if _shoe(0).y>=_shoe(1).y else 1
    for index in 2:
        if not most and index!=hand:continue
        var side:=float(index*2-1)
        var nearby:bool=near_foot==index
        var size0:float=u*(.91 if nearby else .77)
        var power0:float=.99 if nearby else .76
        if not most:size0*=.79
        var boot_age:=t-8
        # Only stagger the afterstroke. The two bright instants share one attack.
        if index!=hand and boot_age>13:boot_age+=mini(4,floori((boot_age-13)/3.))
        _ink("Instep",boot_age,9,_shoe(index),side*size0,size0,power0)
    _small_cuffs(t,u,g+id,id)
    for j in 12:
        var delay:=15+(j*7)%29
        var a:=t-delay
        if a<0 or a>=32:continue
        var side:=j%2
        var sign_x:=float(2*side-1)
        var band:=(j*2)%8+side
        var base:=_val(band,.23)
        var jump:=noise(j*251+salt+2)
        var dist:=noise(j*947+salt+47)
        var amt:float=.22+smoothstep(.0,28.,float(a))*.82
        var off:=Vector2(sign_x*(dist*23.+8.)*amt,-jump*24.*amt)
        var scale_xy:float=(.43+.65*dist)*u*(1.+.16*_small)
        _ink("Star" if j%3==0 else "Scale",a,11,base+off*u,sign_x*scale_xy,scale_xy,.94)
    # Extra pin at the wrist when the first front arc comes through.
    _ink("Star",t-21,11,_val(2+hand,.5)+Vector2(d*2,4)*u,u*1.17,u*1.24,.99)
    _ink("Star",t-29,11,_val(hand,.61)+Vector2(0.,.7)*u,u*1.72,u*1.68,.99)
    _ink("Star",t-26,11,_val(6+hand,.54)+Vector2(0.,2.)*u,u*.80,u*.87,.98)

func submit(age:int,stop:int,skin:Dictionary,actor:Sprite2D,variant:int=0)->void:
    if age<0 or stop==0 or (stop>=0 and age>=stop+TAIL):
        _unset()
        return
    var prev:=count
    count=0
    var anchor:=age if stop<0 else mini(age,stop-1)
    _elapsed=age-anchor
    _bind(skin,actor)
    var now:=accent(anchor)
    beat=now.x
    snap=now.y
    sector=step(snap) if _elapsed==0 else 9
    flash=sector==3
    var u:float=skin.unit
    var gain:=1. if beat%2==0 else .84
    _seed_now=variant
    _shine(snap,gain,beat*9+variant)
    _bounce(snap,u,gain)
    if now.y<55 and now.x>0:
        var prior:int=ACCENTS[posmod(beat-1,8)]
        _burst(beat-1,prior+snap,prior,u,variant)
    _gather(snap,u,beat+variant)
    _burst(beat,snap,now.z,u,variant)
    _sparkles(anchor,u,variant)
    for j in range(count,prev):sheets[j].hide()
