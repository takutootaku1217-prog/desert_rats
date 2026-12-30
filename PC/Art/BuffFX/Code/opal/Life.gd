extends Node2D
## Deterministic short-lived particles, screen-up emission on both sides of
## the sprite. Reconstruct by absolute age so backwards scrubbing is exact.
const Program=preload("res://opal/Sparks.gdshader")
const Clock=preload("res://opal/Clock.gd")
const MAX_SPRITES=160
const BEAMS=0
const FLOWERS=1
const DUST=2
const GROUND=3
const PERIOD=[4,5,2,5]
const ANCHOR=[-.78,.72,-.38,.31,-.96,.94,.03,-.53,.57,-.24,.23,.84,-.69,.47,-.89,.08]
var emitter:=0
var matt:=ShaderMaterial.new()
var meshes:Array[MultiMesh]=[]
var count:=[0,0]
var latest_birth:=-1
var source_age:=-1
var born:=0
var fx_width:=30.
var fx_height:=79.
var value:=1.
var density:=1.
var near_gain:=1.
var far_gain:=1.
var quality:=0.
var low:=0.
var seed:=0
var compact:=false
var blade_count:=0
var star_count:=0
var dot_count:=0
var has_light:=0.
var witness:=false
var old_zoom:=-1.

func _ready()->void:
    matt.shader=Program
    for j in 2:
        var mesh:=QuadMesh.new()
        mesh.size=Vector2(2,2)
        var m:=MultiMesh.new()
        m.transform_format=MultiMesh.TRANSFORM_2D
        m.use_colors=true
        m.use_custom_data=true
        m.mesh=mesh
        m.instance_count=MAX_SPRITES
        m.visible_instance_count=0
        var node:=MultiMeshInstance2D.new()
        node.multimesh=m
        node.material=matt
        node.name="Before" if j else "Beyond"
        node.z_index=11 if j else 5
        add_child(node)
        meshes.append(m)

func _spark(f:int,v:Vector2,r:Vector2,angle:float,amp:float,style:float,warm:float,seed0:float)->void:
    var k:int=count[f]
    if amp<=.007 or k>=MAX_SPRITES:return
    var mt:=Transform2D(angle,r,0.,v)
    meshes[f].set_instance_transform_2d(k,mt)
    meshes[f].set_instance_color(k,Color(1.,1.,1.,minf(1.,amp)))
    meshes[f].set_instance_custom_data(k,Color(style,warm,seed0,1.))
    count[f]+=1

static func hash01(i:int)->float:
    var t:=(i^(i>>15))*0x45d9f3b
    t=((t^(t>>16))*0x45d9f3b)&0x7fffffff
    return float((t^(t>>16))&0xffffff)/16777216.

