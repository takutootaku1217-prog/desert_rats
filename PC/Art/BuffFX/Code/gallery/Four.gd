extends Node2D
## Four independent preview hosts. Each reads a shared clock, never a combat state.
## Use Opal for the three marks. Only Pulse handles the purple effect.
const Host = preload("res://opal/Opal.gd")
const Status = preload("res://tide/Status.gd")
const Pulse = preload("res://pulse/Pulse.gd")
const Velvet = preload("res://gallery/Velvet.gdshader")
const Sans = preload("res://type/Kiri.otf")
const Serif = preload("res://type/Chiyo.otf")
const TITLES = ["攻撃アップ", "防御アップ", "特殊強化", "回復"]
const FACES = ["北","北東","東","南東","南","南西","西","北西"]
const COLORS = [Color("ff8c73"), Color("78d2ff"), Color("d2a1ff"), Color("9ce7c3")]
const GOLD = Color("e9c892")
const BRIGHT = Color("ffefd1")
const PAPER = Color("dfe5fa")
const MUTED = Color("a4b0cd")
const FRAME = Color("364364")
const ENTRY = -18
const CUT = 330
const TAIL = 84
const SPAN = CUT + TAIL - ENTRY
const SIZE = Vector2(506,492)
const CENTER = Vector2(540,74)
var people: Array[Node2D] = []
var pulse
var rig: Dictionary
var clock := float(ENTRY)
var tick := ENTRY
var stop := CUT
var running := true
var healing := true
var walking := false
var endless := false
var facing := 3
var captured := false
var press_id := -1

func card(i:int) -> Vector2:
    return Vector2(26 + 522 * (i % 2), 142 + 509 * (i >> 1))

func _ready() -> void:
    var pages:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://media/Yellow/Humanoid.json"))
    var soles:Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://media/Yellow/Soles.json"))
    rig = pages.cells
    for id in rig:
        rig[id]["sole"] = soles[id]
    for i in 4:
        var well := ColorRect.new()
        well.name = ["Attack","Guard","Pulse","Heal"][i]
        well.position = card(i)
        well.size = SIZE
        well.mouse_filter = Control.MOUSE_FILTER_IGNORE
        well.clip_contents = true
        var surface := ShaderMaterial.new()
        surface.shader = Velvet
        surface.set_shader_parameter("tint",COLORS[i])
        well.material = surface
        add_child(well)
        var body = Host.new()
        body.name = "Yellow"
        body.portrait = true
        body.position = Vector2([209,170,253,191][i],381)
        body.scale = Vector2.ONE * 2.80
        well.add_child(body)
        people.append(body)
        if i == 2:
            pulse = Pulse.new()
            pulse.name = "Pulse"
            body.add_child(pulse)
    var overlay := Node2D.new()
    overlay.name = "Legends"
    overlay.z_index = 100
    add_child(overlay)
    overlay.draw.connect(paint.bind(overlay))
    sample(ENTRY)

func sample(t:int) -> void:
    tick = t
    var act := int(walking)
    var sec := maxf(float(t),0.) / 60.
    var active := [Status.ATTACK,Status.GUARD,0,Status.HOT if healing else Status.HEAL]
    for i in 4:
        var who = people[i]
        who.portrait = not walking
        who.sample(t,active[i],stop,facing,act,sec)
        if i == 2:
            var frame := int(who.hero.pose_index) if walking else 0
            var key := "%d_%d_%d" % [facing,1 if walking else 3,frame]
            pulse.submit(t,stop,rig[key],who.hero.body,0)
    $Legends.queue_redraw()

func _process(dt:float) -> void:
    if captured or not running:
        return
    clock += dt * 60.
    if stop >= 0 and clock >= stop + TAIL:
        clock = ENTRY + fposmod(clock - stop - TAIL,float(SPAN))
        stop = CUT
        endless = false
    var frame := floori(clock)
    if frame != tick:
        sample(frame)

func trigger() -> void:
    stop = -1 if endless else CUT
    clock = 0.
    running = true
    sample(0)

func step_by(amount:int) -> void:
    running = false
    var end := stop + TAIL - 1 if stop >= 0 else 2147483647
    clock = float(clampi(tick+amount,ENTRY,end))
    sample(int(clock))

func action(code:int) -> void:
    match code:
        0:
            running = not running
        1:
            trigger()
            return
        2:
            walking = not walking
        3:
            facing = (facing + 1) % 8
        4:
            healing = not healing
            trigger()
            return
        5:
            endless = not endless
            if endless and stop >= 0 and tick >= stop:
                trigger()
                return
            stop = -1 if endless else (CUT if tick < CUT else tick)
        6:
            if tick >= 0 and (stop < 0 or stop > tick):
                stop = tick
                endless = false
                running = true
        7:
            facing = posmod(facing-1,8)
    sample(tick)

func zone(i:int) -> Rect2:
    return Rect2(26+172*i,1238,156,78)

func _input(e:InputEvent) -> void:
    if captured:
        return
    if e is InputEventKey and e.pressed:
        if e.keycode in [KEY_LEFT,KEY_RIGHT]:
            step_by(-1 if e.keycode==KEY_LEFT else 1)
        elif not e.echo:
            var id := [KEY_SPACE,KEY_R,KEY_W,KEY_E,KEY_C,KEY_H,KEY_F,KEY_Q].find(e.keycode)
            if id >= 0: action(id)
    elif e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT:
        var match_id := -1
        for i in 6:
            if zone(i).has_point(e.position): match_id = i
        if e.pressed:
            press_id = match_id
        else:
            if match_id == press_id and match_id >= 0: action(match_id)
            press_id = -1
            $Legends.queue_redraw()

