extends Node
## F6-only art review. Instantiate just the valley, with its own disposable display state.
const FIELD := preload("res://scenes/valley/expedition.tscn")
const HERO := preload("res://nezu_all/d_frames.tres")
const IDLE := preload("idle.png")
const WALK := preload("walk.png")
const FACINGS := ["S","SE","E","NE","N","NW","W","SW"]
const FACING_JA := ["正面","右斜め前","右向き","右斜め後ろ","後ろ","左斜め後ろ","左向き","左斜め前"]
const ORIGIN := Vector2(363,528)
const HERO_AT := Vector2(302,516)
const FOOT := Vector2(32,56)
const STRIDE := 16.0
const FLATTEN := 0.56457
const FPS := 7.0
const DURATION := 2.0
const WALK_TIME := 8.0/FPS
const AUTO := [1,2,3,4,5,6,7,0]
const CAPTURE_FPS := 30
const DARK := Color("132f2e")
const PAPER := Color("f4e7c7")
const GOLD := Color("ffcf75")
const LEAF := Color("bad799")
const FOG := Color("b2cac0")
const SHADOW := Color("30213285")
const POS := [Vector2i(1,2),Vector2i(2,2),Vector2i(2,1),Vector2i(2,0),Vector2i(1,0),Vector2i(0,0),Vector2i(0,1),Vector2i(0,2)]
var field
var hero: AnimatedSprite2D
var beast := Node2D.new()
var overlay := CanvasLayer.new()
var panel := Node2D.new()
var buttons := {}
var font := SystemFont.new()
var heavy := SystemFont.new()
var playing := true
var cycle := true
var elapsed := 0.0
var motion_time := 0.0
var heading := 1
var movie := false
var movie_frame := 0
var walking := false
var cel := 0
var test := false

func _ready() -> void:
	movie = "--boar-film" in OS.get_cmdline_user_args()
	test = "--boar-check" in OS.get_cmdline_user_args()
	field = FIELD.instantiate()
	field.process_mode = Node.PROCESS_MODE_DISABLED
	# Taming reads starting HP at scene entry. No game, save slots or combat process are started.
	field.main = {"workers":[{"hp":CrewStatusDB.START_HP}]}
	field.get_node("Overlay").hide()
	field.dragged = true
	field.returning = true # Suppress the selected-actor ring in the study.
	field.wildlife.herd.clear()
	add_child(field)
	field.zoom(1,Vector2.ZERO)
	field._pan(Vector2(0,-252))
	hero = field.cast.hunter
	hero.sprite_frames = HERO
	hero.material = null
	hero.position = HERO_AT
	field.encounter.hunter = HERO_AT
	hero.play(&"idle_SE")
	hero.pause()
	beast.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	field.cast.plane.add_child(beast)
	beast.draw.connect(_draw_animal.bind(beast))
	overlay.layer = 110
	add_child(overlay)
	panel.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	overlay.add_child(panel)
	panel.draw.connect(_paint)
	for f in [font, heavy]:
		f.font_names = PackedStringArray(["Noto Sans CJK JP","Yu Gothic UI","Meiryo","Noto Sans JP","Hiragino Sans"])
	heavy.font_weight = 700
	_show_frame()

func _step(h:int) -> Vector2:
	var axis := Vector2.DOWN.rotated(-PI*0.25*h)
	return axis*Vector2(1,FLATTEN)*STRIDE

func _show_frame() -> void:
	var point := ORIGIN
	if cycle:
		var segment := floori(elapsed/DURATION) % 8
		heading = AUTO[segment]
		for i in segment:
			point += _step(AUTO[i])*2.0
		motion_time = clampf(fmod(elapsed,DURATION)-(DURATION-WALK_TIME)*0.5,0.0,WALK_TIME)
		walking = motion_time>0 and motion_time<WALK_TIME
		point += _step(heading)*(motion_time*FPS/4.0)

	cel = floori(motion_time*FPS+0.00001) % 4 if walking else 0
	beast.position = field.to_local(field.to_global(point).round())
	hero.frame = floori(elapsed*24.0) % 24
	field.clock = elapsed
	field.queue_redraw()
	beast.queue_redraw()
	panel.queue_redraw()

func _draw_animal(canvas:Node2D, origin:=Vector2.ZERO, factor:=1.0) -> void:
	canvas.draw_set_transform(origin+Vector2(0,-4)*factor,0,Vector2(1,0.42)*factor)
	canvas.draw_circle(Vector2.ZERO,15.0,SHADOW)
	canvas.draw_set_transform(origin,0,Vector2.ONE*factor)
	var region := Rect2(heading*64,cel*64,64,64)
	canvas.draw_texture_rect_region(WALK if walking else IDLE,Rect2(-FOOT,Vector2(64,64)),region)

func _process(dt:float) -> void:
	if movie or test:
		if movie_frame >= CAPTURE_FPS*16:
			get_tree().quit()
			return
		elapsed = float(movie_frame)/CAPTURE_FPS
		_show_frame()
		if movie_frame%60==0 and OS.has_environment("BOAR_SHOTS"):
			RenderingServer.frame_post_draw.connect(_still.bind(heading),CONNECT_ONE_SHOT)
		movie_frame += 60 if test else 1
	elif playing:
		elapsed = fmod(elapsed+dt,16.0)
		if not cycle and walking: motion_time += dt
		_show_frame()

