class_name TownBackdrop
extends Control
## Waterworks town, 1280×720. The street is a quiet pause in the journey.
## The local animation clock never advances production, fatigue or events.
const Coach = preload("res://scripts/hull/coach.gd")
const PLATE := "res://assets/canal/quay.webp"
const WHEEL := "res://assets/canal/mill.png"
const PIER := "res://assets/canal/pier.png"
const CROWD := "res://assets/canal/citizens.png"
const ANCHOR := Vector2(715,266)
const BERTH := Rect2(64,390,444,178)
const SHADE := Color("241a29aa")
const FALLS := [Vector2(576,266),Vector2(817,295)]
var game
var ready_for_dropoff:=false
var _clock := 0.0
var _next := 0.0

func _ready() -> void:
	call_deferred("_link_album")
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visibility_changed.connect(func(): set_process(is_visible_in_tree()))
	set_process(is_visible_in_tree())

func _process(dt:float) -> void:
	if not is_visible_in_tree(): return
	_clock += minf(dt,0.15)
	if _clock >= _next:
		_next = _clock + 1.0 / 24.0
		queue_redraw()

func _draw() -> void:
	draw_texture_rect(GameData.tex(PLATE), Rect2(0,0,1280,720), false)
	_water()
	# Top pipe, cascades at either side and the mill race.
	_cascade(Vector2(607,221), Vector2(588,266),8,6)
	_cascade(FALLS[0],Vector2(582,397),31,15)
	_cascade(FALLS[1],Vector2(793,398),25,14)
	_headrace()
	_wheel()
	_bucket_spray()
	_street()
	Coach.draw_parked(self,game.base,BERTH,_clock)
	# Short tiled section of platform in front of the service bay.
	if _show_minamo:
		_minamo_cast.show(self,_clock)
	else:
		_porters()
	_lights()

func _water() -> void:
	for i in 94:
		var p:=fposmod(_clock*(0.3+0.034*(i%6))+i*0.618,1.0)
		var y:=float((i*61+int(i/3.0)*33)%85)
		var x:=fposmod(i*187.43+_clock*(2+i%8),456.0)
		var pos:=Vector2(379+x,403+y-22.0*pow(1.0-x/456.0,2.0)).round()
		if (y>50 and x<95) or x>390 and y>60: continue
		var col:=Color("a3fff5") if i%4!=0 else Color("ffe285")
		col.a=sin(PI*p)*(0.75 if i%3 else 0.5)
		draw_rect(Rect2(pos,Vector2(2+i%12,1+i%2)),col)
	# Fragmented dark reflection, kept clear of the fixed stone rail on the quay.
	for j in 13:
		var sw:=sin(j*5.7+_clock*3.8)
		draw_rect(Rect2(653+j*3+sw*9,399+j*3,102-j*5+sw*5,1.8),Color(0.02,0.17,0.18,0.41-j*.027))

func _cascade(top:Vector2, bottom:Vector2, width:float, streaks:int) -> void:
	for i in streaks:
		var f:=fposmod(_clock*(1.1+i%5*0.11)+0.618*i,1.0)
		# 11 walks all 6, 15 and 14 lanes, including the right of the pier.
		var side:=width*((float((i*11)%streaks)+.5)/streaks-.5)
		var here:=top.lerp(bottom,f*f*.76+.24*f)
		here.x+=side-5.0*sin(f*PI)
		var tail:=here+Vector2(-1.7+f*3,clampf((bottom.y-here.y)*.47,1.0,3+i%7+f*12))
		draw_line(here.round(),tail.round(),Color("eaffffce") if i%3 else Color("7ee7fcb5"),1+i%2)
	if width<10: return
	for i in 27:
		var f:=fposmod(_clock*1.33+i*0.381,1.0)
		var pos:=(bottom+Vector2((i%2*2-1)*(5+i%13+f*26),3.0-(8+i%8)*sin(f*PI)+i%3)).round()
		draw_rect(Rect2(pos,Vector2(3-i%2,1+i%3)),Color(.86,1,1,.92-f*.84))

