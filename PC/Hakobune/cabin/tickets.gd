extends Control
## Travel board drawn from the actual harbour, crew and adopted B frames.
signal chosen(index: int)
signal back
const Cast = preload("res://minamo_cast/cast.gd")
const Port = preload("res://minamo_cast/quay.gd")
const Coach = preload("res://scripts/hull/coach.gd")
const Wolf = preload("res://dunes/aogami/book.gd")
const Grove = preload("res://dunes/field/grove.webp")
const Sand = preload("res://dunes/Wild/pages.gd")
const Quay = preload("res://assets/canal/quay.webp")
const Mill = preload("res://assets/canal/mill.png")
const Pier = preload("res://assets/canal/pier.png")
const City = preload("res://cabin/city.jpg")
const Valley = preload("res://dunes/field/Valley.png")
const Body = preload("res://dunes/aogami/Sans.otf")
const Title = preload("res://dunes/aogami/Serif.otf")
const Ink = Color("0b232c")
const Navy = Color("102f39")
const Cream = Color("fff1d3")
const Gold = Color("ffd27c")
const Soft = Color("c2d8d6")
const Tile = Color("214651")
const Teal = Color("a8efd9")
const Names = ["はじまりの街","水輪市ミナモ","港の仲間帳","砂原の三種","アオガミオオカミ","戦闘演習"]
const Tips = ["", "水車の街を歩く", "黄色目と 4 体のロボット", "ザグラ・ハネリ・トゲラ","風の匂いを追う森の狼"]
const DRILL = Rect2(368,243,216,64)
const Areas = [Rect2(0,0,1280,364), Rect2(36,390,288,242), Rect2(342,390,288,242), Rect2(648,390,288,242), Rect2(954,390,288,242)]
var selected := 0
var waiting := -1
var warning := ""
var last := -1
var opened := []
var t := 0.0
var next := 0.0
var down := -1
var port = Port.new()
var beasts = Sand.new()
var wolf = Wolf.new()
var gradient := GradientTexture2D.new()
var tiles := {}

func _ready() -> void:
	size = Vector2(1280,720)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0., .282, .392, .62, 1.])
	g.colors = PackedColorArray([Ink,Color("0b232cfd"),Color("0b232c91"),Color("0b232c17"),Color("0b232c00")])
	gradient.gradient = g
	gradient.width = 512
	gradient.height = 8
	gradient.fill_to = Vector2(1,0)

func refresh(prev: int, used: Array) -> void:
	last = prev
	opened = used
	selected = maxi(0,prev)
	down = -1
	waiting = -1
	warning = ""
	queue_redraw()

func _exit_tree() -> void:
	beasts.close()
	wolf.close()

func _process(dt: float) -> void:
	t += minf(dt, .1)
	if t >= next:
		next = t + 1.0/30.0
		queue_redraw()

func _hit(point: Vector2) -> int:
	if DRILL.has_point(point):return 5
	for i in Areas.size():
		if Areas[i].has_point(point): return i
	return -1

func _input(e: InputEvent) -> void:
	if not is_visible_in_tree() or waiting >= 0: return
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: chosen.emit(e.keycode - KEY_1)
			KEY_ESCAPE: back.emit()
			KEY_RIGHT,KEY_TAB: selected = (selected+1)%Names.size()
			KEY_LEFT: selected = posmod(selected-1,Names.size())
			KEY_UP: selected = 0
			KEY_DOWN: selected = 1 if selected==0 else selected
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE: chosen.emit(selected)
			_: return
		get_viewport().set_input_as_handled()
	elif e is InputEventMouseMotion:
		var i := _hit(e.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if i>=0 else Control.CURSOR_ARROW
		if i>=0: selected = i
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		var i := _hit(e.position)
		if e.pressed: down = i
		else:
			if down==i and i>=0: chosen.emit(i)
			down = -1
	queue_redraw()

func _box(rect: Rect2, color: Color, edge := Color.TRANSPARENT, radius := 6, width := 1) -> void:
	var key := [color,edge,radius,width]
	if not tiles.has(key):
		var style := StyleBoxFlat.new()
		style.bg_color = color
		style.border_color = edge
		style.set_border_width_all(width)
		style.set_corner_radius_all(radius)
		tiles[key] = style
	draw_style_box(tiles[key], rect)

func _text(s: String, x: float, y: float, px: int, tint: Color, serif := false) -> void:
	draw_string(Title if serif else Body, Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tint)

func _frame(tex: Texture2D, area: Rect2, anchor: Vector2) -> void:
	var source := tex.get_size()
	var size0 := area.size / maxf(area.size.x/source.x,area.size.y/source.y)
	var at := (source-size0)*anchor
	draw_texture_rect_region(tex,area,Rect2(at,size0))

func _harbour() -> void:
	# The same axle, wheel, hull and pedestrians as the starting town.
	draw_rect(Rect2(0,0,1280,364),Ink)
	draw_set_transform(Vector2(275,-94),0.0,Vector2.ONE*0.78515625)
	draw_texture_rect(Quay,Rect2(0,0,1280,720),false)
	var f := floori(t*16.)%24
	var uv := Rect2((f%6)*244,floori(f/6.0)*276,244,276)
	draw_texture_rect_region(Mill,Rect2(597,133,244,276),uv,Color(.1,.06,.04,.55))
	draw_texture_rect_region(Mill,Rect2(593,128,244,276),uv)
	draw_line(Vector2(739,270),Vector2(782,280),Color("362428"),24)
	draw_line(Vector2(739,270),Vector2(782,280),Color("a86f39"),17)
	draw_texture(Pier,Vector2(719,248))
	Coach.draw_parked(self,null,Rect2(64,390,444,178),t)
	port.show(self,t)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0,364,1280,356),Ink)
	draw_texture_rect(gradient,Rect2(0,0,975,364),false)
	draw_rect(Rect2(0,362,1280,2),Color("cf9b5d"))
	_text("流動拠点サバイバル",51,59,20,Gold)
	draw_line(Vector2(257,50),Vector2(370,50),Color("b99556"),1)
	_text("ハコ舟",44,151,83,Cream,true)
	_text("港から出発して、四つの地域を巡る。",52,202,21,Cream)
	var active := selected==0
	_box(Rect2(50,243,300,64),Gold if active else Navy,Gold,8,2)
	var ink := Ink if active else Cream
	_box(Rect2(68,259,31,32),Ink if active else Gold,Color.TRANSPARENT,5)
	_text("1",78,282,18,Gold if active else Ink)
	_text("旅に戻る" if 0 in opened else "本編を開く",120,283,23,ink)
	_text("→",295,283,22,ink)
	active = selected==5
	_box(DRILL,Teal if active else Navy,Teal,8,2)
	_box(Rect2(385,259,31,32),Ink if active else Teal,Color.TRANSPARENT,5)
	_text("6",395,282,18,Teal if active else Ink)
	_text("戦闘演習",437,283,23,Ink if active else Cream)
	_text("→",543,283,22,Ink if active else Cream)

