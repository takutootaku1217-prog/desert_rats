extends RefCounted
## Work charts are functions of *real recipe progress*. No extra timer,
## output mutation, or inventory icon occurs before the job is complete.
const Side = preload("res://scripts/crew_side.gd")
const Decor = preload("res://scripts/galley/rooms.gd")
const EDGE := Color("291c22")
const STEEL := Color("97acab")
const GLEAM := Color("ffe9a3")
const HANDLE := Color("c3803e")
const SEAM := Color("edbe78")
const BRASS := Color("d28b38")


static func _line(c: CanvasItem, a: Vector2, b: Vector2, color: Color, width: float) -> void:
	c.draw_line(a.round(), b.round(), EDGE, width + 2.0)
	c.draw_line(a.round(), b.round(), color, width)


static func _grip(c: CanvasItem, w, point: Vector2) -> void:
	c.draw_rect(Rect2(point.round() - Vector2(3,2), Vector2(6,5)), EDGE)
	c.draw_rect(Rect2(point.round() - Vector2(2,1), Vector2(4,3)), Side.skin(w))


static func _actor(c: CanvasItem,w,feet: Vector2,h: float,hand: Vector2,brace: Vector2,_room: Rect2,second: bool) -> void:
	# The apron is turned toward the bench. Keep the bracing hand behind
	# it and let the nearer elbow hang forward and low, clear of the eyes.
	var d := -1 if second else 1
	Side.draw(c,w,feet,h,d,"work",w._t,Vector2.INF,brace.round())
	var px := h / Side.STATURE
	var shoulder := feet + Vector2(2.0*d,-16.5)*px
	Side._arm(c,shoulder,hand.round(),px,Side.LOOKS[Side._id(w)],-d)


static func _chips(c: CanvasItem, point: Vector2, d: int, p: float, hot: bool) -> void:
	if p < 0.0 or p >= 1.0: return
	for i in 6:
		var dx := (i % 3 + 1) * (5 if hot else 4)
		var dy := -p * ((34 if hot else 23) + i * 3) + p * p * (50 if hot else 51)
		var at := point + Vector2(d * (1 if i%3 else -1) * dx * p,dy)
		var tint := (GLEAM if i % 2 else Color("ff6b19")) if hot else Color("fcbd63")
		tint.a = 1.0 - p * 0.75
		c.draw_rect(Rect2(at.round(),Vector2(2 if i%2 else 1,2)), tint)


static func _saw(c: CanvasItem,w,feet: Vector2,h: float,r: Rect2,second: bool,at: Vector2,d: int,p: float) -> void:
	var stroke := p * 4.0
	var push := sin(stroke * TAU)
	# Two saws may face each other on adjacent benches. Keep each tip
	# inside the outer edge of its stock even at maximum arm extension.
	var depth := 2.5 * smoothstep(0.08,0.95,p)
	var grip := at + Vector2((-10 + push*3)*d, -9.5 + push + depth)
	var tip := grip + Vector2(20*d,5)
	_actor(c,w,feet,h-maxf(0,push),grip,at-Vector2(11*d,5),r,second)
	c.draw_rect(Rect2(at-Vector2(15,0),Vector2(31,3)),Color("200f1ca8"))
	# The stock separates at the kerf during the last pass.
	var left := at + Vector2(-15,-7)
	c.draw_rect(Rect2(left,Vector2(31,9)),EDGE)
	c.draw_rect(Rect2(left + Vector2.ONE,Vector2(29,7)),HANDLE)
	c.draw_line(left + Vector2.ONE,left + Vector2(29,1),GLEAM,1.0)
	c.draw_rect(Rect2(left + Vector2(2,4),Vector2(10,1)),Color("854f2e"))
	c.draw_rect(Rect2(at + Vector2(-1,-7),Vector2(2,roundf(7*p))),EDGE)
	var clamp_at := at+Vector2(10*d-2,-6)
	c.draw_rect(Rect2(clamp_at,Vector2(4,9)),EDGE)
	c.draw_rect(Rect2(clamp_at+Vector2.RIGHT,Vector2(2,8)),STEEL)
	_line(c,grip,tip,STEEL,3)
	c.draw_line(grip + Vector2.UP,tip + Vector2.UP,GLEAM,1)
	for i in range(1,8):
		var tooth := grip.lerp(tip, float(i)/8.0)
		c.draw_rect(Rect2(tooth.round() + Vector2.DOWN * 2, Vector2(2,2)), EDGE)
	_line(c,grip-Vector2(1,4),grip+Vector2(1,4),BRASS,4)
	_grip(c,w,grip)
	_chips(c,at+Vector2(0,-5),d,fposmod(stroke,1.0),false)