func _headrace() -> void:
	# Carry the iron channel back onto the trestle. The near rim of the
	# wheel passes in front of the joint. Only the falling water crosses it.
	var lip:=Vector2(717,124)
	var bridge:=Vector2(782,133)
	draw_line(lip+Vector2(1,3),bridge+Vector2(0,3),Color("231f29"),19)
	draw_line(lip,bridge,Color("382227"),19)
	draw_line(lip,bridge,Color("17615f"),16)
	draw_line(lip+Vector2(0,4),bridge+Vector2(0,4),Color("104046"),5)
	draw_line(lip-Vector2(0,4),bridge-Vector2(0,4),Color("399788"),5)
	draw_line(lip-Vector2(0,8),bridge-Vector2(0,8),Color("ffce72"),2)
	for i in 4:
		var rib:=lip+Vector2(5+19*i,1+roundf(2.6*i))
		draw_line(rib-Vector2(1,10),rib+Vector2(0,10),Color("47272b"),4)
		draw_line(rib-Vector2(2,9),rib+Vector2(-1,7),Color("b0612e"),2)
		draw_rect(Rect2(rib-Vector2(3,9),Vector2(3,3)),Color("fff1a4"))
		draw_rect(Rect2(rib-Vector2(1,2),Vector2(2,2)),Color("ffbc50"))
		draw_rect(Rect2(rib+Vector2(5,2),Vector2(3,1)),Color("ad6435"))
		draw_rect(Rect2(rib+Vector2(5,1),Vector2(2,1)),Color("efad54"))
	# Bronze mouth looking to the left. Its upper lip catches the sun.
	draw_circle(lip,10,Color("36232a"))
	draw_circle(lip-Vector2(1,1),9,Color("ce7535"))
	draw_circle(lip-Vector2(2,2),8,Color("ffdf78"))
	draw_circle(lip-Vector2(2,0),7,Color("163033"))
	draw_circle(lip-Vector2(3,1),5,Color("101f2c"))

func _bucket_spray() -> void:
	# The stream from the lip meets the moving boards just inside the rim.
	# Small highlights accelerate down the curve towards the point of impact.
	var lip:=Vector2(714,125)
	var bend:=Vector2(705,129)
	var foot:=Vector2(698,145)
	draw_line(lip,bend,Color("14677e"),7)
	draw_line(bend,foot,Color("176e89"),10)
	for i in 6:
		var offset:=Vector2(i-3,0)
		var top:=lip+Vector2(i-2,roundf(.38*i))
		var neck:=bend+offset
		var hit:=foot+offset*2
		var tint:=Color("47bcd6") if i%2==0 else Color("a2f6ff")
		draw_line(top,neck,tint,2)
		draw_line(neck,hit,tint,2)
		var t:=fposmod(_clock*2.75+.364*i,1.0)
		var tip:=neck.lerp(hit,.34*t+.66*t*t)
		draw_line(neck.lerp(tip,.52).round(),tip.round(),Color("f1ffff"),1+i%2)
	draw_line(foot-Vector2(10,1),foot+Vector2(5,1),Color("caffff"),3)
	# A blade reaches the crown every 12 atlas frames (16 frames/s).
	for j in 10:
		var t:=fposmod(_clock*(16.0/12.0)-j*.031,1.0)
		if t>=.62:continue
		t/=.62
		var dx:=float(j%2*2-1)*(2+j%4+8*t)-5*t
		var pos:=foot+Vector2(dx,-(3+j%5)*4*t*(1-t)+t*3)
		draw_rect(Rect2(pos.round(),Vector2(1+j%2,2)),Color(.92,1,1,1-t*t))

func _wheel() -> void:
	var frame:=floori(_clock*16.0)%24
	var src:=Rect2((frame%6)*244,floori(frame/6.0)*276,244,276)
	var dst:=Rect2(ANCHOR-Vector2(122,138),Vector2(244,276))
	draw_texture_rect_region(GameData.tex(WHEEL),Rect2(dst.position+Vector2(5,6),dst.size),src,Color(0.1,0.06,0.04,0.55))
	draw_texture_rect_region(GameData.tex(WHEEL),dst,src)
	# Freestanding axle bearing with a stepped stone pier and a bronze cap.
	var axle:=ANCHOR+Vector2(24,4)
	draw_line(axle,axle+Vector2(43,10),Color("362428"),24)
	draw_line(axle,axle+Vector2(43,10),Color("a86f39"),17)
	draw_line(axle+Vector2(1,-6),axle+Vector2(42,4),Color("ffe08a"),3)
	draw_texture(GameData.tex(PIER),Vector2(719,248))
	# Foam gathers on both sides of the pier and drifts to the right.
	for j in 16:
		var tick:=fposmod(_clock*.79+float(j)*.365,1)
		var tinted:=Color("a0fff7") if j%2==0 else Color("e6ffd4")
		tinted.a=.9*sin(PI*tick)
		draw_rect(Rect2(floorf(741+fposmod(j*13+tick*12,79)),401+j%6,3+j%7,1),tinted)
	# Sheets of water shed from rotating buckets on the downstream side.
	for j in 15:
		var p:=fposmod(_clock*1.8+j*.36,1.0)
		var tip:=Vector2(630+((17*j)%40),327+((7*j)%16))
		tip+=Vector2(-7*p,57*p*p)
		draw_line(tip.round(),(tip+Vector2(-1,6+6*p)).round(),Color(.61,.91,1,.85*(1-p)),1+j%2)
	for i in 17:
		var x:=float(i*29%134)
		var t:=fposmod(i*.285+_clock*1.6,1.0)
		var y:=393+sin(t*PI)*(i%6)-i%4
		draw_rect(Rect2(656+x,y,2+i%8,1+i%3),Color(.8,1,1,.32+.48*sin(t*PI)))