func _crew(rect: Rect2) -> void:
	draw_rect(rect,Color("f7e5bd"))
	for y in 4:
		draw_line(rect.position+Vector2(0,y*35+9),rect.position+Vector2(rect.size.x,y*35+9),Color("90643424"))
	for j in 7:
		draw_line(rect.position+Vector2(j*40+19,0),rect.position+Vector2(j*40+19,rect.size.y),Color("90643424"))
	for k in 5:
		var at := rect.position+Vector2([141,81,203,32,252][k],[122,96,94,115,116][k])
		var sz: float = [.86,.69,.66,.56,.62][k]
		port.painter.draw_at(self,k,at,3 if k<2 or k==3 else 5,2,fposmod(t/Cast.ACT[k]+k*.14,1.),sz,true)

func _wild(rect: Rect2) -> void:
	_frame(Valley,rect,Vector2(.5,.52))
	var group := []
	for i in 3:
		var phase := floori(fposmod(t/beasts.period(i,1)+.21*i,1.)*16.)
		group.append({"i":i,"d":[3,4,5][i],"p":rect.position+Vector2([52,145,232][i],[98,94,95][i]),"width":float([110,97,103][i]),"m":1,"n":phase})
	for shade in [true,false]:
		for a in group:beasts.draw_actor(self,a,shade,false)

func _grove(rect: Rect2) -> void:
	draw_texture_rect_region(Grove,rect,Rect2(493,340,282,137))
	var frame := floori(fposmod(t/wolf.period(0,1),1.)*16.)
	var a := {"i":0,"d":5,"p":rect.position+Vector2(137,93),"width":147.,"m":1,"n":frame}
	wolf.draw_actor(self,a,true,false)
	wolf.draw_actor(self,a,false,false)

func _card(i: int) -> void:
	var rect: Rect2 = Areas[i]
	var p := rect.position
	var active := selected==i
	var edge := Gold if active else Color("55757b")
	_box(rect,Tile if active else Navy,edge,9,2)
	var image_rect := Rect2(p+Vector2(3,3),Vector2(282,137))
	match i:
		1:_frame(City,image_rect,Vector2(.50,.45))
		2:_crew(image_rect)
		3:_wild(image_rect)
		4:_grove(image_rect)
	draw_rect(Rect2(p+Vector2(2,140),Vector2(284,2)),edge)
	_box(Rect2(p+Vector2(15,162),Vector2(32,32)),Gold if active else Color("315965"),Color.TRANSPARENT,5)
	_text(str(i+1),p.x+25,p.y+185,18,Ink if active else Cream)
	_text(Names[i],p.x+57,p.y+187,21 if i==4 else 23,Gold if active else Cream,true)
	_text(Tips[i],p.x+57,p.y+218,16,Soft)
	if i in opened:_text("再開",p.x+241,p.y+186,15,Teal)
	else:_text("→",p.x+248,p.y+186,20,Gold)

func _draw() -> void:
	_harbour()
	for i in range(1,Areas.size()): _card(i)
	if not warning.is_empty():
		_text(warning,36,686,19,Gold)
	else:
		_box(Rect2(37,664,49,31),Navy,Color("638b8a"),5)
		_text("F1",49,686,17,Gold)
		_text("旅の入口に戻る",99,687,18,Soft)
		_text("クリック または 1 ～ 6 で選択",336,686,17,Soft)
		_text("本編とミナモの所持品・セーブは別々です。",867,686,17,Soft)
	if waiting >= 0:
		draw_rect(Rect2(0,0,1280,720),Color("071920aa"))
		_box(Rect2(431,315,418,90),Navy,Gold,8)
		_text(Names[waiting]+" を開いています…",466,370,23,Cream)