func _still(h:int) -> void:
	var target := OS.get_environment("BOAR_SHOTS").path_join(FACINGS[h]+".png")
	if get_viewport().get_texture().get_image().save_png(target) != OK:
		push_error("Cannot save "+target)

func _box(rect:Rect2,fill:Color,edge:Color=Color.TRANSPARENT,r:int=9) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1 if edge.a else 0)
	style.set_corner_radius_all(r)
	panel.draw_style_box(style,rect)

func _text(x:int,y:int,w:int,text:String,sz:int,color:Color,strong:=false,align:=HORIZONTAL_ALIGNMENT_CENTER) -> void:
	var f := heavy if strong else font
	var baseline := y+roundi((f.get_ascent(sz)-f.get_descent(sz))*0.5)
	panel.draw_string(f,Vector2(x,baseline),text,align,w,sz,color)

func _button(x:int,y:int,w:int,key:int,label:String,active:=false) -> void:
	var r := Rect2(x,y,w,44)
	buttons[key] = r
	_box(r,GOLD if active else Color("21443e"),Color("517264"))
	_text(x,y+22,w,label,18,DARK if active else PAPER,active)

func _paint() -> void:
	buttons.clear()
	_box(Rect2(24,24,254,48),Color("132f2eed"),Color("5f8b74"),10)
	_text(32,48,124,"翡翠の谷",21,PAPER,true)
	panel.draw_rect(Rect2(157,37,1,22),Color("87a990"))
	_text(158,48,114,"通常 ×1.35",17,LEAF)
	_box(Rect2(818,43,440,644),Color("1025296b"),Color.TRANSPARENT,17)
	_box(Rect2(814,37,440,644),DARK,Color("8ca790"),17)
	_box(Rect2(837,59,56,32),GOLD,Color.TRANSPARENT,7)
	_text(837,75,56,"68",21,DARK,true)
	_text(907,75,227,"コケイノシシ",27,PAPER,true,HORIZONTAL_ALIGNMENT_LEFT)
	_text(1138,76,94,"森の土掘り",17,LEAF)
	_box(Rect2(830,112,408,307),PAPER,Color.TRANSPARENT,9)
	_text(843,133,139,"ネズ吉   D",16,Color("6a5a3e"),true)
	_text(1111,133,116,"拡大   ×4",16,Color("6a5a3e"),true)
	panel.draw_rect(Rect2(846,342,376,1),Color("cab994"))
	panel.draw_set_transform(Vector2(911,342),0,Vector2(4,1.6))
	panel.draw_circle(Vector2.ZERO,14,Color("30213240"))
	panel.draw_set_transform(Vector2(911,342),0,Vector2(4,4))
	panel.draw_texture(HERO.get_frame_texture(hero.animation,hero.frame),hero.offset)
	_draw_animal(panel,Vector2(1103,358),4.0)
	panel.draw_set_transform(Vector2.ZERO)
	_text(848,398,360,"同じ縮尺で比較",15,Color("695b43"))
	for i in 8:
		var p:Vector2i = POS[i]
		_button(832+64*p.x,448+50*p.y,58,KEY_1+i,FACINGS[i],i==heading)
	_button(896,498,58,KEY_TAB,"自動",cycle)
	_text(1035,470,194,FACING_JA[heading],23,PAPER,true)
	_text(1035,522,194,("歩き   %d / 4" % [cel+1]) if walking else "待機",20,LEAF)
	for i in 4:
		panel.draw_rect(Rect2(1060+37*i,562,31,5),GOLD if walking and cel==i else Color("48665d"))
	if movie:
		_text(839,632,388,"翡翠の谷   ·   8方向の歩きと待機",18,FOG)
		return
	_button(832,613,91,KEY_I,"待機",not cycle and not walking)
	_button(930,613,91,KEY_W,"歩き",not cycle and walking)
	_button(1028,613,104,KEY_SPACE,"停止" if playing else "再生",not playing)
	_button(1139,613,98,KEY_H,"隠す H")

func _key(key:int) -> void:
	if key >= KEY_1 and key <= KEY_8:
		heading = key - KEY_1
		cycle = false
		walking = false
		motion_time = 0.0
	elif key == KEY_TAB:
		cycle = true
		playing = true
		elapsed = 0.0
	elif key == KEY_SPACE:
		playing = not playing
	elif key in [KEY_I,KEY_W]:
		walking = key==KEY_W
		motion_time = 0.0
		cycle = false
		playing = true
	elif key in [KEY_LEFT,KEY_RIGHT]:
		playing = false
		cycle = false
		walking = true
		motion_time = float(posmod(cel+(1 if key==KEY_RIGHT else -1),4))/FPS
	elif key == KEY_H:
		overlay.visible = not overlay.visible
	_show_frame()

func _input(event:InputEvent) -> void:
	if movie or test: return
	if event is InputEventKey and event.pressed and not event.echo:
		_key(event.keycode)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		if not overlay.visible: _key(KEY_H)
		else:
			for key in buttons:
				if buttons[key].has_point(event.position):
					_key(key)
					break
		get_viewport().set_input_as_handled()