func _figure(kind:int, feet:Vector2, h:float, face:int, phase:float) -> void:
	var count:=floori(phase)%8
	draw_set_transform(feet.round(),0,Vector2(face,1))
	if kind!=21: draw_line(Vector2(-h*.21,-1),Vector2(h*.04,-1),Color(0.10,0.12,0.13,.19),maxf(2,roundf(h*.13)))
	if kind!=21: draw_rect(Rect2(-h*.27,-2,h*.55,3),SHADE)
	else: draw_rect(Rect2(4,-2,13,3),SHADE)
	draw_texture_rect_region(GameData.tex(CROWD),Rect2(-h*.4,-h*.95,h*.8,h),Rect2(count*32,kind*40,32,40))
	draw_set_transform(Vector2.ZERO)

func _pass(kind:int,a:Vector2,b:Vector2,seconds:float,offset:float,h:float,dwell:float=2.0) -> void:
	# A complete stride covers 24 source pixels. Phases use distance, also
	# through acceleration and a very short coast down at the end of a path.
	var secs:=fposmod(_clock+offset,seconds)
	var outward:=secs<seconds*.5
	var start:=a if outward else b
	var end:=b if outward else a
	var d:=fposmod(secs,seconds*.5)
	var walk:=seconds*.5-dwell
	var face:=1 if end.x>start.x else -1
	if d>=walk:
		_figure(kind+6,end,h,face,(d-walk)*8.0/dwell)
		return
	var ease:=.35
	var step:=d-ease*.5
	if d<ease:step=d*d/(ease*2.0)
	if d>walk-ease:step=walk-ease-(walk-d)*(walk-d)/(ease*2.0)
	var point:=start.lerp(end,step/(walk-ease))
	_figure(kind,point,h,face,start.distance_to(point)/(3.0*h/40.0))

func _market_run() -> void:
	# Street cargo has its own cycle. Never call the player's stock or queue.
	var end:=Vector2(524,548)
	var stop:=Vector2(560,553)
	var stall:=Vector2(917,565)
	var phase:=fposmod(_clock+6.2,28.8)
	var receiving:=phase>=13.0 and phase<15.4
	if phase>=16.0 and phase<26.4:
		var p:=clampf((phase-16.0)*4,0,1)
		_figure(21,stall-Vector2(0,roundf((1.0-p)*5.0)),45,1,0)
	if receiving:
		_figure(17,end,45,1,(phase-13.0)*8.0/2.4)
		_figure(16,stop,45,-1,(phase-13.0)*8.0/2.4)
		return
	if phase>=15.4 and phase<17.8:
		_figure(20,end,45,1,(phase-15.4)*8.0/2.4)
	else:
		_figure(15,end,45,1,_clock*2.7)
	if phase>=26.4:
		_figure(19,stall,45,1,(phase-26.4)*8.0/2.4)
		return
	var loaded:=phase<13.0
	var origin:=stall if loaded else stop
	var dest:=stop if loaded else stall
	var duration:=13.0 if loaded else 11.0
	var d:=phase if loaded else phase-15.4
	var ease:=.32
	var step:=d-ease*.5
	if d<ease:step=d*d/(ease*2.0)
	if d>duration-ease:step=duration-ease-(duration-d)*(duration-d)/(ease*2.0)
	var here:=origin.lerp(dest,step/(duration-ease))
	_figure(2 if loaded else 18,here,45,-1 if loaded else 1,origin.distance_to(here)/(3.0*45.0/40.0))