static func _forge(c: CanvasItem,w,feet: Vector2,h: float,r: Rect2,second: bool,at: Vector2,d: int,p: float) -> void:
	# The bottom pixel of the hot billet must touch the anvil's bright rim.
	c.draw_rect(Rect2(at - Vector2(11,0),Vector2(22,2)),Color("342229"))
	var iron := at + Vector2(3*d,-2)
	var hold := iron + Vector2(-12*d,1)
	var heat := smoothstep(0.0,0.21,p) * (1.0 - smoothstep(0.83,0.97,p))
	var molten := STEEL.lerp(Color("ff7319"),heat)
	if p < 0.235:
		# Tongs draw the billet from the coals, then lower it onto the anvil.
		var draw := smoothstep(0.0,0.235,p)
		iron += Vector2(5*d*(1.0-draw),-6*sin(draw*PI))
		var hand := iron + Vector2(-15*d,-2)
		_actor(c,w,feet,h,hand,hold,r,second)
		c.draw_rect(Rect2(at+Vector2(-10+4*d,-1),Vector2(20,3)),EDGE)
		for i in 5:
			c.draw_rect(Rect2(at+Vector2(-9+4*d+i*4,-3),Vector2(3,4)),Color("ff9725").lerp(GLEAM,absf(sin(i+w._t*11.0))))
		_line(c,hand-Vector2(0,2),iron+Vector2(0,2),STEEL,1)
		_line(c,hand+Vector2(0,2),iron-Vector2(0,2),STEEL,1)
		_grip(c,w,hand)
	elif p < 0.82:
		# Three blows. Contact at .61 of each beat is also the spark origin.
		var beat := fposmod((p-0.235)/0.585*3.0,1.0)
		var impact := smoothstep(0.31,0.61,beat) * (1.0-smoothstep(0.68,1.0,beat))
		var fist := iron + Vector2((-14.5 + 1.5*impact)*d,-11.0 + 4.0*impact)
		var angle := lerpf(-0.94,0.0,impact)
		var axis := Vector2(cos(angle)*d,sin(angle))
		var head := fist + axis * 13
		var across := axis.orthogonal() * 4.5
		_actor(c,w,feet,h-roundf(impact*1.4),fist,hold,r,second)
		_line(c,fist - axis * 2,head,HANDLE,3)
		_line(c,head-across,head+across,STEEL,6)
		c.draw_line(head-across-axis*2,head-across+axis*2,GLEAM,2)
		_grip(c,w,fist)
		if beat >= 0.61 and beat < 0.79:
			c.draw_rect(Rect2(iron-Vector2(8,3),Vector2(16,3)),Color("ffca71"))
			c.draw_line(iron-Vector2(5,3),iron+Vector2(4,-3),Color("fff0b7"),2.0)
		_chips(c,iron+Vector2.UP*2,d,(beat-0.61)*2.6,true)
	else:
		var cool := (p-0.82)/0.18
		iron += Vector2(d*2,-roundf(3.0*sin(cool*PI)))
		var hand := iron + Vector2(-14*d,-3)
		_actor(c,w,feet,h,hand,hold,r,second)
		c.draw_rect(Rect2(at+Vector2(-11,-5),Vector2(23,7)),EDGE)
		c.draw_rect(Rect2(at+Vector2(-10,-4),Vector2(21,4)),Color("3b7486"))
		c.draw_rect(Rect2(at+Vector2(-9,-5),Vector2(19,1)),Color("a2e2e9"))
		_line(c,hand,iron,STEEL,1)
		_grip(c,w,hand)
		Decor._steam(c,iron,w._t,6)
		for i in range(2):
			c.draw_line(iron + Vector2(-7,-5-i*3),iron + Vector2(7,-3-i*3),Color("abe9ef"),1)
	_line(c,iron-Vector2(7,0),iron+Vector2(7,0),molten,4)
	c.draw_line(iron-Vector2(6,2),iron+Vector2(6,-2),GLEAM,1)


static func _render_fat(c: CanvasItem,w,feet: Vector2,h: float,r: Rect2,second: bool,at: Vector2,d: int,p: float) -> void:
	# Render the fat in a copper pot, then decant it through a little funnel.
	var shift := smoothstep(0.62,0.89,p)
	# Keep the copper pot level near the hotplate, then lift it from
	# below by the handle to avoid swinging a sleeve across the goggles.
	var pot := (at + Vector2((-7+3*shift)*d,-6-shift*8)).round()
	var hand := pot + Vector2(-6*d,lerpf(-3+sin(p*TAU*4)*2,6,shift))
	var brace := at + Vector2(-9*d,-5)
	_actor(c,w,feet,h,hand,brace,r,second)
	var spout := at + Vector2(7*d,-6)
	c.draw_rect(Rect2(spout - Vector2(5,2),Vector2(10,9)),EDGE)
	c.draw_rect(Rect2(spout - Vector2(4,1),Vector2(8,7)),Color("326365"))
	c.draw_rect(Rect2(spout - Vector2(2,4),Vector2(4,4)),STEEL)
	var fill := roundf(smoothstep(0.66,0.98,p)*6)
	if fill > 0.0:
		c.draw_rect(Rect2(spout + Vector2(-3,6-fill),Vector2(6,fill)),Color("f1a53c"))
	c.draw_rect(Rect2(spout - Vector2(3,0),Vector2(2,4)),GLEAM)
	if shift > 0.0: _line(c,hand,pot-Vector2(4*d,0),STEEL,2)
	_line(c,pot+Vector2(-7*d,0),pot+Vector2(7*d,shift*3),BRASS,8)
	_line(c,pot + Vector2(-7*d,-4),pot + Vector2(7*d,shift*3-4),GLEAM,2)
	if p < 0.62:
		c.draw_line(hand,pot + Vector2(4*cos(p*TAU*4),-3),STEEL,2)
	else:
		c.draw_line(pot + Vector2(7*d,shift*3-4),spout-Vector2(0,4),GLEAM,2)
	Decor._steam(c,pot + Vector2(0,-4),w._t,4)
	_grip(c,w,hand)