func letter(canvas:Node2D,word:String,point:Vector2,size:int,tone:Color,face:Font=Sans,anchor:float=.5)->void:
    var width := face.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
    var baseline := (face.get_ascent(size)-face.get_descent(size))*.5
    canvas.draw_string(face,(point+Vector2(-width*anchor,baseline)).round(),word,HORIZONTAL_ALIGNMENT_LEFT,-1,size,tone)

func diamond(canvas:Node2D,p:Vector2,r:float,c:Color)->void:
    var poly:=PackedVector2Array()
    for i in 8:
        poly.append(p+Vector2.from_angle(PI*.25*i)*(r if i%2==0 else .28*r))
    canvas.draw_colored_polygon(poly,c)

func paint(c:Node2D)->void:
    c.draw_rect(Rect2(0,0,1080,1350),Color("070b19"),false,1)
    var emblem := Vector2(75,71)
    for r in [26.,34.]:
        c.draw_arc(emblem,r,0.,TAU,72,GOLD,1.4,true)
    for j in 8:
        var s := Vector2.from_angle(PI*.25*j)
        c.draw_line(emblem+s*25.,emblem+s*(43. if j%2==0 else 36.),GOLD,1.5,true)
    var dir := Vector2.from_angle(-PI*.33)
    var cross := dir.orthogonal()
    c.draw_colored_polygon([emblem+dir*28.,emblem+cross*7.,emblem-dir*28.,emblem-cross*7.],GOLD)
    c.draw_circle(emblem,3.,Color("182238"))
    letter(c,"ハコ舟",Vector2(137,70),48,GOLD,Serif,0.)
    c.draw_line(Vector2(313,46),Vector2(313,99),Color("80745f"),2)
    letter(c,"強化と回復",Vector2(353,69),54,BRIGHT,Serif,0.)
    letter(c,"黄色目",Vector2(1047,46),27,PAPER,Sans,1.)
    letter(c,"2.5D   /   8 方向",Vector2(1047,90),24,MUTED,Sans,1.)
    for i in 4:
        var pt := card(i)
        var ink:Color=COLORS[i]
        c.draw_rect(Rect2(pt,SIZE),FRAME,false,2,true)
        c.draw_line(pt,pt+Vector2(51,0),ink,3)
        c.draw_line(pt,pt+Vector2(0,23),ink,3)
        c.draw_line(pt+SIZE,pt+SIZE-Vector2(51,0),ink,3)
        c.draw_line(pt+SIZE,pt+SIZE-Vector2(0,23),ink,3)
        letter(c,"0%d"%(i+1),pt+Vector2(44,46),24,ink)
        var mid:=pt+Vector2(253,46)
        letter(c,TITLES[i],mid,39,ink,Serif)
        var gap:float=[119.,119.,100.,63.][i]
        for d in [-1.,1.]:
            c.draw_line(mid+Vector2(d*gap,0),mid+Vector2(d*(gap+37),0),ink,1.15,true)
            diamond(c,mid+Vector2(d*gap,0),5.5,ink)
        var captions:=["二重矢印","光煙の盾","脈動する闘気","癒しの結晶   /   "+("持続" if healing else "単発")]
        letter(c,captions[i],pt+Vector2(253,460),22,PAPER)
    var stamp := "発動前" if tick<0 else ("解除" if stop>=0 and tick>=stop else ("発動" if tick<120 else "持続"))
    var t := 0. if tick < 0 else tick/60.
    letter(c,stamp,Vector2(32,1191),27,GOLD,Sans,0.)
    var left:=150.
    var right:=752.
    var len_ticks := stop+TAIL if stop>=0 else Pulse.TOTAL
    var frac:=clampf(float(maxi(0,tick))/maxf(1.,len_ticks),0.,1.) if stop>=0 else float(maxi(tick,0)%Pulse.TOTAL)/Pulse.TOTAL
    var cursor:=Vector2(lerpf(left,right,frac),1191.)
    c.draw_line(Vector2(left,1191),Vector2(right,1191),FRAME,3)
    c.draw_line(Vector2(left,1191),cursor,GOLD,3)
    diamond(c,cursor,10.,BRIGHT)
    if stop>=0:
        var where:=lerpf(left,right,float(stop)/len_ticks)
        c.draw_line(Vector2(where,1182),Vector2(where,1201),MUTED,2)
    letter(c,"F %03d    /    %.2f s"%[maxi(0,tick),t],Vector2(1048,1191),26,PAPER,Sans,1.)
    var items:=["停止" if running else "再生","再発動","歩行" if walking else "待機",FACES[facing],"持続回復" if healing else "単発回復","解除なし" if endless else "自動解除"]
    for i in 6:
        var b:=zone(i)
        var lit:bool=[not running,false,walking,false,healing,endless][i]
        c.draw_rect(b,Color("30244a") if lit else Color("121b34"))
        c.draw_rect(b,Color("ac96cf") if lit else FRAME,false,1.5)
        letter(c,items[i],b.get_center(),24 if i>=4 else 26,BRIGHT if lit else PAPER)
