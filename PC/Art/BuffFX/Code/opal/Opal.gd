extends "res://tide/TideActor.gd"
## Independent inspection compositor. Inherits the latest released glass plate,
## reflection pass, actor, contact shadow, and unchanged red & violet timings.
const Clock=preload("res://opal/Clock.gd")
const Crew=preload("res://opal/Crew.gd")
const Outline=preload("res://opal/Footprint.gd")
const Space=preload("res://opal/Space.gd")
const Atlas=preload("res://opal/Book.gd")
const Silk=preload("res://opal/Current.gdshader")
const Fan=preload("res://opal/Rays.gdshader")
const Crystal=preload("res://opal/Jade.gdshader")
const Halo=preload("res://opal/Lamp.gdshader")
const Life=preload("res://opal/Life.gd")
var session=Clock.new()
var room=Space.new()
var skin
var unit:=0
var noise_seed:=0
var limits:=Space.NONE
var walls:Dictionary={}
var reserve:=false
var motion_tools:=false
var pixel_zoom:=1.
var hertz:=60.
var jewel_length:=Clock.JEWEL
var single_length:=Clock.SINGLE
var current:=true
var tide_light:=true
var crystals:=true
var particles:=true
var highlight:=true
var local_rays:=true
var trace_marks:=false
var loaded_markers:=[]
var air:=0.
var packed_group:=false
var crowd_light:=false
var spill:Sprite2D
var pearl:Sprite2D
var fan:Sprite2D
var petals:Array[Sprite2D]=[]
var mantle:Sprite2D
var jewels:Array[Sprite2D]=[]
var seals:Array[Sprite2D]=[]
var stream=Life.new()
var wash:Sprite2D
var veil:Sprite2D
var response:=0.
var subpixel:=0.
var previous_unit:=-1
var long_shield:=Vector3.ZERO
var gem_pos:=Vector2.ZERO
var at_guard:=-1
var at_heal:=-1
var armed:=false
var dense:=false
var sign_left:=false
var pair:=false
var _seed_origin:=0

func _make(tag:String,z:int,program:Shader=null)->Sprite2D:
    var icon:=Sprite2D.new()
    icon.name=tag
    icon.centered=false
    icon.region_enabled=true
    icon.region_filter_clip_enabled=true
    icon.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
    if program!=null:
        var mat:=ShaderMaterial.new()
        mat.shader=program
        icon.material=mat
    icon.z_index=z
    icon.hide()
    add_child(icon)
    return icon

func _screen(tag:String,z:int,program:Shader,dim:Vector2)->Sprite2D:
    var sheet:=_make(tag,z,program)
    sheet.region_enabled=false
    sheet.centered=true
    sheet.texture=blue.get_node("Bounce").texture
    sheet.scale=dim/sheet.texture.get_size()
    return sheet

func _ready()->void:
    super._ready()
    for k in 3:
        var item:=_make(["FarFold","NearFold","CutLight"][k],[4,9,12][k],Silk if k!=2 else null)
        if k!=2:item.material.set_shader_parameter("flow",Atlas.flow())
        petals.append(item)
    for i in 2:
        var layer:=_make(["MintLip","PaleGold"][i],14,Crystal)
        layer.material.set_shader_parameter("layer",float(i))
        jewels.append(layer)
        var little:=_make(["WestSeal","EastSeal"][i],12,preload("res://fx/Glint.gdshader"))
        little.material.set_shader_parameter("dye",Vector3(.0,.1,.68))
        seals.append(little)
    mantle=_make("BlueMist",8)
    fan=_screen("Diagonal",3,Fan,Vector2(262,190))
    spill=_screen("CornerGlow",9,Halo,Vector2(91.,91.))
    spill.material.set_shader_parameter("cold",1.)
    pearl=_screen("JewelLight",13,Halo,Vector2(84.,84.))
    wash=_screen("SoftFootLight",1,Halo,Vector2(141.,23.))
    veil=_screen("JadeVeil",3,preload("res://opal/Veil.gdshader"),Vector2(140.,100.))
    stream.name="AscendingLight"
    add_child(stream)
    meter.position.y=-129.
    preflight()