func _porters() -> void:
	# The box changes hands just to the right of the parked cabin. The two
	# walking lanes are on the paving, above the optional navigation strip.
	_market_run()
	_pass(0,Vector2(478,576),Vector2(949,578),37,3.7,51,3.1)
	_figure(13,Vector2(1139,577),54,1,_clock*3.45)
	# A short glint on the wrench as the jaw turns away from the lantern.
	var f:=fposmod(_clock*3.45,8.0)
	if f>2.8 and f<3.4:
		draw_rect(Rect2(1154,557,4,2),Color("ffd880"))
		draw_rect(Rect2(1155,555,1,5),Color("fffbca"))

func _counter() -> void:
	# The arch used to be hidden by its own plaque. Keep the orange
	# lantern, water and stair treads free. The desk is behind the railing.
	var x:=476
	var y:=349
	draw_rect(Rect2(x-3,y,24,32),Color("211b20"))
	draw_rect(Rect2(x-1,y+2,20,26),Color("724128"))
	draw_rect(Rect2(x-5,y-2,28,4),Color("553323"))
	draw_rect(Rect2(x-4,y-3,26,2),Color("e8a753"))
	for sheet in 2:
		var px:=x+1+sheet*8
		var py:=y+5+sheet*4
		draw_rect(Rect2(px+1,py+2,8,12),Color("3d2125"))
		draw_rect(Rect2(px,py,8,12),Color("ffe3ac") if sheet==0 else Color("eac98e"))
		for i in 3:
			draw_rect(Rect2(px+1,py+3+i*2,5-i,1),Color("915c46"))
		draw_rect(Rect2(px+3,py-1,2,2),Color("c13f30"))
	# The clerk reads the ledger while waiting and waves when the
	# requested goods can be handed over without using reserved stock.
	if ready_for_dropoff:
		_figure(22,Vector2(510,379),32,-1,_clock*2.6)
	else:
		_figure(15,Vector2(510,379),32,-1,_clock*2.25)

func _street() -> void:
	_counter()
	# Stall, old viaduct and the fishers' landing. Stationary workers keep
	# their feet planted instead of looping a walk against the counter.
	_pass(3,Vector2(141,102),Vector2(393,172),34,5.1,21,1.8)
	_figure(12,Vector2(193,421),43,1,_clock*3.4)
	_pass(1,Vector2(337,395),Vector2(224,423),15,4.6,37,2.8)
	_figure(9,Vector2(991,366),28,-1,_clock*1.3)
	_figure(14,Vector2(783,464),39,-1,_clock*2.5)
	var ripple:=fposmod(_clock*2.5/8.0+.4,1.0)
	var width:=ripple*13.0+1.0
	draw_line(Vector2(768-width,460),Vector2(768+width,460),Color(0.87,1,1,.9-ripple*.9),1.5)
	# Smoke from the waterworks chimney. The moored vehicle has its own exhaust.
	for i in 7:
		var f:=fposmod(_clock*.28+float(i)/7,1.0)
		draw_circle(Vector2(1184-42*f+sin(f*7)*7,187-95*f),4+f*9,Color(1.0,.98,.93,.35*(1-f)))

func _lights() -> void:
	for i in 21:
		var p:=fposmod(_clock*.14+i*.2639,1.0)
		var loc:=Vector2(fposmod(121*i+55*p+sin(p*7+i)*18,1280.0),120+352*p+(i%6)*22)
		if i%4==1: continue
		var spin:=sin(p*20+i)
		var tint:=Color("fff8bb") if i%3 else Color("c7e959")
		tint.a=sin(PI*p)*.88
		draw_line(loc.round(),(loc+Vector2(spin*4,1)).round(),tint,2)

# Local preview only. No registration of jobs, costs or save data.
var _show_minamo := true
var _minamo_cast = preload("res://minamo_cast/quay.gd").new()

func _link_album() -> void:
	if not is_inside_tree():return
	var host=get_parent().get_parent()
	if not host is TownUI:return
	var book=preload("res://minamo_cast/dock.gd").new()
	host.add_child(book)
	book.connect_port(self,host)
	# Only the PC deck owns a Minamo room. Standalone scenes keep their
	# original street, and a book, transaction or save dialog blocks travel.
	var deck:=get_tree().current_scene
	if deck and deck.has_method("visit_minamo"):
		var visit:=TownUI.Sign.button("ミナモを歩く","map",func():
			if not book.page and book.allowed():deck.visit_minamo()
		,"sea",17)
		visit.name="VisitMinamo"
		visit.focus_mode=Control.FOCUS_NONE
		visit.tooltip_text="本編を一時停止して水輪市へ。ミナモの所持品と記録は別です。"
		TownUI.Sign.put(host._facilities,visit,Rect2(423,82,183,47))
