extends Node2D
## Visual component only. Place the existing Sprite2D in ActorMount, call
## set_buff_active(true, kind) and send false at the real end of the buff.
## This node has no control over movement, duration, stats or attacks.
signal finished
signal settled
const Score=preload("res://fx/Score.gd")
const Sheets=preload("res://fx/Sheets.gd")
const Spill=preload("res://fx/Spill.gdshader")
const Rim=preload("res://fx/Rim.gdshader")
const Bank=preload("res://fx/Bank.gdshader")
const Glint=preload("res://fx/Glint.gdshader")
const TEMPS:=[Vector3(1.,.176,.084),Vector3(.06,.59,1.),Vector3(.72,.31,1.)]
@export_enum("旧版","新B","修正版") var edition:int=2
@export_enum("攻撃強化","防御強化","特殊強化") var kind:int=0
@export_range(1.,3.,.05) var opening_seconds:=2.
@export var target:Sprite2D
@export var autoplay:=false
@export var show_rear:=true
@export var show_ground:=true
@export var show_front:=true
@export var show_marks:=true
@export_range(0.,1.,.01) var reflection:=.72
@export_range(0.,1.,.01) var floor_light:=.77
var pigment:=1.
var small_scale_ink:=1.
var manual_clock:=false
var hd_folder:=""
var protect_eyes:=true
var current_frame:=-1
var current_tick:=-1
var running:=false
var state:Dictionary={}
var _plates:Array[Sprite2D]=[]
var _bridges:Array[Sprite2D]=[]
var _sign:Array[Sprite2D]=[]
var _elapsed:=0.
var _cut:=-1
var _span:=120
var _announced:=false
var _release_energy:=1.
var _mode:=-1
var _front:=ShaderMaterial.new()
var _bank:=ShaderMaterial.new()
var _mark_ink:=ShaderMaterial.new()
var _tiny:=false
var _rim:=ShaderMaterial.new()
var _spill:=ShaderMaterial.new()
var _pressed:=-1.
static var _white:ImageTexture
const offset_from_foot:=Vector2.ZERO
const width_scale:=1.
const height_scale:=1.

func _make(path:String,tag:String)->Sprite2D:
    var a:=Sprite2D.new()
    a.name=tag
    a.centered=false
    a.region_enabled=true
    a.region_filter_clip_enabled=true
    a.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    a.visible=false
    get_node(path).add_child(a)
    return a

func _ready()->void:
    if _white==null:
        var im:=Image.create(4,4,false,Image.FORMAT_RGBA8)
        im.fill(Color.WHITE)
        _white=ImageTexture.create_from_image(im)
    $Bounce.texture=_white
    _spill.shader=Spill
    $Bounce.material=_spill
    _rim.shader=Rim
    $Rim.material=_rim
    _front.shader=Glint
    _bank.shader=Bank
    _mark_ink.shader=preload("res://fx/Mark.gdshader")
    for surface in ["Back","Front","Ground"]:
        _plates.append(_make(surface,"Cel"))
        _bridges.append(_make(surface,"Handover"))
    _plates[1].material=_front
    _bridges[1].material=_front
    _sign.append(_make("Marks","First"))
    _sign.append(_make("Marks","Second"))
    # No UV mask on the arrow artwork. It gets the field contrast adjustment only.
    for s in _sign:s.material=_mark_ink
    $Bounce.hide()
    $Rim.hide()
    set_process(false)
    if not manual_clock and autoplay:activate(kind)

func activate(which:int=-1)->void:
    if which>=0:kind=clampi(which,0,2)
    running=true
    _announced=false
    _elapsed=0.
    _span=Score.seconds_to_ticks(opening_seconds)
    _cut=-1
    sample_at(0,_span,-1)
    set_process(not manual_clock)

func is_buff_active()->bool:return running and _cut<0

func set_buff_active(active:bool,which:int=-1)->void:
    if not active:
        release()
    elif not is_buff_active() or (which>=0 and kind!=which):
        activate(which)