func preflight()->void:
    skin=Outline.get_skin(unit,portrait,motion_tools)
    pixel_zoom=maxf(.12,absf(get_global_transform_with_canvas().get_scale().x))
    subpixel=1.-smoothstep(.61,1.48,pixel_zoom)
    # Keep the test readout above a full rising cross, including its fading lip.
    # The bar never floats up and down with pulses or direction changes.
    meter.position.y=minf(-129.,minf(skin.ymin*.87-49.,skin.ymin-24.))
    if previous_unit!=unit:
        hero._page=-1
        hero.shade.scale=Vector2.ONE*Yellow.SHADOW_SCALE
        hero.touch.scale=Vector2(1.,.5625)
        previous_unit=unit

func _load_actor(q:Vector2i,d:int,pose:int,seconds:float)->void:
    hero.close_book=portrait
    hero.solo=alone
    if unit==0:
        hero.present(maxi(q.x,0),d,Clock.SHIELD,q.y if q.x>=0 else 0,pose,seconds,true)
    else:
        blue.get_node("ActorMount").visible=not alone
        blue.get_node("ShadowMount").visible=not alone
        if not alone:Crew.insert(hero,unit,d,pose,seconds)
        blue.sample_at(maxi(q.x,0),Clock.SHIELD,q.y if q.x>=0 else 0,true)

func _witness(id:String,side:int,tick:int,origin:Vector2,scale_xy:Vector2,glyph:String,visible_ink:float)->void:
    if not trace_marks or visible_ink<=0.00001:return
    loaded_markers.append([id,side,tick,origin,scale_xy,glyph,visible_ink])

func _arrows(event:Dictionary)->void:
    if not red.visible or not red.show_marks:return
    for j in red.state.marks.size():
        var sign:Sprite2D=red._sign[j]
        if not sign.visible:continue
        var data:Vector3i=red.state.marks[j]
        var key:="flare" if data.x<49 else "low" if data.x<97 else "high"
        # New marks take a camera-side lane at birth. The old vertical path
        # and the small 1/2-mark handoff are played at their original rate.
        var side:=-1 if sign_left else 1
        var shift:Vector3=room.follow(key,data.x,side,pair)
        var coeff:=Vector2(side,1)*shift.z
        # Replace the transform as a whole. Godot may decompose legacy negative
        # X scale as a half-turn plus negative Y scale. Merely setting scale
        # on a mirrored plate would make the next chevron point down.
        var step:=absf(sign.transform.y.y)
        sign.transform=Transform2D(Vector2(coeff.x*step,0.),Vector2(0.,coeff.y*step),Vector2(shift.x,shift.y))
        _witness("OR",2,data.x,sign.position,coeff,"red",sign.modulate.a)

func _corner(t:int,amp:float,seat:Vector2,k:float)->void:
    # Preserve the older central blow and micro-spray as accents under the diagonal.
    var original:=tide_light and t>=0 and t<60 and amp>0.
    _flash("TD",t if original else -1,amp if original else 0.,show_spray,show_stars)
    if original:
        for i in [1,2]:
            var current_item:Sprite2D=ink.TD[i]
            if not current_item.visible:continue
            current_item.scale*=k*.93
            current_item.position=seat-Vector2(11.2,-14.18)*(.93*k)
            current_item.modulate.a*=.44 if i==1 else (.57 if t<15 else .84)
            current_item.material.set_shader_parameter("guard",false)
    var visible_now:=t>=0 and t<120 and amp>.0001
    var fresh:=amp*(.78 if dense else 1.)*(.83 if packed_group else 1.)
    for i in 3:
        var plate:Sprite2D=petals[i]
        if not visible_now or (not show_spray and i!=2) or (not show_stars and i==2):
            plate.hide()
            continue
        var opacity:=fresh*(1. if i!=2 else .97)
        if not Atlas.read("OC",hd_folder).expose(plate,i,t,opacity):continue
        var pitch:Vector2=plate.scale
        var pivot:=Vector2(48.,-44.) if i==0 else Vector2(0.,-44.)
        plate.position=seat-pivot*k
        plate.scale*=k
        if i==2:continue
        var shade:ShaderMaterial=plate.material
        shade.set_shader_parameter("pitch",pitch)
        shade.set_shader_parameter("plane",float(i))
        shade.set_shader_parameter("crop",blue._crop(plate.region_rect.position,plate.region_rect.size,plate.texture.get_size()))
        shade.set_shader_parameter("age",float(t))
        shade.set_shader_parameter("strength",(.93 if i==0 else 1.12)*(.96+.15*sin(.18*t-.7*i)))
        shade.set_shader_parameter("curl",1. if current else .0)
        shade.set_shader_parameter("tiny",subpixel)
    fan.visible=visible_now and local_rays and t>=3 and t<=53
    if fan.visible:
        fan.position=seat
        fan.scale=Vector2(262.,190.)*k/fan.texture.get_size()
        fan.material.set_shader_parameter("tick",float(t))
        fan.material.set_shader_parameter("force",fresh*.94)
        fan.material.set_shader_parameter("zoom",maxf(.54,pixel_zoom))
    spill.visible=visible_now and show_glow and t>=3 and t<111
    if spill.visible:
        spill.position=seat+Vector2(21,-17.8)*k
        var light_level:=.87*exp(-pow((t-10.)/7.,2.))+.44*exp(-pow((t-26.)/11.,2.))+.25*exp(-pow((t-63.)/14.,2.))
        spill.modulate.a=light_level*fresh
        spill.scale=Vector2(91.,91.)*k/spill.texture.get_size()
        spill.material.set_shader_parameter("age",float(t))

