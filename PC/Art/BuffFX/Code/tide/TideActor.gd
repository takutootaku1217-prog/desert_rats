extends Node2D
## Standalone compositor. Its only external inputs are a body pose and visible effect state.
## Attack & special are instances of the unmodified Arc scene. One actual Yellow and one shadow.
const Yellow=preload("res://actors/Yellow.gd")
const Classic=preload("res://fx/Boon.tscn")
const Flip=preload("res://tide/Flip.gd")
const Status=preload("res://tide/Status.gd")
const Readout=preload("res://tide/Readout.gd")
const Overlay=preload("res://tide/Brush.gdshader")
const Glass=preload("res://tide/Sweep.gdshader")
const Holdout=preload("res://tide/Window.gdshader")
const Catch=preload("res://fx/Rim.gdshader")
const S=Status
var hd_folder:=""
var portrait:=false
var alone:=false
var former:=false
var show_hp:=false
var symbols:=true
var sweep:=true
var show_spray:=true
var show_stars:=true
var show_glow:=true
var protect:=true
var visibility_gain:=1.
var intro:int=120
var keep_eye_mask:=true

var hero=Yellow.new()
var blue=hero.aura
var violet=Classic.instantiate()
var red=Classic.instantiate()
var glass:=ShaderMaterial.new()
var eye:=Sprite2D.new()
var mask:=ShaderMaterial.new()
var light:=Sprite2D.new()
var lamp:=ShaderMaterial.new()
var meter:=Readout.new()
var ink:Dictionary={}
var status:=Status.new()
var drawing:Dictionary={}
var lamps:Array=[]
var flags:=0
var last_facing:=-1
var frame:=-1
var in_hand:=false

func _ready()->void:
    hero.name="Yellow"
    hero.hd_folder=hd_folder
    hero.edition=2
    hero.style=1
    hero.close_book=portrait
    hero.solo=alone
    add_child(hero)
    blue.name="Guard"
    for extra in [red,violet]:
        extra.name="Attack" if extra==red else "Special"
        extra.hd_folder=hd_folder
        extra.edition=2
        extra.manual_clock=true
        extra.kind=0 if extra==red else 2
        extra.autoplay=false
        add_child(extra)
        extra.target=hero.body
        extra.get_node("ActorMount").visible=not alone
    for base in [red,blue,violet]:
        lamps.append(base)
        var idx:=0
        for group in ["ShadowMount","Bounce","Ground","Back","ActorMount","Rim","Front","Marks"]:
            base.get_node(group).z_index=[0,1,2,4,6,7,(10 if base==blue else 8),15][idx]
            idx+=1
    glass.shader=Glass
    mask.shader=Holdout
    lamp.shader=Catch
    lamp.set_shader_parameter("hue",Vector3(.045,1.,.55))
    lamp.set_shader_parameter("bias",.69)
    _copy_layer(light,"JadeEdge",lamp,7)
    _copy_layer(eye,"EyeGuard",mask,17)
    _paper("TD",[-1,9,12])
    _paper("TH",[2,5,13])
    _paper("TL",[-1,5,11])
    meter.name="SampleHP"
    meter.z_index=18
    meter.position=Vector2(0,-134)
    add_child(meter)
    meter.hide()

func _copy_layer(item:Sprite2D,title:String,shader:ShaderMaterial,z:int)->void:
    item.name=title
    item.centered=false
    item.region_enabled=true
    item.region_filter_clip_enabled=true
    item.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    item.material=shader
    item.z_index=z
    item.hide()
    add_child(item)

func _paper(code:String,z:Array)->void:
    var group:=[]
    for i in 3:
        if z[i]<0:
            group.append(null)
            continue
        var shade:=ShaderMaterial.new()
        shade.shader=Overlay
        var blue_ink:=code=="TD"
        shade.set_shader_parameter("hue",0.0 if blue_ink else 1.0)
        shade.set_shader_parameter("dye",Vector3(.018,.15,.71) if blue_ink else Vector3(.01,.36,.19))
        var item:=Sprite2D.new()
        _copy_layer(item,code+["Ground","Under","Front"][i],shade,z[i])
        group.append(item)
    ink[code]=group