func release()->void:
    if not is_buff_active():return
    # An external falling edge is always an immediate cut, including at a loop seam.
    _cut=current_tick+1
    if current_tick==0:
        _cut=0
        sample_at(0,_span,0)
        running=false
        set_process(false)
        finished.emit()

func _process(dt:float)->void:
    if not running:return
    _elapsed+=dt
    var n:=floori(_elapsed*Score.FPS+.000001)
    if n==current_tick:return
    sample_at(n,_span,_cut,true)
    if int(state.phase)==3:
        running=false
        set_process(false)
        finished.emit()
        return
    if not _announced and _cut<0 and n>=(_span if edition==2 else Score.ENTRY):
        _announced=true
        settled.emit()

func sample_at(tick:int,span:int=120,cut:int=330,interrupt:bool=false)->void:
    var s:=Score.sample(edition,kind,tick,span,cut,interrupt)
    state=s
    current_tick=tick
    current_frame=s.frame
    $Back.visible=show_rear
    $Front.visible=show_front
    $Ground.visible=show_ground
    $Marks.visible=show_marks and show_front
    if int(s.phase)==3:
        for group in [_plates,_bridges,_sign]:
            for plate in group:
                plate.hide()
                plate.texture=null
        $Rim.hide()
        $Bounce.hide()
        return
    var mode:=edition*3+kind
    if _mode!=mode:
        _mode=mode
        _rim.set_shader_parameter("hue",TEMPS[kind])
        _spill.set_shader_parameter("hue",TEMPS[kind])
        _pressed=-1.0
    _release_energy=float(s.gain)
    _distance(s)
    var book=Sheets.open(s.book,hd_folder)
    var power:=pigment*_release_energy
    book.place(_plates[0],0,s.back,power*float(s.back_a))
    book.place(_plates[1],1,s.front,power*float(s.front_a))
    book.place(_plates[2],2,s.ground,power)
    if s.overlay!="":
        var layer=Sheets.open(s.overlay,hd_folder)
        layer.place(_bridges[0],0,s.under,power*float(s.overlay_a))
        layer.place(_bridges[1],1,s.over,power*float(s.overlay_a))
    else:
        for a in _bridges:
            a.hide()
            a.texture=null
    for i in 2:
        if i<s.marks.size():
            var sign_cue:Vector3i=s.marks[i]
            Sheets.open("RA",hd_folder).place(_sign[i],1,sign_cue.x,power*float(s.sign_a),sign_cue.y)
        else:
            _sign[i].hide()
            _sign[i].texture=null
    _reflection(current_frame)

func _distance(s:Dictionary)->void:
    var coverage:=0.
    var px:=absf(get_global_transform_with_canvas().get_scale().x)
    if edition!=0 and small_scale_ink>0.:
        var gain:=.23+.77*smoothstep(25.,42.,float(s.frame))
        if edition==2:
            gain=[.74+.26*float(s.protected),float(s.protected),.67][kind]
        elif kind==2:gain=0.
        coverage=(1.-smoothstep(.71,1.32,px))*small_scale_ink*gain
    var small:=px<.60
    if _tiny!=small:
        var pitch:float=Sheets.open("RA",hd_folder).pitch if small else 2.
        _mark_ink.set_shader_parameter("limit_lod",maxf(0.,log(pitch/.715)/log(2.)) if small else -1.)
        _tiny=small
    if is_equal_approx(_pressed,coverage):return
    _pressed=coverage
    var tint:Vector3=[Vector3(.68,.016,.06),Vector3(.0,.1,.68),Vector3(.35,.09,.74)][kind]
    for mat in [_bank,_front,_mark_ink]:mat.set_shader_parameter("dye",tint)
    _bank.set_shader_parameter("amount",coverage)
    _mark_ink.set_shader_parameter("amount",coverage)
    _front.set_shader_parameter("amount",coverage*.76)
    for sprite in [_plates[0],_bridges[0],_plates[2]]:sprite.material=_bank if coverage>.0001 else null
static func _crop(origin:Vector2,size:Vector2,tex:Vector2)->Vector4:
    var a:=(origin+Vector2(.5,.5))/tex
    var b:=(origin+size-Vector2(.5,.5))/tex
    return Vector4(a.x,a.y,b.x,b.y)

