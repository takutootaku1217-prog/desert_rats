extends Node
## Sprite inspection, not a combat simulation. The actual valley is frozen underneath.
const FIELD := preload("res://scenes/valley/expedition.tscn")
const HERO := preload("res://nezu_all/d_frames.tres")
const DIRECTIONS := ["S","SE","E","NE","N","NW","W","SW"]
const JAPANESE := ["正面","右斜め前","右向き","右斜め後ろ","後ろ","左斜め後ろ","左向き","左斜め前"]
const ACTIONS := ["idle","walk","sense","special","startle","attack","hurt"]
const LABELS := ["待機","歩行","しぐさ","固有動作","驚き","攻撃","被弾"]
const KEYS := [KEY_I,KEY_W,KEY_S,KEY_D,KEY_A,KEY_J,KEY_K]
const TIMING := [18,32,32,40,24,28,20]
const LENGTH := 194
const ANCHORS := [Vector2(223,420),Vector2(453,488),Vector2(375,370),
		Vector2(177,585),Vector2(375,545),Vector2(290,363)]
const DARK := Color("102e2c")
const PANEL := Color("1b403a")
const LINE := Color("477367")
const PAPER := Color("fff0ce")
const INK := Color("193831")
const MID := Color("53624d")
const GOLD := Color("ffce71")
const PALE := Color("9ec5b4")
const MOSS := Color("53774a")
const INSET := Color("e8d5ad")
const WALK_GROUND := Vector2(16,9.033)
const EARTH := [Color("754325"),Color("a3602e"),Color("c27e35")]
var field
var panel := Node2D.new()
var regular := SystemFont.new()
var bold := SystemFont.new()
var units:Array[AnimatedSprite2D] = []
var info:Array[Dictionary] = []
var buttons := {}
var direction := 1
var action := 0
var elapsed := 0.0
var cursor := 0.0
var running := true
var auto := true
var slot := -1
var locked := -1
var film := false
var proofs := false
var counter := 0
var cycle := -1
const PHOTO_FRAMES := [0,35,68,98,150,158,178,194,212,293,346,403,479,547,568]

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	film = "--guide-film" in args
	proofs = "--guide-proof" in args
	field = FIELD.instantiate()
	field.process_mode = Node.PROCESS_MODE_DISABLED
	field.main = {"workers":[{"hp":CrewStatusDB.START_HP}]}
	field.dragged = true
	field.returning = true
	field.wildlife.herd.clear()
	field.get_node("Overlay").hide()
	add_child(field)
	field.zoom(1, Vector2.ZERO)
	field._pan(Vector2(0,-252))
	var hero:AnimatedSprite2D = field.cast.hunter
	hero.sprite_frames = HERO
	hero.material = null
	hero.position = Vector2(302,516)
	field.encounter.hunter = hero.position
	hero.play(&"idle_SE")
	hero.pause()
	for i in 6:
		var path := "res://jade_wildlife/%d/" % (64+i)
		var unit:AnimatedSprite2D = load(path+"actor.tscn").instantiate()
		info.append(JSON.parse_string(FileAccess.get_file_as_string(path+"timing.json")))
		var floor_node := Node2D.new()
		field.cast.plane.add_child(floor_node)
		floor_node.draw.connect(_floor.bind(floor_node,i))
		floor_node.add_child(unit)
		if i==4:
			var soil:=Node2D.new()
			floor_node.add_child(soil)
			soil.draw.connect(_soil.bind(soil))
		units.append(unit)
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(panel)
	panel.draw.connect(_paint)
	for font in [bold,regular]:
		font.font_names = PackedStringArray(["Noto Sans CJK JP","Yu Gothic UI","Meiryo","Noto Sans JP","Hiragino Sans"])
	bold.font_weight = 700
	_sync()

func _floor(node:Node2D,i:int) -> void:
	_shadow(node,Vector2(0,-4),info[i].shadow[0],Color("30213275"))

func _soil(n:Node2D) -> void:
	_dirt(n,Vector2.ZERO,1.0)

func _dirt(n:Node2D,anchor:Vector2,factor:float) -> void:
	if action!=3: return
	var axis:=Vector2.DOWN.rotated(-PI*0.25*direction)
	for hit in [6,13]:
		var t:float=(units[4].frame-hit)/6.0
		if t<0 or t>=1: continue
		for k in 6:
			var offset:Vector2=axis*(23+t*(8+k%3*3))+axis.orthogonal()*float(k*2-5)*4*t
			offset.y=offset.y*0.56-t*(1-t)*(40+(k*7)%32)
			n.draw_rect(Rect2(anchor+offset.round()*factor,Vector2.ONE*(1+k%2)*factor),EARTH[k%3])

func _shadow(node:Node2D,at:Vector2,r:float,color:Color) -> void:
	node.draw_set_transform(at,0,Vector2(1,0.42))
	node.draw_circle(Vector2.ZERO,r,color)
	node.draw_set_transform(Vector2.ZERO)

