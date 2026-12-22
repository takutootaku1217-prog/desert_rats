extends "compare.gd"
## F6 motion study only. Reuse the field and camera from the eight-way study.
## No gameplay event is emitted, and no save slot is opened.
const MOVES := preload("res://moss_boar/moves.tres")
const MODES := ["idle","walk","sniff","dig","startle"]
const LABELS := ["待機","歩く","匂いを嗅ぐ","土を掘る","驚く"]
const KEYS := [KEY_I,KEY_W,KEY_S,KEY_D,KEY_A]
const SHOTS := [1,2,5]
const RATE := 24
const SPAN := 136 # 5 start + 27 walk + 32 sniff + 40 dig + 24 startle + 8 settle.
const STILL_TICKS := [15,48,80,112]
const CONTACT := [6,13]
var animal:AnimatedSprite2D = preload("actor.tscn").instantiate()
var soil := Node2D.new()
var action := 0
var lock := -1
var local_frame := 0.0

func _ready() -> void:
	beast.add_child(animal)
	beast.add_child(soil)
	soil.draw.connect(_field_soil)
	super()


func _frame_count() -> int:
	return MOVES.get_frame_count(animal.animation)

func _film_pose(time:float) -> float:
	if time < 5:
		action = 0
		local_frame = 0
		return 0
	if time < 32:
		action = 1
		local_frame = (time-5)*7.0/RATE
		return local_frame/4.0
	if time < 64:
		action = 2
		local_frame = (time-32)/2.0
	elif time < 104:
		action = 3
		local_frame = (time-64)/2.0
	elif time < 128:
		action = 4
		local_frame = (time-104)/2.0
	else:
		action = 0
		local_frame = 0
	return 2.0

func _show_frame() -> void:
	var route := SHOTS if (movie or test) else AUTO
	var tick := elapsed*RATE
	var point := ORIGIN
	if cycle:
		var section := floori(tick/SPAN)%route.size()
		heading = route[section]
		for i in section: point += _step(route[i])*2.0
		point += _step(heading)*_film_pose(fmod(tick,SPAN))
	elif lock < 0:
		_film_pose(fmod(tick,SPAN))
	else:
		action = lock
		var id := StringName(MODES[action]+"_"+FACINGS[heading])
		local_frame = fmod(motion_time*MOVES.get_animation_speed(id),MOVES.get_frame_count(id))
	var facing:String = FACINGS[heading]
	hero.animation = StringName("idle_"+facing)
	hero.frame = floori(tick) % 24
	animal.animation = StringName(MODES[action]+"_"+facing)
	cel = floori(local_frame+0.00001)%_frame_count()
	animal.frame = cel
	beast.position = field.to_local(field.to_global(point).round())
	soil.show_behind_parent = heading in [3,4,5]
	soil.queue_redraw()
	field.clock = elapsed
	field.queue_redraw()
	panel.queue_redraw()

# Ballistic clumps are drawn independently of the cel. Seeking any frame is idempotent.
func _earth(canvas:Node2D) -> void:
	if action != 3: return
	var axis := Vector2.DOWN.rotated(-PI*0.25*heading)
	var ground := axis*Vector2(24,14)
	for hit in CONTACT:
		var progress:float = (local_frame-hit)/6.0
		if progress<0 or progress>=1: continue
		for i in 6:
			var lateral := float(i*2-5)*(3.8 if hit==6 else 4.4)
			var travel := axis.orthogonal()*lateral + axis*(9.0+float(i%3)*1.2)
			var p:Vector2 = ground + travel*Vector2(1,FLATTEN)*progress*(2-progress)
			p.x = clampf(p.x, -35, 36)
			p.y -= 4.0*progress*(1.0-progress)*(9.0+float((i*7+hit)%12))
			p.y = minf(p.y,14.0)
			var size := 1 if i%3==0 else 2
			var tile := Rect2(p.round(),Vector2.ONE*size)
			canvas.draw_rect(tile,Color("67311b"))
			if size==2: canvas.draw_rect(Rect2(tile.position,Vector2(2,1)),Color("de9350"))

func _field_soil() -> void:
	_earth(soil)

func _draw_animal(canvas:Node2D,origin:=Vector2.ZERO,factor:=1.0) -> void:
	canvas.draw_set_transform(origin+Vector2(0,-4)*factor,0,Vector2(1,0.42)*factor)
	canvas.draw_circle(Vector2.ZERO,15.0,SHADOW)
	canvas.draw_set_transform(origin,0,Vector2.ONE*factor)
	# The world gets the AnimatedSprite2D child. The inset reuses the same frame.
	if canvas==panel:
		if heading in [3,4,5]: _earth(panel)
		panel.draw_texture(MOVES.get_frame_texture(animal.animation,cel),animal.offset)
		if heading not in [3,4,5]: _earth(panel)