func _reflection(t:int)->void:
    var valid:bool=is_instance_valid(target) and $ActorMount.visible and target.visible and target.texture!=null
    var n:=float(t)
    var weight:=smoothstep(.5,8.,n)*(1.-smoothstep(190.,218.,n))*_release_energy
    var cycle:=float(t%144)/144.
    var energy:=.84+.13*cos((cycle-.12)*TAU*2.)+.04*sin(cycle*TAU*5.)
    var kick:=0.
    match kind:
        0:kick=.4*smoothstep(3.,8.,float(t%72))*(1.-smoothstep(19.,26.,float(t%72)))
        1:kick=1.14*smoothstep(3.,7.,n)*(1.-smoothstep(8.,16.,n))
        2:kick=.41*smoothstep(7.,13.,float(t%72))*(1.-smoothstep(16.,27.,float(t%72)))
    var light:Sprite2D=$Rim
    var lamp:Sprite2D=$Bounce
    lamp.visible=valid and show_ground and floor_light>0 and weight>0 and (show_front or show_rear)
    light.visible=false
    _front.set_shader_parameter("protect",false)
    if not valid:return
    if lamp.visible:
        lamp.position=(Vector2(8.,1.) if kind==1 else Vector2(0.,2.2))+offset_from_foot
        lamp.scale=Vector2(24.*width_scale,6.8*height_scale)
        var pool:=weight*pigment*floor_light*(.13+.086*energy+.066*kick)
        _spill.set_shader_parameter("weight",pool)
    var front:=_plates[1]
    var rear:=_plates[0]
    var region:=target.region_rect if target.region_enabled else Rect2(Vector2.ZERO,target.texture.get_size())
    var dim:=target.texture.get_size()
    var crop:=_crop(region.position,region.size,dim)
    var pp:=Vector2.ONE/(target.scale*dim)
    var cover:Sprite2D=front
    if not front.visible and not _bridges.is_empty() and _bridges[1].visible:cover=_bridges[1]
    if protect_eyes and cover.visible and show_front:
        var start:=(region.position-target.offset)/dim-target.position*pp
        _front.set_shader_parameter("protect",true)
        _front.set_shader_parameter("body",target.texture)
        _front.set_shader_parameter("actor_affine",Vector4(pp.x,pp.y,start.x,start.y))
        _front.set_shader_parameter("crop",crop)
        _front.set_shader_parameter("step_uv",pp*1.04)
        _front.set_shader_parameter("paper_scale",$Front.scale*cover.scale)
        _front.set_shader_parameter("paper_shift",offset_from_foot)
    var source:=front if kind==1 and show_front and front.visible else rear
    var on:bool=show_front if source==front else show_rear
    if not (on and source.visible and reflection>0 and weight>0.):return
    light.visible=true
    light.texture=target.texture
    light.region_rect=region
    light.centered=target.centered
    light.offset=target.offset
    light.transform=target.transform
    light.flip_h=target.flip_h
    light.flip_v=target.flip_v
    var ss:=source.texture.get_size()
    var scale_uv:=Vector2.ONE/(ss*source.scale*Vector2(width_scale,height_scale))
    var base:=(source.region_rect.position-source.offset)/ss-offset_from_foot*scale_uv
    _rim.set_shader_parameter("map",Vector4(scale_uv.x,scale_uv.y,base.x,base.y))
    _rim.set_shader_parameter("plate_clip",_crop(source.region_rect.position,source.region_rect.size,ss))
    _rim.set_shader_parameter("ink",source.texture)
    _rim.set_shader_parameter("crop",crop)
    _rim.set_shader_parameter("pitch",target.scale)
    _rim.set_shader_parameter("shift",target.position)
    _rim.set_shader_parameter("step_uv",pp*1.25)
    _rim.set_shader_parameter("light_phase",cycle)
    _rim.set_shader_parameter("weight",weight*(energy+kick)*reflection*pigment)
    _rim.set_shader_parameter("bias",[.58,.34,.62][kind])