func _sync() -> void:
	var tick := floori(elapsed*24.0+0.0001)
	var section := tick/LENGTH
	if cycle!=section and auto:
		cycle=section
		direction = [1,2,5,0,3,6,7,4][section%8]
		if film or proofs: slot=4 if section==1 else -1
	if locked<0:
		var local := tick%LENGTH
		action = 0
		while local>=TIMING[action]:
			local -= TIMING[action]
			action += 1
		cursor=local/24.0
	var anim := StringName(ACTIONS[action]+"_"+DIRECTIONS[direction])
	field.visible = slot>=0
	var axis:= Vector2.DOWN.rotated(-PI*0.25*direction)*WALK_GROUND
	for i in units.size():
		var u:=units[i]
		var sf:=u.sprite_frames
		var k:=floori(cursor*sf.get_animation_speed(anim)+0.0001)
		if locked<0 and action!=1: k=mini(k,sf.get_frame_count(anim)-1)
		u.animation=anim
		u.frame=k%sf.get_frame_count(anim)
		if i==4: u.get_parent().get_child(1).queue_redraw()
		var stride := float(k)/sf.get_frame_count(anim) if action==1 else (2.0 if action>1 else 0.0)
		if locked>=0 and action==1: stride=fmod(stride,2.0)
		var foot:Vector2 = ANCHORS[i]+axis*(stride-1)
		u.get_parent().position = field.to_local(field.to_global(foot).round())
	field.cast.hunter.frame = tick%24
	panel.queue_redraw()

func _capture(t:int) -> void:
	var img:=get_viewport().get_texture().get_image()
	if proofs:
		img.save_png(OS.get_environment("GUIDE_STILLS").path_join("frame-%03d.png"%t))

func _process(dt:float) -> void:
	if proofs or film:
		var limit := PHOTO_FRAMES.size() if proofs else LENGTH*3
		if counter>=limit:
			get_tree().quit()
			return
		var frame:int = PHOTO_FRAMES[counter] if proofs else counter
		elapsed=float(frame)/24.0
		_sync()
		if proofs:
			RenderingServer.frame_post_draw.connect(_capture.bind(frame),CONNECT_ONE_SHOT)
		counter+=1
	elif running:
		elapsed+=dt
		if locked>=0: cursor+=dt
		_sync()

func _box(r:Rect2,bg:Color,edge:=Color.TRANSPARENT,radius:=8) -> void:
	var style:=StyleBoxFlat.new()
	style.bg_color=bg
	style.border_color=edge
	style.set_border_width_all(1 if edge.a else 0)
	style.set_corner_radius_all(radius)
	panel.draw_style_box(style,r)

