extends RefCounted
## The supplied Galley trial used 27 knife poses and a three-step transfer.
## Both are indexed by the current cook job, never by a free-running timer.
const Side = preload("res://scripts/crew_side.gd")
const Decor = preload("res://scripts/galley/rooms.gd")
const CELL := 192
const GRIP := [Vector2(53,128), Vector2(57,149), Vector2(53,133)]
const WEDGE := [Vector2.ZERO,Vector2(14,-18),Vector2(10,-11),Vector2(4,-4)]
const SLIDE := [0,11,24,38]
const SCALE := [1.0,0.86,0.68,0.54]
const EDGE := Color("301a20")
const GOLD := Color("fec65f")


static func _tile(c: CanvasItem, atlas: String, frame: int, origin: Vector2, scale: float) -> void:
	var tex := GameData.tex(Decor.DIR + atlas + ".png")
	var src := Rect2(Vector2(frame % 9, floori(frame / 9.0)) * CELL, Vector2.ONE * CELL)
	c.draw_texture_rect_region(tex, Rect2(origin.round(), Vector2.ONE * roundf(scale * CELL)), src)


static func _front(c: CanvasItem, booth: Rect2, feet: Vector2) -> void:
	if booth.has_area():
		Decor.front(c, booth, "counter", feet.x, 27)
	else:
		# A portable stove can be used in the old workshop without any mess.
		c.draw_rect(Rect2(feet + Vector2(-26,-23), Vector2(52,19)), EDGE)
		c.draw_rect(Rect2(feet + Vector2(-25,-22), Vector2(50,4)), Color("b78754"))


## The counter hides the apron, not the elbows. Place both sleeves in front
## of its lip, then put the utensil between the palm and the curled fingers.
static func _cook_at_counter(c: CanvasItem, w, feet: Vector2, h: float, booth: Rect2, hand: Vector2, support: Vector2, lean: float) -> void:
	var pose := feet + Vector2(lean*2,absf(lean)).round()
	Side.draw(c,w,pose,h,1,"cook",w._t,Vector2.INF,Vector2.INF,0,true)
	_front(c,booth,feet)
	var px := h / Side.STATURE
	var coat: Array = Side.LOOKS[Side._id(w)]
	Side._arm(c,pose + Vector2(6,-19)*px,support.round(),px,coat,-1)
	Side._arm(c,pose + Vector2(-6,-19)*px,hand.round(),px,coat,1)


static func _cover_grip(c: CanvasItem, w, p: Vector2) -> void:
	c.draw_rect(Rect2(p.round() - Vector2(3,2), Vector2(6,5)), EDGE)
	c.draw_rect(Rect2(p.round() - Vector2(2,1), Vector2(4,3)), Side.skin(w))


static func _chop(c: CanvasItem, w, feet: Vector2, h: float, booth: Rect2, board: Vector2, progress: float) -> void:
	var step := clampi(floori(progress * 30.0), 0, 29)
	var frame := mini(step, 26)
	var transfer := maxi(step - 26, 0)
	var scale := roundf(CELL * h * 0.0042) / CELL
	board += Vector2(18,0)
	var origin := board - Vector2(96,172) * scale
	var grip: Vector2 = (origin + GRIP[frame % 3] * scale).round()
	var steady: Vector2 = (board + (Vector2(34,-38) + WEDGE[transfer]) * scale).round()
	_cook_at_counter(c,w,feet,h,booth,grip,steady,0.61 + 0.38*sin(3.0*TAU*progress))
	var tray := board + Vector2(26,-4)
	c.draw_rect(Rect2(tray - Vector2(11,2),Vector2(21,6)), EDGE)
	c.draw_rect(Rect2(tray - Vector2(10,1),Vector2(19,4)), Color("a0aaa0"))
	c.draw_line(tray - Vector2(9,1),tray + Vector2(8,-1),Color("ffe6b2"),1.0)
	if transfer == 0:
		_tile(c,"cabbage_27frames",frame,origin,scale)
	else:
		_tile(c,"cabbage_seam",0,origin,scale)
		var pile := Vector2(105,160)
		var shifted: Vector2 = origin + pile * scale + Vector2(SLIDE[transfer] * 0.65,1)
		var small: float = scale * SCALE[transfer]
		_tile(c,"cabbage_seam",1,shifted - pile * small,small)
		_tile(c,"cabbage_seam",2,origin + WEDGE[transfer] * scale,scale)
	_cover_grip(c,w,grip)
	_cover_grip(c,w,steady)