func _process(dt:float) -> void:
	if movie or test:
		if movie_frame >= SHOTS.size()*SPAN:
			get_tree().quit()
			return
		elapsed = float(movie_frame)/RATE
		_show_frame()
		if movie_frame%SPAN in STILL_TICKS and OS.has_environment("BOAR_SHOTS"):
			RenderingServer.frame_post_draw.connect(_save_pose.bind(FACINGS[heading]+"-"+MODES[action]),CONNECT_ONE_SHOT)
		movie_frame += 1
		if test:
			while movie_frame%SPAN not in STILL_TICKS and movie_frame<SHOTS.size()*SPAN:
				movie_frame += 1
	elif playing:
		elapsed = fmod(elapsed+dt,float(SPAN*8)/RATE)
		motion_time += dt
		_show_frame()

func _save_pose(key:String) -> void:
	var target := OS.get_environment("BOAR_SHOTS").path_join(key+".png")
	if get_viewport().get_texture().get_image().save_png(target)!=OK:
		push_error("Cannot save "+target)

func _paint() -> void:
	buttons.clear()
	_box(Rect2(24,24,254,48),Color("132f2eed"),Color("5f8b74"),10)
	_text(32,48,124,"翡翠の谷",21,PAPER,true)
	panel.draw_rect(Rect2(157,37,1,22),Color("87a990"))
	_text(158,48,114,"通常 ×1.35",17,LEAF)
	_box(Rect2(754,42,506,642),Color("1025296b"),Color.TRANSPARENT,17)
	_box(Rect2(750,37,506,642),DARK,Color("8ca790"),17)
	_box(Rect2(771,57,56,32),GOLD,Color.TRANSPARENT,7)
	_text(771,73,56,"68",21,DARK,true)
	_text(846,73,226,"コケイノシシ",28,PAPER,true,HORIZONTAL_ALIGNMENT_LEFT)
	_text(1112,73,126,"森の土掘り",18,LEAF)
	_box(Rect2(766,105,474,323),PAPER,Color.TRANSPARENT,9)
	_text(791,127,154,"ネズ吉   D",16,Color("6a5a3e"),true)
	_text(1111,127,116,"拡大   ×4",16,Color("6a5a3e"),true)
	panel.draw_rect(Rect2(780,343,444,1),Color("cab994"))
	panel.draw_set_transform(Vector2(863,343),0,Vector2(4,1.6))
	panel.draw_circle(Vector2.ZERO,14,Color("30213240"))
	panel.draw_set_transform(Vector2(863,343),0,Vector2(4,4))
	panel.draw_texture(HERO.get_frame_texture(hero.animation,hero.frame),hero.offset)
	_draw_animal(panel,Vector2(1084,359),4.0)
	panel.draw_set_transform(Vector2.ZERO)
	for i in 8:
		var p:Vector2i = POS[i]
		_button(772+68*p.x,434+50*p.y,62,KEY_1+i,FACINGS[i],i==heading)
	_button(840,484,62,KEY_TAB,"自動",cycle)
	_text(984,452,241,FACING_JA[heading],17,FOG)
	_text(985,496,241,LABELS[action],27,PAPER,true)
	_text(985,535,241,"F%02d    /    %d コマ" % [cel,_frame_count()],17,LEAF)
	panel.draw_rect(Rect2(1001,562,208,5),Color("48665d"))
	panel.draw_rect(Rect2(1001,562,roundf(208.0*(cel+1)/_frame_count()),5),GOLD)
	if action==3:
		for hit in CONTACT:
			panel.draw_rect(Rect2(1001+roundf(208.0*(hit+0.5)/_frame_count()),559,3,11),PAPER)
	if movie:
		for i in 5:
			var x := 768 + 94*i
			_text(x,627,94,LABELS[i],17 if i==2 else 18,GOLD if action==i else FOG,action==i)
			if action==i: panel.draw_rect(Rect2(x+13,648,68,2),GOLD)
		return
	for i in 5:
		_button(768+94*i,597,89,KEYS[i],["待機","歩く","嗅ぐ","掘る","驚く"][i],action==i)
	_text(765,658,476,("空白  停止" if playing else "空白  再生")+"      ← →  コマ送り      H  隠す",14,FOG)

func _key(key:int) -> void:
	if key>=KEY_1 and key<=KEY_8:
		heading = key-KEY_1
		cycle = false
		playing = true
		elapsed = 0.0
		motion_time = 0.0
	elif key in KEYS:
		lock = KEYS.find(key)
		motion_time = 0.0
		cycle = false
		playing = true
	elif key==KEY_TAB:
		cycle = true
		playing = true
		lock = -1
		elapsed = 0.0
	elif key==KEY_SPACE:
		playing = not playing
	elif key in [KEY_LEFT,KEY_RIGHT]:
		playing = false
		cycle = false
		lock = action
		motion_time = float(posmod(cel+(1 if key==KEY_RIGHT else -1),_frame_count()))/MOVES.get_animation_speed(animal.animation)
	elif key==KEY_H:
		overlay.visible = not overlay.visible
	_show_frame()