func _text(x:int,y:int,w:int,s:String,sz:int,c:Color,thick:=false,align:=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f:=bold if thick else regular
	var base:=y+roundi((f.get_ascent(sz)-f.get_descent(sz))*0.5)
	panel.draw_string(f,Vector2(x,base),s,align,w,sz,c)

func _mid(x:int,y:int,w:int,s:String,sz:int,c:Color,thick:=false) -> void:
	_text(x,y,w,s,sz,c,thick,HORIZONTAL_ALIGNMENT_CENTER)

func _diamond(x:int,y:int,r:int,c:Color) -> void:
	panel.draw_colored_polygon(PackedVector2Array([Vector2(x,y-r),Vector2(x+r,y),Vector2(x,y+r),Vector2(x-r,y)]),c)

func _sprite(i:int,foot:Vector2,scale_factor:float) -> void:
	var u:=units[i]
	var tex:=u.sprite_frames.get_frame_texture(u.animation,u.frame)
	_shadow(panel,foot-Vector2(0,4)*scale_factor,info[i].shadow[0]*scale_factor,Color("56382032"))
	panel.draw_texture_rect(tex,Rect2(foot-Vector2(40,64)*scale_factor,Vector2(80,80)*scale_factor),false)
	if i==4: _dirt(panel,foot,scale_factor)

func _card(i:int) -> void:
	var x:=26+(i%3)*414
	var y:=91+(i/3)*249
	var bg:=Color("f5e9c9") if i%2==0 else Color("ede1c1")
	var r:=Rect2(x,y,400,235)
	_box(r,bg,INSET,13)
	_box(r.grow(-6),Color.TRANSPARENT,Color("cfba895e"),9)
	var data:=info[i]
	_box(Rect2(x+214,y+32,56,26),PANEL,Color.TRANSPARENT,6)
	_mid(x+214,y+44,56,"Nº %d"%data.id,14,PAPER,true)
	for n in 3:
		_box(Rect2(x+316+n*19,y+38,14,14),Color(data.swatches[n]),Color.TRANSPARENT,4)
	_text(x+212,y+87,180,data.name,24,INK,true)
	_text(x+214,y+119,177,data.description,17,MID)
	panel.draw_line(Vector2(x+214,y+147),Vector2(x+372,y+147),Color("c8b990"),1)
	_diamond(x+221,y+179,5,MOSS)
	_text(x+235,y+178,158,data.actions[ACTIONS[action]].label,17,MOSS,true)
	_sprite(i,Vector2(x+112,y+185),3)
	buttons[100+i]=r

func _button(r:Rect2,key:int,s:String,on:bool=false) -> void:
	_box(r,GOLD if on else PANEL,Color.TRANSPARENT if on else LINE,7)
	_mid(int(r.position.x),int(r.get_center().y)-1,int(r.size.x),s,17,DARK if on else PAPER,on)
	buttons[key]=r

func _field_card() -> void:
	var d:=info[slot]
	_box(Rect2(821,100,428,466),DARK,LINE,14)
	_text(852,139,365,"Nº %d    %s"%[d.id,d.name],25,PAPER,true)
	_box(Rect2(842,173,386,304),Color("f5e9c9"),INSET,9)
	_sprite(slot,Vector2(1035,408),4)
	_mid(858,448,354,d.actions[ACTIONS[action]].label,20,INK,true)
	_button(Rect2(842,495,70,48),KEY_LEFT,"◀")
	_button(Rect2(922,495,226,48),KEY_M,"一覧に戻る")
	_button(Rect2(1158,495,70,48),KEY_RIGHT,"▶")
	for i in 6:
		var point:Vector2=field.to_global(units[i].get_parent().position)
		if slot==i:
			_diamond(int(point.x),int(point.y)-88,8,INK)
			_diamond(int(point.x),int(point.y)-88,6,GOLD)
		buttons[100+i]=Rect2(point-Vector2(40,76),Vector2(80,86))

func _paint() -> void:
	buttons.clear()
	if slot<0: panel.draw_rect(Rect2(0,0,1280,720),DARK)
	else:
		panel.draw_rect(Rect2(0,0,1280,76),DARK)
		panel.draw_rect(Rect2(0,588,1280,132),DARK)
	panel.draw_line(Vector2(29,74),Vector2(1251,74),LINE,1)
	_diamond(44,37,14,GOLD)
	_diamond(44,37,8,DARK)
	_diamond(44,37,4,GOLD)
	_text(75,35,136,"翡翠の谷",27,PAPER,true)
	_text(217,37,235,"生きもの図鑑",23,PALE,true)
	_text(460,37,328,"全6種    /    8方向" if slot<0 else "谷の表示倍率  ×1.35    /    拡大  ×4",15,PALE)
	_mid(815,37,220,"動作  %02d   /   07"%[action+1],18,GOLD,true)
	_mid(1050,37,192,"%s    %s"%[DIRECTIONS[direction],JAPANESE[direction]],18,PAPER,true)
	if slot<0:
		for i in 6: _card(i)
	else: _field_card()
	for i in 7:
		_button(Rect2(27+i*141,607,132,46),KEYS[i],OS.get_keycode_string(KEYS[i])+"   "+LABELS[i],action==i)
	_button(Rect2(1015,607,107,46),KEY_SPACE,"停止" if running else "再生")
	_button(Rect2(1131,607,121,46),KEY_TAB,"自動",auto and locked<0)
	_text(32,684,620,"生きものを選んで谷で見る" if slot<0 else "左右キーで切替    /    M  一覧",15,PALE)
	for d in 8:
		var x:=634+d*78
		var color:=GOLD if d==direction else PALE
		_mid(x,684,65,"%d  %s"%[d+1,DIRECTIONS[d]],15,color,d==direction)
		buttons[200+d]=Rect2(x,661,68,48)

func _command(code:int) -> void:
	if code in KEYS:
		locked=KEYS.find(code)
		action=locked
		cursor=0
		auto=false
		running=true
	elif code in range(100,106):
		slot=code-100
	elif code in range(200,208):
		direction=code-200
		auto=false
	elif code in range(KEY_1,KEY_8+1):
		direction=code-KEY_1
		auto=false
	elif code==KEY_TAB:
		auto=true
		cycle=-1
		elapsed=0
		locked=-1
		running=true
	elif code==KEY_SPACE: running=not running
	elif code==KEY_LEFT: slot=5 if slot<0 else posmod(slot-1,6)
	elif code==KEY_RIGHT: slot=posmod(slot+1,6)
	elif code==KEY_M or code==KEY_ESCAPE: slot=-1 if slot>=0 else 4
	elif code in [KEY_COMMA,KEY_PERIOD]:
		auto=false
		running=false
		locked=action
		cursor=fposmod(cursor+(-1.0 if code==KEY_COMMA else 1.0)/12.0,TIMING[action]/24.0)
	_sync()

func _input(e:InputEvent) -> void:
	if film or proofs: return
	if e is InputEventKey and e.pressed and not e.echo: _command(e.keycode)
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		for code in buttons:
			if buttons[code].has_point(e.position):
				_command(code)
				break