static func _stir(c: CanvasItem, w, feet: Vector2, h: float, booth: Rect2, board: Vector2, p: float) -> void:
	# Brace the near ear with the left hand. Keep the wooden spoon below
	# the cook's eyes and on the free side, including at the back of its arc.
	var pot := board + Vector2(12,-1)
	var turn := p * TAU * 1.55
	var fist := (pot + Vector2(6 + cos(turn)*3,-18 + sin(turn)*1.5)).round()
	var spoon := (pot + Vector2(cos(turn)*8,-7 + sin(turn)*1.5)).round()
	var hold := pot + Vector2(-14,-6)
	_cook_at_counter(c,w,feet,h,booth,hold,fist,0.65*cos(turn))
	c.draw_rect(Rect2(pot - Vector2(15,0),Vector2(30,3)),Color("512524"))
	c.draw_rect(Rect2(pot + Vector2(10,-8),Vector2(8,5)),EDGE)
	c.draw_rect(Rect2(pot + Vector2(10,-7),Vector2(7,3)),GOLD)
	c.draw_rect(Rect2(pot + Vector2(-18,-8),Vector2(8,5)),EDGE)
	c.draw_rect(Rect2(pot + Vector2(-17,-7),Vector2(7,3)),GOLD)
	c.draw_rect(Rect2(pot - Vector2(13,10),Vector2(26,12)),EDGE)
	c.draw_rect(Rect2(pot - Vector2(12,9),Vector2(24,10)),Color("823a22"))
	c.draw_rect(Rect2(pot - Vector2(10,9),Vector2(11,9)),Color("d37b42"))
	c.draw_rect(Rect2(pot - Vector2(9,6),Vector2(2,6)),Color("fcc574"))
	c.draw_rect(Rect2(pot - Vector2(14,11),Vector2(28,4)),GOLD)
	c.draw_rect(Rect2(pot - Vector2(11,10),Vector2(22,3)),Color("b84223"))
	for i in 4:
		var at := pot + Vector2(cos(turn + i*1.61) * 8,-9 + sin(turn + i*1.61))
		c.draw_rect(Rect2(at.round(),Vector2(3,2)),Color("bdd845") if i%2 else Color("ffdd93"))
	c.draw_line(fist,spoon,EDGE,4.0)
	c.draw_line(fist,spoon,Color("ffdf8e"),2.0)
	c.draw_rect(Rect2(spoon - Vector2(2,1),Vector2(5,3)),Color("a88341"))
	c.draw_rect(Rect2(spoon - Vector2(1,1),Vector2(3,2)),GOLD)
	_cover_grip(c,w,fist)
	_cover_grip(c,w,hold)
	Decor._steam(c, pot + Vector2.UP * 11.0,w._t,5)