func _flash(code:String,tick:int,energy:float,shapes:bool=true,detail:bool=true)->void:
    if tick<0 or energy<.0001:
        for plate in ink[code]:
            if plate==null:continue
            plate.hide()
            plate.texture=null
        return
    var book=Flip.get_book(code,hd_folder)
    var density:float=1.-smoothstep(.68,1.6,absf(get_global_transform_with_canvas().get_scale().x))
    for i in 3:
        var item:Sprite2D=ink[code][i]
        if item==null:continue
        var ok:=detail if i==2 else shapes
        book.expose(item,i,tick if ok else -1,energy*visibility_gain)
        if not item.visible:continue
        var shader:ShaderMaterial=item.material
        shader.set_shader_parameter("pen_scale",item.scale)
        shader.set_shader_parameter("heat",float(tick)*(.1309 if code=="TL" else .398))
        shader.set_shader_parameter("guard",protect and not alone and (i==2 or code=="TD"))
        shader.set_shader_parameter("amount",density*(.59 if code=="TD" else .83))

func _replica(target:Sprite2D)->void:
    var source:Sprite2D=hero.body
    target.texture=source.texture
    target.region_rect=source.region_rect
    target.centered=source.centered
    target.offset=source.offset
    target.transform=source.transform
    target.flip_h=source.flip_h
    target.flip_v=source.flip_v
    target.show()

func _face(direction:int)->void:
    if alone or not protect or former or not keep_eye_mask or (flags&(S.GUARD|S.HEAL|S.HOT))==0:
        eye.hide()
        return
    _replica(eye)
    mask.set_shader_parameter("pitch",eye.scale)
    if last_facing==direction:return
    last_facing=direction
    mask.set_shader_parameter("visible_face",direction>=2 and direction<=6)
    var centre:Vector2=[Vector2.ZERO,Vector2.ZERO,Vector2(24.9,47),Vector2(16,42),Vector2(-1,39),Vector2(-17.8,42),Vector2(-26,48),Vector2.ZERO][direction]
    var radii:Vector2=[Vector2.ONE,Vector2.ONE,Vector2(8,13),Vector2(17,12.5),Vector2(21,11.7),Vector2(17,12.5),Vector2(8,13),Vector2.ONE][direction]
    var angle:float=[0.,0.,.03,.41,.0,-.41,-.03,.0][direction]
    mask.set_shader_parameter("centre",centre)
    mask.set_shader_parameter("radius",radii)
    mask.set_shader_parameter("slope",Vector2.from_angle(angle))

func _green_glint(event:Dictionary)->void:
    light.hide()
    if alone or not show_glow:return
    var source:Sprite2D
    var q:=float(event.burst)
    var gain:=float(event.strength)*smoothstep(1.,13.,q)*(1.-smoothstep(49.,76.,q))
    var when:=q*.014
    if gain>.01 and ink.TH[2].visible:
        source=ink.TH[2]
        gain*=.86+.4*smoothstep(18.,23.,q)*(1.-smoothstep(25.,31.,q))
    elif event.hold>.01 and ink.TL[1].visible:
        source=ink.TL[1]
        gain=float(event.hold)*.44
        when=float(event.aura)/96.
    else:return
    _replica(light)
    var ss:=source.texture.get_size()
    var dim:=light.texture.get_size()
    var scale_uv:=Vector2.ONE/(ss*source.scale)
    var base:=(source.region_rect.position-source.offset)/ss
    lamp.set_shader_parameter("map",Vector4(scale_uv.x,scale_uv.y,base.x,base.y))
    lamp.set_shader_parameter("plate_clip",blue._crop(source.region_rect.position,source.region_rect.size,ss))
    lamp.set_shader_parameter("ink",source.texture)
    lamp.set_shader_parameter("crop",blue._crop(light.region_rect.position,light.region_rect.size,dim))
    lamp.set_shader_parameter("pitch",light.scale)
    lamp.set_shader_parameter("shift",light.position)
    lamp.set_shader_parameter("step_uv",Vector2.ONE/(light.scale*dim)*1.72)
    lamp.set_shader_parameter("light_phase",when)
    lamp.set_shader_parameter("weight",gain)