static func _stitch(c: CanvasItem,w,feet: Vector2,h: float,r: Rect2,second: bool,at: Vector2,d: int,p: float,twine: bool) -> void:
	var needle := at + Vector2((p*13 - 6)*d, -6)
	var lift := (0.5+0.5*sin(p*TAU*4.0))
	var hand := needle + Vector2((-8-3*lift)*d,1-5*lift)
	_actor(c,w,feet,h,hand,at+Vector2(-11*d,-4),r,second)
	c.draw_rect(Rect2(at-Vector2(13,7),Vector2(27,9)),EDGE)
	c.draw_rect(Rect2(at-Vector2(12,6),Vector2(25,7)),Color("8d9b41") if twine else Color("c56135"))
	for i in 6:
		if i/6.0 <= p:
			var a := at + Vector2((-10+3*i)*d,-3)
			c.draw_line(a,a+Vector2(d*2,-2),SEAM,1)
	c.draw_line(needle,hand,Color("ffecb6"),1)
	c.draw_line(hand,hand + Vector2(4*d,4),STEEL,2)
	_grip(c,w,hand)


static func _assembly(c: CanvasItem,w,feet: Vector2,h: float,r: Rect2,second: bool,at: Vector2,d: int,p: float) -> void:
	var pivot := at + Vector2(0,-6)
	var angle := -PI + (0.5 + 0.5*sin(p*TAU*2.5))*0.89
	var hand := pivot + Vector2(cos(angle)*d,sin(angle))*13
	_actor(c,w,feet,h,hand,pivot+Vector2(-11*d,1),r,second)
	_line(c,at - Vector2(13,3),at + Vector2(12,-3),HANDLE,4)
	c.draw_rect(Rect2(pivot - Vector2(6,2),Vector2(14,7)),EDGE)
	c.draw_rect(Rect2(pivot - Vector2(5,1),Vector2(12,4)),BRASS)
	_line(c,hand,pivot,STEEL,3)
	c.draw_circle(pivot,4.0,EDGE)
	c.draw_circle(pivot,3.0,STEEL)
	c.draw_circle(pivot,1.5,Color("6b4f32"))
	_grip(c,w,hand)


static func work(c: CanvasItem,w,feet: Vector2,h: float,room: Rect2,lane,p:float) -> void:
	var second: bool = lane.primary != null
	var d := -1 if second else 1
	var station: String = lane.current.get("station","")
	var title: String = lane.current.get("id","")
	var y := 29 if station == "" and not second else 28
	# Work surfaces vary with deck height and old room placements.
	# Even in the 224px forward bay, two 31px stocks need a 1px gap.
	# The two operators are anchored at 45.4% and 82% of the bay width.
	var reach := minf(32.0,room.size.x*(0.82-0.454)*0.5-16.0) if room.has_area() else 30.0
	var table := roundf(room.size.y*y/112.0) if room.has_area() else 28.0
	var at := (feet+Vector2(reach*d,-table)).round()
	if not room.has_area():
		# Legacy builds may have a portable bench and no workshop room.
		c.draw_rect(Rect2(at-Vector2(15,0),Vector2(30,4)),HANDLE)
		for offset in [-12,9]:
			c.draw_rect(Rect2(at+Vector2(offset,4),Vector2(3,table-4)),Color("754323"))
	# One recipe can use several techniques. Short tasks skip non-essential
	# passes, preserving the AI skill multiplier and the processor's timer.
	if title == "tallow":
		_render_fat(c,w,feet,h,room,second,at,d,p)
	elif title in ["smelt","smelt_batch","cast_parts","upgrade:furnace:2","upgrade:furnace:3"]:
		_forge(c,w,feet,h,room,second,at,d,p)
	elif title in ["repair_hide","bed_pack","thorn_creel"]:
		_stitch(c,w,feet,h,room,second,at,d,p,title=="thorn_creel")
	elif title in ["tool_wood_pick","tool_wood_axe","storage_box","firewood"]:
		_saw(c,w,feet,h,room,second,at,d,p)
	elif title in ["tool_pick","tool_iron_axe","simple_spear","rifle","handcart","haul_frame"]:
		if p < 0.26: _saw(c,w,feet,h,room,second,at,d,p/0.26)
		elif p < 0.78: _forge(c,w,feet,h,room,second,at,d,(p-0.26)/0.52)
		else: _assembly(c,w,feet,h,room,second,at,d,(p-0.78)/0.22)
	elif lane.current["in"].has(GameData.Item.IRON) and p < 0.69:
		_forge(c,w,feet,h,room,second,at,d,p/0.69)
	else:
		_assembly(c,w,feet,h,room,second,at,d,p)