func _shoot(kind:int,n:int,t:int,end:int,ongoing:bool,burst:float)->void:
    var code:int=1739+n*701+kind*991+seed*23023
    var r0:=hash01(code)
    var r1:=hash01(code+7)
    var r2:=hash01(code+23)
    var r3:=hash01(code+91)
    var step:int=PERIOD[kind]
    var start:=n*step+floori(r2*step*.76)+1
    var lifetime:=roundi([39.,49.,29.,19.][kind]+r1*float([18,23,24,16][kind]))
    if start>t or t>=start+lifetime:return
    var single:=not ongoing
    if end>=0:
        if start>=end:return
        # The final sparks of a one-shot close on its own light clock. For a
        # continuous stream we leave every living particle's lifetime intact.
        if single:lifetime=mini(lifetime,end-start)
        if lifetime<9 or t>=start+lifetime:return
    var boost:=n<4
    if not boost and (kind!=GROUND and hash01(code+61)>density):return
    var dt:=float(t-start)
    var a:=dt/lifetime
    var front:=int((n+kind+int(r0*3.))%3!=0)
    var peak:=smoothstep(0.,.19,a)*(1.-smoothstep(.39,1.,a))
    var w:=fx_width
    var h:=fx_height
    var hop:=1.-pow(1.-a,1.34)
    var base:float=ANCHOR[posmod(n*5+kind*3+seed,ANCHOR.size())]
    if kind==FLOWERS or kind==BEAMS:base=absf(base)*(1. if (n+kind+seed)%2==0 else -1.)
    var x:float=(base+.098*(r3-.5))*w
    var y:=low+2.81*(r3-.5)+.9

    var strength:=value*burst*(.89+.11*sin(.123*t+r1*TAU))
    if front==0:strength*=far_gain
    else:strength*=near_gain
    var seen:int=count[0]+count[1]
    var rise:=h*(.62+r0*.52)
    if kind==BEAMS:
        var column:float=[-.91,1.03,.33,-.51,.83,-1.11,.071,.64,-.78,.95,-.26,.44][posmod(n+seed,12)]
        x=column*w+(r2-.5)*3.7
        var beam:=sin(PI*pow(a,.83))
        # A pressure line grows from the contact patch. Its foot then lets go.
        var tip:=rise*minf(1.05,1.24*pow(hop,.91))
        var foot:=tip*smoothstep(.14,1.02,a)*.968
        var len:=(tip-foot)*.5
        var fine:=(1.38+1.38*r1)+quality*.65
        x+=2.1*sin(a*3.1+r0*5.)*a
        var alpha:=strength*pow(maxf(.0,beam),.64)*(.78+.41*r0)
        if absf(x)<w*.6:alpha*=.47
        _spark(front,Vector2(x,y-.5*(foot+tip)),Vector2(fine,maxf(.05,len)),(r3-.5)*.08,alpha,.32,r1*.82,r2)
        if seen!=count[0]+count[1]:blade_count+=1
        if alpha>.17 and n%3!=2:
            _spark(front,Vector2(x,y-tip*.97),Vector2(1.55,2.57)*(.83+r3*.42+quality*.4),.032,alpha*.99,.61,r1,r2)
    elif kind==FLOWERS:
        # Some catch early high on the shoulders, others stay just above the boots.
        var row:=float([1.18,.84,.48,1.23,.78,.72,1.19,.65,.93,1.32,.63,.49][posmod(n+seed,12)])
        var path_x:float=[-1.,.87,-.83,.52,-1.12,.81,-.73,1.02,-.91,.34,-.49,1.08][posmod(n+seed,12)]
        x=path_x*(w+(2.8+6.23*r2)*hop)
        if absf(path_x)<.58:front=0 if row>.85 else 1
        x+=4.18*sin(a*2.98+6.*r2)-2.62*a
        var yy:=y-h*row*(hop*.89+.11*smoothstep(0.,.4,a))
        var flash:=smoothstep(.0,.14,a)*(1.-smoothstep(.46,.97,a))
        var blink:=.66+.34*cos(.25*dt+r1*TAU)
        var crown:=.41+.57*pow(blink,2.2)+.47*exp(-pow((a-.35-r2*.21)*13.,2.))
        var mag:=maxf(.32,crown)*flash
        var r:=float([7.11,4.74,3.28,6.17,4.05,8.7,5.8,3.17][posmod(n+seed,8)])*(.95+.19*r1)
        var radius:=r*(.41+.63*mag)+quality*.73
        var level:=strength*flash*(.76+.54*mag)
        if compact and front==1:level*=.83
        if not compact and r>4.12 and flash>.06:
            _spark(front,Vector2(x,yy+.46*radius),Vector2(.34+quality*.58,radius*2.57),.012,level*.77,.32,.68,r3)
        _spark(front,Vector2(x,yy),Vector2(radius,radius*(1.08+.37*r1)),(r2-.5)*.091,level,.05,.63+.35*r3,r1)
        if seen!=count[0]+count[1]:star_count+=1
    elif kind==DUST:
        var yy:=y-rise*(.5*a+.5*hop)
        x+=sin(r1*6.+a*3.34)*(1.59+2.41*r2)
        var sc:=(1.44+2.91*r1+quality*.79)*(.64+.36*peak)
        var alpha:=strength*peak*(.73+.26*sin(.39*dt+r2*8.))
        if absf(x)<w*.51:alpha*=.61
        _spark(front,Vector2(x,yy),Vector2(sc,sc*(1.+1.4*r0)),.18*(r3-.5),alpha,.58,r0,r3)
        if seen!=count[0]+count[1]:dot_count+=1
    else:
        var gate:=peak*strength*1.15
        var point:=Vector2(x,y-1.3*a)
        _spark(0,point,Vector2(w*(.48+.51*r2),2.37+1.77*r1),.036*(r0-.5),gate*.69,.88,.41,r2)
        _spark(1,point,Vector2(4.1+2.6*r3,1.11+quality*.29),0.,gate*.81,.61,.69,r1)
        _spark(1,point,Vector2(1.68,2.94),0.,gate*.7,.06,.46,r3)
    if seen<count[0]+count[1]:
        latest_birth=maxi(latest_birth,start)
        if dt<1.1:born+=1
    has_light=maxf(has_light,peak*strength)

func expose(event:Dictionary,body,scale_px:float,gain:float,crowded:bool,noise_seed:int)->void:
    count[0]=0
    count[1]=0
    born=0
    latest_birth=-1
    source_age=-1
    blade_count=0
    star_count=0
    dot_count=0
    has_light=0.
    seed=noise_seed
    compact=crowded
    quality=1.-smoothstep(.56,1.66,scale_px)
    if absf(old_zoom-quality)>.002:
        matt.set_shader_parameter("far_scale",quality)
        old_zoom=quality
    fx_height=clampf(-body.ymin,54.,109.)
    fx_width=clampf(body.widest*.897,20.,50.)
    low=minf(3.6,body.ymax*.16)
    value=gain*(.9 if compact else 1.)
    density=.47 if compact else .94
    near_gain=.85 if compact else 1.
    far_gain=.93
    for emission in event.streams:
        var life:int=emission.x
        var limit:int=emission.y
        var hot:bool=emission.z==1
        if limit>=0 and (life>=limit+Clock.LINGER or (life>=limit and not hot)):continue
        source_age=life
        var pulse:=1.11-.22*smoothstep(34.,103.,float(life))+.078*cos((life+35.)*.0604)
        if not hot and limit>=0:pulse*=1.-smoothstep(maxf(0.,limit-31.),float(limit),float(life))
        for j in 4:
            var step:int=PERIOD[j]
            var start:=maxi(0,floori((life-Clock.LINGER)/float(step)))
            var stop:=floori(life/float(step))
            for n in range(start,stop+1):
                _shoot(j,n,life,limit,hot,pulse)
    for i in 2:meshes[i].visible_instance_count=count[i]
    visible=count[0]+count[1]>0