func _original(base:Node2D,q:Vector2i,d:int,pose:int,at:float)->void:
    var shine:=Status.level(q)
    if base==blue:
        var span:=intro if former else 60
        hero.close_book=portrait
        hero.solo=alone
        hero.present(maxi(q.x,0),d,span,q.y if q.x>=0 else 0,pose,at,true)
    else:
        if shine<=0.:
            if base.visible:base.sample_at(1,intro,0,true)
            base.hide()
            return
        base.get_node("ActorMount").visible=not alone
        base.show()
        base.sample_at(q.x,intro,q.y,true)

func _armor(event:Dictionary)->void:
    var q:Vector2i=event.FX[Status.GUARD]
    var age:=Status.frozen(q)
    var amp:=Status.level(q)
    var main:Sprite2D=blue._plates[1]
    in_hand=not former and age>=0 and age<60 and amp>.0
    if in_hand:
        main.material=glass
        glass.set_shader_parameter("page_scale",main.scale)
        glass.set_shader_parameter("tick",float(age))
        glass.set_shader_parameter("finish",amp)
        glass.set_shader_parameter("sweep",1. if sweep else 0.)
        glass.set_shader_parameter("in_front",true)
        _flash("TD",age,amp,show_spray,show_stars)
    else:
        main.material=blue._front
        _flash("TD",-1,0.)
    # Reserve the lowest lane for an existing small shield if a red mark is also flying.
    # Adjust the blue overlay alone. Never move an arrow or its rear heat plate.
    var attack:Vector2i=event.FX[Status.ATTACK]
    var small:=not former and Status.level(attack)>.0001
    # When a separate attack starts or ends under an active guard, ease to its new lane.
    # On a common stop freeze that lane for the rest of the 12-tick release.
    var lane:=smoothstep(0.,5.,float(Status.frozen(attack)))
    if attack.y>=0 and (q.y<0 or q.x-q.y<attack.x-attack.y):
        lane*=Status.level(attack)
    var seat:=Vector2(0,12.5*lane) if small else Vector2.ZERO
    blue.get_node("Front").position=seat if small and not in_hand else Vector2.ZERO
    var seam:Sprite2D=blue._bridges[1]
    seam.position=seat if in_hand else Vector2.ZERO
    if not in_hand and small:blue._front.set_shader_parameter("paper_shift",seat)

func present(event:Dictionary,direction:int=3,pose:int=0,seconds:float=0.)->void:
    drawing=event
    flags=event.flags
    direction=posmod(direction,8)
    _original(blue,event.FX[Status.GUARD],direction,pose,seconds)
    _original(red,event.FX[Status.ATTACK],direction,pose,seconds)
    _original(violet,event.FX[Status.SPECIAL],direction,pose,seconds)
    _armor(event)
    _flash("TH",event.burst,event.strength)
    _flash("TL",event.aura,event.hold)
    _green_glint(event)
    _face(direction)
    meter.visible=show_hp and not alone
    if meter.visible:meter.refresh(flags,absf(get_global_transform_with_canvas().get_scale().x),symbols)

func sample(tick:int,bits:int,cut:int=-1,d:int=3,pose:int=0,at:float=-1.,offset:int=0)->void:
    frame=tick
    present(Status.together(tick,bits,cut,offset),d,pose,at if at>=0 else float(maxi(tick,0))/60.)

func live(tick:int,d:int,pose:int,at:float)->void:
    frame=tick
    present(status.snapshot(tick),d,pose,at)