func _small(t:int,amp:float)->void:
    mantle.hide()
    for s in seals:s.hide()
    if t<42 or t>=186 or amp<=.00001:return
    var sheet=Atlas.read("OS",hd_folder)
    sheet.expose(mantle,0,t,amp)
    for j in 2:
        var seal:Sprite2D=seals[j]
        if not sheet.expose(seal,j+1,t,amp):continue
        var cycle:=(0 if t<100 else 2) if j==0 else (3 if t<60 or t>=153 else 1)
        var move:Vector3=room.follow("seal"+str(cycle),t,1,pair)
        var xy:=Vector2(move.x,move.y)
        var coeff:=Vector2(float(j*2-1),1.)*move.z
        var step:=seal.transform.y.y
        seal.transform=Transform2D(Vector2(coeff.x*step,0.),Vector2(0.,coeff.y*step),xy)
        seal.material.set_shader_parameter("protect",false)
        seal.material.set_shader_parameter("amount",subpixel*.65)
        _witness("OB",j+1,t,xy,coeff,"seal",amp)

func _shield(event:Dictionary)->void:
    var q:Vector2i=event.FX[S.GUARD]
    var t:=S.frozen(q)
    var amp:=S.level(q)
    at_guard=t
    var main:Sprite2D=blue._plates[1]
    var bridge:Sprite2D=blue._bridges[1]
    in_hand=t>=0 and t<Clock.SHIELD and amp>.0
    bridge.hide()
    if in_hand:
        long_shield=room.follow("glass",t,1,pair)
        var k:=long_shield.z
        var seat:=Vector2(long_shield.x,long_shield.y)
        var p:=seat-Space.HINGE*k
        if main.visible:
            main.material=glass
            # Preserve Sweep's local paper pitch, gloss clock and original colour inputs.
            glass.set_shader_parameter("page_scale",main.scale)
            glass.set_shader_parameter("tick",float(t))
            glass.set_shader_parameter("finish",amp)
            glass.set_shader_parameter("sweep",1. if sweep else 0.)
            glass.set_shader_parameter("in_front",true)
            main.position=p
            main.scale*=k
            _witness("OD",2,blue.state.front,p,Vector2.ONE*k,"guard",main.modulate.a)
        _corner(t,amp,seat,k)
        _small(int(blue.state.over),amp*float(blue.state.overlay_a))
    else:
        _corner(-1,.0,Vector2.ZERO,1.)
        _small(blue.state.front if t>=Clock.SHIELD else -1,amp)
        main.hide()
        main.material=blue._front