static func _pan(c: CanvasItem, w, feet: Vector2, h: float, booth: Rect2, board: Vector2, p: float) -> void:
	# A quick wrist lift launches the meat, the pan returns to catch it, then
	# its contents are tipped onto the plate. No stock is changed by drawing.
	var serve := smoothstep(0.54,0.98,p)
	var toss := sin(clampf(p / 0.54,0.0,1.0) * PI)
	var rise := 4.0 * sin(clampf(p / 0.26,0.0,1.0) * PI)
	var center := (board + Vector2(17 + serve * 5,-6 - rise - serve * 5)).round()
	var handle := (center + Vector2(-16, -3 - serve * 4)).round()
	var plate := (board + Vector2(34 - serve*4, -2)).round()
	var hold := (board + Vector2(8+14*serve,-5)).round()
	_cook_at_counter(c,w,feet,h,booth,handle,hold,0.3 + 0.6*toss)
	# A cast-iron gas ring and a brief tongue of flame locate the pan.
	var ring := board + Vector2(16,-1)
	c.draw_rect(Rect2(ring-Vector2(12,1),Vector2(24,4)),EDGE)
	c.draw_rect(Rect2(ring-Vector2(11,0),Vector2(22,2)),Color("a35926"))
	for i in 5:
		var flame := roundf((1.0-serve)*(2.1+sin(22.0*p+i*1.8)))
		if flame > 0:
			c.draw_rect(Rect2(ring+Vector2(4*i-9,-flame),Vector2(3,flame)),Color("ff9f30"))
	c.draw_line(handle,center,EDGE,5.0)
	c.draw_line(handle,center,Color("c28c5c"),2.0)
	var end := Vector2(11.0,roundf(serve * 5.0 - rise))
	c.draw_line(center - end,center + end,EDGE,7.0)
	c.draw_line(center - end - Vector2.DOWN,center + end - Vector2.DOWN,Color("818781"),2.0)
	if p >= 0.47:
		c.draw_rect(Rect2(plate - Vector2(11,1), Vector2(22,4)),Color("783620"))
		c.draw_rect(Rect2(plate - Vector2(10,2), Vector2(20,3)),Color("ffebb7"))
	var meat := (center + Vector2(1+4*toss,-6 - 8*toss)).lerp(plate - Vector2(0,4),serve).round()
	# Carry the same strips of bright garnish through to the serving plate.
	var bone := (meat + Vector2(7,roundf(-2.0 + 6.0*toss)))
	c.draw_line(meat,bone,EDGE,5.0)
	c.draw_line(meat,bone,Color("ffe6ae"),2.0)
	c.draw_rect(Rect2(bone-Vector2(1,2),Vector2(2,4)),Color("fff2cb"))
	c.draw_rect(Rect2(meat-Vector2(6,3),Vector2(10,7)),EDGE)
	c.draw_rect(Rect2(meat-Vector2(5,4),Vector2(7,9)),EDGE)
	c.draw_rect(Rect2(meat-Vector2(5,2),Vector2(8,5)),Color("e37426"))
	c.draw_rect(Rect2(meat-Vector2(4,3),Vector2(5,7)),Color("c75820"))
	c.draw_line(meat-Vector2(4,1),meat+Vector2(1,-2),Color("ffd175"))
	for i in 2:
		c.draw_line(meat+Vector2(i*3-3,1),meat+Vector2(i*3-2,-1),Color("7d2c22"))
	if p >= 0.8:
		c.draw_rect(Rect2(plate - Vector2(9,5),Vector2(4,3)),Color("95c247"))
		Decor._steam(c,meat,w._t,3)
	_cover_grip(c,w,handle)


static func cook(c: CanvasItem, w, feet: Vector2, h: float, booth: Rect2, p: float) -> void:
	# Fixed room-art anchor at y=89, regardless of deck height.
	var board := feet - Vector2(0, 21 if not booth.has_area() else roundf(booth.size.y * 23.0/112.0))
	if p < 0.40: _chop(c,w,feet,h,booth,board,p / 0.40)
	elif p < 0.64: _stir(c,w,feet,h,booth,board,(p-0.40)/0.24)
	else: _pan(c,w,feet,h,booth,board,(p-0.64)/0.36)


## The counter and porter use the same lacquer tray and glazed bowls.
## Only called after a successful receipt; quantities come from lane.output.
static func serve(c: CanvasItem, w, feet: Vector2, h: float, booth: Rect2, age: float, count: int) -> void:
	if count <= 0: return
	var px := h / Side.STATURE
	var lift := smoothstep(0.0,0.18,age)
	var top := roundf(booth.size.y*23.0/112.0) if booth.has_area() else 21.0
	var tray := (feet + Vector2(14.0-2.0*lift, -top-2.0-4.0*lift)).round()
	var span := 7.0 if count > 1 else 5.0
	var hand := (tray + Vector2(-span,1.0)*px).round()
	var support := (tray + Vector2(span,1.0)*px).round()
	_cook_at_counter(c,w,feet,h,booth,hand,support,0.4*(1.0-lift))
	var cell := Vector2(26,18)
	var frame := posmod(floori(w._t*8.0),8)
	var src := Rect2(Vector2(frame,count-1)*cell,cell)
	var dst := Rect2((tray-Vector2(13,14)*px).round(),(cell*px).round())
	c.draw_texture_rect_region(GameData.tex(Decor.DIR+"serve.png"),dst,src)
	_cover_grip(c,w,hand)
	_cover_grip(c,w,support)