func _mint(event:Dictionary)->void:
    var t:int=event.burst
    at_heal=t
    var opacity:float=event.strength
    var visible_now:=t>=0 and opacity>.00001 and crystals
    pearl.hide()
    for l in jewels:l.hide()
    if not visible_now:return
    var p:float=event.progress
    var q:Vector3=room.place("crystal",1,p,pair)
    gem_pos=Vector2(q.x,q.y)
    # Apply the same pivot transformation to the nacre, glass and measurement footprint.
    var k:=q.z
    var shift:=gem_pos-Space.OPAL*k
    var film=Atlas.read("OJ",hd_folder)
    for i in 2:
        var part:Sprite2D=jewels[i]
        if not film.expose(part,i+1,1+t%48,opacity):continue
        part.position=shift
        part.material.set_shader_parameter("t",float(t))
        part.material.set_shader_parameter("pitch",part.scale)
        part.material.set_shader_parameter("layer",float(i))
        part.material.set_shader_parameter("small",subpixel)
        part.material.set_shader_parameter("finish",p)
        part.scale*=k
    if show_glow:
        pearl.visible=true
        pearl.position=gem_pos
        pearl.scale=Vector2(84.,84.)*k/pearl.texture.get_size()
        pearl.material.set_shader_parameter("age",float(t))
        pearl.modulate.a=opacity*(.73+.21*exp(-pow((t-6.)/8.,2.)))
    _witness("OG",2,0,shift,Vector2.ONE*k,"green",opacity)

func _healing(event:Dictionary)->void:
    _mint(event)
    var amount:=1. if particles else 0.
    stream.expose(event,skin,pixel_zoom,amount,dense or packed_group,noise_seed)
    light.hide()
    wash.hide()
    veil.hide()
    if not show_glow or not particles:return
    var a:float=stream.has_light
    if a<.002:return
    var v:=a*(.71 if packed_group else .96)
    var t:float=stream.source_age
    wash.visible=true
    veil.visible=true
    veil.position=Vector2(0,-skin.height*.425)
    veil.scale=Vector2(skin.widest*4.,skin.height)/veil.texture.get_size()
    veil.material.set_shader_parameter("afterglow",v*.77)
    veil.material.set_shader_parameter("age",t)
    wash.position=Vector2(0,1)
    wash.modulate.a=.67*v
    wash.material.set_shader_parameter("age",t)
    if alone:return
    _replica(light)
    var dim:=light.texture.get_size()
    lamp.set_shader_parameter("ink",wash.texture)
    lamp.set_shader_parameter("map",Vector4(0,0,.5,.5))
    lamp.set_shader_parameter("plate_clip",Vector4(.01,.01,.99,.99))
    lamp.set_shader_parameter("crop",blue._crop(light.region_rect.position,light.region_rect.size,dim))
    lamp.set_shader_parameter("pitch",light.scale)
    lamp.set_shader_parameter("shift",light.position)
    lamp.set_shader_parameter("step_uv",Vector2.ONE/(light.scale*dim)*1.55)
    lamp.set_shader_parameter("light_phase",t*.0061+noise_seed*.236)
    lamp.set_shader_parameter("weight",v*(.49+.14*sin(t*.125)))

func present(event:Dictionary,direction:int=3,pose:int=0,seconds:float=0.)->void:
    drawing=event
    flags=event.flags
    loaded_markers.clear()
    direction=posmod(direction,8)
    if pose==2:motion_tools=true
    preflight()
    var attack:Vector2i=event.FX[S.ATTACK]
    var guard:Vector2i=event.FX[S.GUARD]
    var healtime:=int(event.burst)
    var g:=S.level(guard)>.00001
    var r:=S.level(attack)>.00001
    var g_light:bool=healtime>=0 or not event.streams.is_empty()
    var others:=int(g)+int(r)+int(g_light)+int(S.level(event.FX[S.SPECIAL])>.0)
    packed_group=others>=3
    pair=reserve or (g and g_light)
    sign_left=reserve or (r and (g or g_light))
    room.reset(skin,pixel_zoom,limits,reserve,walls)
    dense=room.crowded or crowd_light
    _load_actor(guard,direction,pose,seconds)
    _original(red,attack,direction,pose,seconds)
    _original(violet,event.FX[S.SPECIAL],direction,pose,seconds)
    _arrows(event)
    _shield(event)
    _healing(event)
    if unit==0:_face(direction)
    else:eye.hide()
    meter.visible=show_hp and not alone
    if meter.visible:meter.refresh(flags,pixel_zoom,symbols)

func sample(tick:int,bits:int,cut:int=-1,d:int=3,pose:int=0,at:float=-1.,offset:int=0)->void:
    frame=tick
    present(Clock.together(tick,bits,cut,offset,jewel_length,single_length),d,pose,at if at>=0. else maxi(tick,0)/60.)

func live(tick:int,d:int,pose:int,at:float)->void:
    frame=tick
    present(session.snapshot(tick),d,pose,at)
